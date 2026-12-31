import Darwin
import Foundation

enum PatchWorkspaceService {
    private struct Manifest: Codable {
        let schemaVersion: Int
        let projectID: UUID
        var displayName: String
    }

    private struct SyncState: Codable {
        struct Entry: Codable {
            let bundleID: String
            let relativePath: String
            let size: Int64
            let mtimeSec: Int64
            let mtimeNsec: Int64
        }
        let schemaVersion: Int
        let projectID: UUID
        let entries: [Entry]
    }

    private static let manifestFilename = ".3106-project.plist"
    // Legacy in-workspace marker name; snapshot still ignores it so devices
    // that already have one recover cleanly.
    private static let syncStateFilename = ".3106-sync-state.plist"
    private static let manifestSchemaVersion = 1
    private static let syncStateSchemaVersion = 1

    private static let cacheLock = NSLock()
    private static var workspaceCache: [UUID: URL] = [:]

    static func documentsRootURL(fileManager: FileManager = .default) throws -> URL {
        try fileManager.url(
            for: .documentDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )
    }

    static func patchesRootURL(fileManager: FileManager = .default) throws -> URL {
        let documents = try documentsRootURL(fileManager: fileManager)
        let root = documents.appendingPathComponent("Patches", isDirectory: true)
        try fileManager.createDirectory(at: root, withIntermediateDirectories: true)
        return root
    }

    static func createWorkspace(
        for project: PatchProject,
        patchesRoot: URL? = nil,
        fileManager: FileManager = .default
    ) throws -> URL {
        try PatchPackageCodec.validate(project)
        let root = try patchesRoot ?? patchesRootURL(fileManager: fileManager)
        try fileManager.createDirectory(at: root, withIntermediateDirectories: true)
        if let existing = workspaceURL(
            projectID: project.id,
            patchesRoot: root,
            fileManager: fileManager
        ) {
            return existing
        }

        let destination = uniqueWorkspaceURL(
            named: project.name,
            in: root,
            fileManager: fileManager
        )
        let staging = root.appendingPathComponent(
            ".3106-workspace-\(UUID().uuidString)",
            isDirectory: true
        )
        defer { try? fileManager.removeItem(at: staging) }

        do {
            try fileManager.createDirectory(at: staging, withIntermediateDirectories: false)
            for bundleID in project.allBundleIdentifiers {
                let canonical = try PatchPathValidator.canonicalBundleIdentifier(bundleID)
                guard canonical == bundleID else { throw PatchPackageError.invalidProject }
                try fileManager.createDirectory(
                    at: staging.appendingPathComponent(bundleID, isDirectory: true),
                    withIntermediateDirectories: false
                )
            }
            for directory in project.directories {
                let target = try workspaceTarget(
                    bundleID: directory.bundleID,
                    relativePath: directory.relativePath,
                    workspaceRoot: staging,
                    isDirectory: true
                )
                try fileManager.createDirectory(at: target, withIntermediateDirectories: true)
            }
            for rule in project.rules {
                let target = try workspaceTarget(
                    bundleID: rule.bundleID,
                    relativePath: rule.relativePath,
                    workspaceRoot: staging,
                    isDirectory: false
                )
                try fileManager.createDirectory(
                    at: target.deletingLastPathComponent(),
                    withIntermediateDirectories: true
                )
                guard !fileManager.fileExists(atPath: target.path) else {
                    throw PatchPackageError.duplicateTarget
                }
                try rule.replacementData.write(to: target, options: [.atomic, .completeFileProtection])
            }
            try writeManifest(
                Manifest(
                    schemaVersion: manifestSchemaVersion,
                    projectID: project.id,
                    displayName: project.name
                ),
                workspaceURL: staging
            )
            try fileManager.moveItem(at: staging, to: destination)
            setCachedWorkspace(destination, for: project.id)
            writeSyncStateIfPossible(for: project, workspaceURL: destination, fileManager: fileManager)
            return destination
        } catch let error as PatchPackageError {
            throw error
        } catch {
            throw PatchPackageError.invalidProject
        }
    }

    static func ensureWorkspace(
        for project: PatchProject,
        patchesRoot: URL? = nil,
        fileManager: FileManager = .default
    ) throws -> URL {
        let root = try patchesRoot ?? patchesRootURL(fileManager: fileManager)
        if let existing = workspaceURL(
            projectID: project.id,
            patchesRoot: root,
            fileManager: fileManager
        ) {
            return existing
        }
        return try createWorkspace(for: project, patchesRoot: root, fileManager: fileManager)
    }

    static func replaceWorkspace(
        with project: PatchProject,
        patchesRoot: URL? = nil,
        fileManager: FileManager = .default
    ) throws -> URL {
        let root = try patchesRoot ?? patchesRootURL(fileManager: fileManager)
        let existing = workspaceURL(
            projectID: project.id,
            patchesRoot: root,
            fileManager: fileManager
        )
        let displaced = root.appendingPathComponent(
            ".3106-displaced-workspace-\(UUID().uuidString)",
            isDirectory: true
        )

        if let existing {
            try fileManager.moveItem(at: existing, to: displaced)
        }
        do {
            let replacement = try createWorkspace(
                for: project,
                patchesRoot: root,
                fileManager: fileManager
            )
            if fileManager.fileExists(atPath: displaced.path) {
                try fileManager.removeItem(at: displaced)
            }
            setCachedWorkspace(replacement, for: project.id)
            return replacement
        } catch {
            if let replacement = workspaceURL(
                projectID: project.id,
                patchesRoot: root,
                fileManager: fileManager
            ) {
                try? fileManager.removeItem(at: replacement)
            }
            if let existing, fileManager.fileExists(atPath: displaced.path) {
                try? fileManager.moveItem(at: displaced, to: existing)
            }
            throw error
        }
    }

    static func workspaceURL(
        projectID: UUID,
        patchesRoot: URL? = nil,
        fileManager: FileManager = .default
    ) -> URL? {
        // Fast path: an already-resolved workspace for this process.
        if patchesRoot == nil, let cached = cachedWorkspace(for: projectID),
           let manifest = try? readManifest(workspaceURL: cached),
           manifest.schemaVersion == manifestSchemaVersion,
           manifest.projectID == projectID {
            return cached
        }
        guard let root = try? patchesRoot ?? patchesRootURL(fileManager: fileManager),
              let candidates = try? fileManager.contentsOfDirectory(
                at: root,
                includingPropertiesForKeys: [.isDirectoryKey, .isSymbolicLinkKey],
                options: [.skipsHiddenFiles]
              ) else { return nil }

        for candidate in candidates {
            guard let values = try? candidate.resourceValues(
                forKeys: [.isDirectoryKey, .isSymbolicLinkKey]
            ), values.isDirectory == true, values.isSymbolicLink != true,
                  let manifest = try? readManifest(workspaceURL: candidate),
                  manifest.schemaVersion == manifestSchemaVersion,
                  manifest.projectID == projectID else { continue }
            if patchesRoot == nil { setCachedWorkspace(candidate, for: projectID) }
            return candidate
        }
        return nil
    }

    // MARK: - Workspace lookup cache

    private static func cachedWorkspace(for projectID: UUID) -> URL? {
        cacheLock.lock()
        defer { cacheLock.unlock() }
        return workspaceCache[projectID]
    }

    private static func setCachedWorkspace(_ url: URL, for projectID: UUID) {
        cacheLock.lock()
        workspaceCache[projectID] = url
        cacheLock.unlock()
    }

    private static func removeCachedWorkspace(for projectID: UUID) {
        cacheLock.lock()
        workspaceCache.removeValue(forKey: projectID)
        cacheLock.unlock()
    }

    // MARK: - Sync state (skip package re-encode when workspace is unchanged)

    /// Records the stat identity of every rule file in the workspace right
    /// after it was created from the same project that was saved to the
    /// package. `synchronizeWorkspace` can then skip re-encoding the whole
    /// package when nothing in the workspace changed.
    /// The sync marker lives beside the workspace folder (hidden file in the
    /// Patches root), never inside it, so workspace enumeration only ever sees
    /// bundle folders.
    private static func syncStateURL(projectID: UUID, workspaceURL: URL) -> URL {
        workspaceURL.deletingLastPathComponent()
            .appendingPathComponent(".3106-sync-\(projectID.uuidString).plist")
    }

    static func writeSyncStateIfPossible(
        for project: PatchProject,
        workspaceURL: URL,
        fileManager: FileManager = .default
    ) {
        // Clean up the legacy in-workspace marker if an earlier build left one.
        try? fileManager.removeItem(at: workspaceURL.appendingPathComponent(syncStateFilename))
        let stateURL = syncStateURL(projectID: project.id, workspaceURL: workspaceURL)
        var entries: [SyncState.Entry] = []
        for rule in project.rules {
            guard let target = try? workspaceTarget(
                bundleID: rule.bundleID,
                relativePath: rule.relativePath,
                workspaceRoot: workspaceURL,
                isDirectory: false
            ), let info = statInfo(target) else {
                // Incomplete state -> remove any old marker so the next sync
                // performs the full safe path.
                try? fileManager.removeItem(at: stateURL)
                return
            }
            entries.append(SyncState.Entry(
                bundleID: rule.bundleID,
                relativePath: rule.relativePath,
                size: info.size,
                mtimeSec: info.mtimeSec,
                mtimeNsec: info.mtimeNsec
            ))
        }
        let state = SyncState(
            schemaVersion: syncStateSchemaVersion,
            projectID: project.id,
            entries: entries
        )
        let encoder = PropertyListEncoder()
        encoder.outputFormat = .binary
        guard let data = try? encoder.encode(state) else { return }
        try? data.write(
            to: stateURL,
            options: [.atomic, .completeFileProtection]
        )
    }

    static func syncStateMatches(
        project: PatchProject,
        workspaceURL: URL,
        fileManager: FileManager = .default
    ) -> Bool {
        let stateURL = syncStateURL(projectID: project.id, workspaceURL: workspaceURL)
        guard let data = try? Data(contentsOf: stateURL),
              let state = try? PropertyListDecoder().decode(SyncState.self, from: data),
              state.schemaVersion == syncStateSchemaVersion,
              state.projectID == project.id,
              state.entries.count == project.rules.count else {
            return false
        }
        var byKey: [String: SyncState.Entry] = [:]
        for entry in state.entries {
            byKey[entry.bundleID + "\0" + entry.relativePath] = entry
        }
        for rule in project.rules {
            guard let entry = byKey[rule.bundleID + "\0" + rule.relativePath],
                  let target = try? workspaceTarget(
                    bundleID: rule.bundleID,
                    relativePath: rule.relativePath,
                    workspaceRoot: workspaceURL,
                    isDirectory: false
                  ),
                  let info = statInfo(target),
                  info.size == entry.size,
                  info.mtimeSec == entry.mtimeSec,
                  info.mtimeNsec == entry.mtimeNsec else {
                return false
            }
        }
        return true
    }

    private static func statInfo(_ url: URL) -> (size: Int64, mtimeSec: Int64, mtimeNsec: Int64)? {
        let path = url.standardizedFileURL.path
        var info = stat()
        guard lstat(path, &info) == 0, (info.st_mode & S_IFMT) == S_IFREG else { return nil }
        return (Int64(info.st_size), Int64(info.st_mtimespec.tv_sec), Int64(info.st_mtimespec.tv_nsec))
    }

    static func snapshot(
        baseProject: PatchProject,
        workspaceURL: URL,
        fileManager: FileManager = .default
    ) throws -> PatchProject {
        let root = workspaceURL.standardizedFileURL
        let rootValues = try root.resourceValues(
            forKeys: [.isDirectoryKey, .isSymbolicLinkKey]
        )
        guard rootValues.isDirectory == true, rootValues.isSymbolicLink != true else {
            throw PatchPackageError.invalidProject
        }
        let manifest = try readManifest(workspaceURL: root)
        guard manifest.schemaVersion == manifestSchemaVersion,
              manifest.projectID == baseProject.id else {
            throw PatchPackageError.invalidProject
        }

        let oldRuleIDs = Dictionary(uniqueKeysWithValues: baseProject.rules.map {
            (targetKey(bundleID: $0.bundleID, relativePath: $0.relativePath), $0.id)
        })
        let oldDirectoryIDs = Dictionary(uniqueKeysWithValues: baseProject.directories.map {
            (targetKey(bundleID: $0.bundleID, relativePath: $0.relativePath), $0.id)
        })

        let topLevel = try fileManager.contentsOfDirectory(
            at: root,
            includingPropertiesForKeys: [
                .isDirectoryKey,
                .isRegularFileKey,
                .isSymbolicLinkKey
            ],
            options: []
        ).filter { url in
            // Workspace metadata files (manifest, sync markers) are never
            // bundle folders; ignore every hidden top-level entry.
            let name = url.lastPathComponent
            return name != manifestFilename
                && name != syncStateFilename
                && !name.hasPrefix(".")
        }

        var discoveredBundles: [String] = []
        var directories: [PatchDirectory] = []
        var rules: [PatchRule] = []
        for bundleURL in topLevel.sorted(by: { $0.lastPathComponent < $1.lastPathComponent }) {
            let values = try bundleURL.resourceValues(
                forKeys: [.isDirectoryKey, .isRegularFileKey, .isSymbolicLinkKey]
            )
            guard values.isDirectory == true,
                  values.isSymbolicLink != true,
                  values.isRegularFile != true else {
                throw PatchPackageError.invalidProject
            }
            let bundleID = try PatchPathValidator.canonicalBundleIdentifier(bundleURL.lastPathComponent)
            guard bundleID == bundleURL.lastPathComponent else {
                throw PatchPackageError.invalidBundleIdentifier
            }
            discoveredBundles.append(bundleID)

            var enumerationFailed = false
            guard let enumerator = fileManager.enumerator(
                at: bundleURL,
                includingPropertiesForKeys: [
                    .isDirectoryKey,
                    .isRegularFileKey,
                    .isSymbolicLinkKey
                ],
                options: [],
                errorHandler: { _, _ in
                    enumerationFailed = true
                    return false
                }
            ) else {
                throw PatchPackageError.invalidProject
            }
            while let item = enumerator.nextObject() as? URL {
                let itemValues = try item.resourceValues(
                    forKeys: [.isDirectoryKey, .isRegularFileKey, .isSymbolicLinkKey]
                )
                if itemValues.isSymbolicLink == true {
                    if itemValues.isDirectory == true { enumerator.skipDescendants() }
                    throw PatchPackageError.symbolicLinkUnsupported
                }
                let relativePath = try relativePath(for: item, bundleRoot: bundleURL)
                let key = targetKey(bundleID: bundleID, relativePath: relativePath)
                if itemValues.isDirectory == true {
                    directories.append(PatchDirectory(
                        id: oldDirectoryIDs[key] ?? UUID(),
                        bundleID: bundleID,
                        relativePath: relativePath
                    ))
                } else if itemValues.isRegularFile == true {
                    rules.append(PatchRule(
                        id: oldRuleIDs[key] ?? UUID(),
                        bundleID: bundleID,
                        relativePath: relativePath,
                        replacementFilename: item.lastPathComponent,
                        replacementData: try Data(contentsOf: item, options: .mappedIfSafe)
                    ))
                } else {
                    throw PatchPackageError.invalidProject
                }
            }
            guard !enumerationFailed else { throw PatchPackageError.invalidProject }
        }

        var orderedBundles: [String] = []
        let discoveredSet = Set(discoveredBundles)
        for bundleID in baseProject.bundleIdentifiers where discoveredSet.contains(bundleID) {
            if !orderedBundles.contains(bundleID) { orderedBundles.append(bundleID) }
        }
        for bundleID in discoveredBundles where !orderedBundles.contains(bundleID) {
            orderedBundles.append(bundleID)
        }

        let project = PatchProject(
            id: baseProject.id,
            name: manifest.displayName,
            author: baseProject.author,
            isPrivate: baseProject.isPrivate,
            createdAt: baseProject.createdAt,
            updatedAt: Date(),
            bundleIdentifiers: orderedBundles,
            directories: directories.sorted {
                targetKey(bundleID: $0.bundleID, relativePath: $0.relativePath)
                    < targetKey(bundleID: $1.bundleID, relativePath: $1.relativePath)
            },
            rules: rules.sorted {
                targetKey(bundleID: $0.bundleID, relativePath: $0.relativePath)
                    < targetKey(bundleID: $1.bundleID, relativePath: $1.relativePath)
            }
        )
        try PatchPackageCodec.validate(project)
        return project
    }

    static func deleteWorkspace(
        projectID: UUID,
        fileManager: FileManager = .default
    ) throws {
        guard let workspace = workspaceURL(projectID: projectID, fileManager: fileManager) else {
            return
        }
        try fileManager.removeItem(at: workspace)
        try? fileManager.removeItem(at: syncStateURL(projectID: projectID, workspaceURL: workspace))
        removeCachedWorkspace(for: projectID)
    }

    private static func workspaceTarget(
        bundleID: String,
        relativePath: String,
        workspaceRoot: URL,
        isDirectory: Bool
    ) throws -> URL {
        let bundle = try PatchPathValidator.canonicalBundleIdentifier(bundleID)
        let path = try PatchPathValidator.canonicalRelativePath(relativePath)
        let bundleRoot = workspaceRoot.appendingPathComponent(bundle, isDirectory: true)
        let target = bundleRoot.appendingPathComponent(path, isDirectory: isDirectory).standardizedFileURL
        guard target.path.hasPrefix(bundleRoot.path + "/") else {
            throw PatchPackageError.unsafeTargetPath
        }
        return target
    }

    private static func relativePath(for item: URL, bundleRoot: URL) throws -> String {
        let rootPath = bundleRoot.standardizedFileURL.path
        let itemPath = item.standardizedFileURL.path
        guard itemPath.hasPrefix(rootPath + "/") else {
            throw PatchPackageError.unsafeTargetPath
        }
        return try PatchPathValidator.canonicalRelativePath(
            String(itemPath.dropFirst(rootPath.count + 1))
        )
    }

    private static func targetKey(bundleID: String, relativePath: String) -> String {
        bundleID + "\0" + relativePath
    }

    private static func uniqueWorkspaceURL(
        named rawName: String,
        in root: URL,
        fileManager: FileManager
    ) -> URL {
        let base = sanitizedName(rawName)
        var candidate = root.appendingPathComponent(base, isDirectory: true)
        var suffix = 2
        while fileManager.fileExists(atPath: candidate.path) {
            candidate = root.appendingPathComponent("\(base) \(suffix)", isDirectory: true)
            suffix += 1
        }
        return candidate
    }

    private static func sanitizedName(_ rawName: String) -> String {
        let forbidden = CharacterSet(charactersIn: "/:\0").union(.controlCharacters)
        let scalars = rawName.unicodeScalars.map { forbidden.contains($0) ? "-" : String($0) }
        let result = scalars.joined()
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .prefix(80)
        return result.isEmpty ? "Patch" : String(result)
    }

    private static func writeManifest(_ manifest: Manifest, workspaceURL: URL) throws {
        let encoder = PropertyListEncoder()
        encoder.outputFormat = .binary
        let data = try encoder.encode(manifest)
        try data.write(
            to: workspaceURL.appendingPathComponent(manifestFilename),
            options: [.atomic, .completeFileProtection]
        )
    }

    private static func readManifest(workspaceURL: URL) throws -> Manifest {
        let data = try Data(
            contentsOf: workspaceURL.appendingPathComponent(manifestFilename),
            options: .mappedIfSafe
        )
        return try PropertyListDecoder().decode(Manifest.self, from: data)
    }
}
