import Foundation
import Combine

/// A feature published from the MRCY Admin Dashboard backend.
struct RemotePatch: Codable, Identifiable, Equatable {
    let id: String
    let name: String
    let subtitle: String?
    let icon: String?
    let category: String
    /// "normal" (Free Fire Normal) or "max" (Free Fire MAX).
    let game: String?
    let fileName: String
    let updatedAt: String?

    var gameKey: String {
        let raw = (game ?? "").trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return (raw.contains("max") || raw.contains("pubg")) ? "max" : "normal"
    }

    var displaySubtitle: String {
        let value = (subtitle ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return value.isEmpty ? "SAFE" : value
    }
}

private struct RemoteContentResponse: Codable {
    struct GameContent: Codable {
        let title: String?
        let sections: [String: [RemotePatch]]
    }
    let games: [String: GameContent]
    let tier: String?
}

/// Loads the remote content managed from the Admin Dashboard backend and
/// installs downloaded `.3105` packages into the local library.
final class RemotePatchService: ObservableObject {
    static let shared = RemotePatchService()

    @Published private(set) var patches: [RemotePatch] = []
    @Published private(set) var isLoading = false
    @Published private(set) var lastError: String?
    /// License tier reported by the backend content API: "simple" (M-Bot / AimBot only) or "pro" (all features).
    @Published private(set) var licenseTier: String = "pro"

    private var activeBaseURL: URL?
    private let mapKey = "mrcy.remotePatchPackageMap"

    private init() {}

    /// Legacy GitHub-hosted catalog (used automatically when the backend is unreachable).
    private struct LegacyIndex: Codable {
        struct Item: Codable {
            let id: String
            let name: String
            let subtitle: String?
            let category: String
            let section: String?
            let game: String?
            let fileName: String
            let updatedAt: String?
        }
        let patches: [Item]
    }

    private static let legacyBase = URL(string: "https://raw.githubusercontent.com/mrcyzia-hub/3105-patches/main/patches/")!

    @MainActor
    func refresh() async {
        if isLoading { return }
        isLoading = true
        defer { isLoading = false }
        do {
            let base = await BackendConfig.resolveBaseURL()
            let url = base.appendingPathComponent("api/v1/content")
            var request = URLRequest(url: url)
            request.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData
            request.timeoutInterval = 6
            request.setValue("no-cache", forHTTPHeaderField: "Cache-Control")
            // Send the active license credentials so the backend can gate options by key type (Simple / Pro).
            let licenseToken = UserDefaults.standard.string(forKey: "mrcy.license.token") ?? ""
            let licenseKey = UserDefaults.standard.string(forKey: "mrcy.license.key") ?? ""
            if !licenseToken.isEmpty { request.setValue(licenseToken, forHTTPHeaderField: "x-license-token") }
            if !licenseKey.isEmpty { request.setValue(licenseKey, forHTTPHeaderField: "x-license-key") }
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
                throw URLError(.badServerResponse)
            }
            let decoded = try JSONDecoder().decode(RemoteContentResponse.self, from: data)
            licenseTier = (decoded.tier == "simple") ? "simple" : "pro"
            var flat: [RemotePatch] = []
            for (gameKey, game) in decoded.games {
                for (sectionKey, list) in game.sections {
                    for item in list {
                        flat.append(RemotePatch(
                            id: item.id,
                            name: item.name,
                            subtitle: item.subtitle,
                            icon: item.icon,
                            category: sectionKey,
                            game: gameKey,
                            fileName: item.fileName,
                            updatedAt: item.updatedAt
                        ))
                    }
                }
            }
            activeBaseURL = base
            patches = flat
            lastError = nil
        } catch {
            // Fallback: static catalog in the GitHub repo so the panel keeps working offline.
            do {
                var request = URLRequest(url: Self.legacyBase.appendingPathComponent("index.json"))
                request.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData
                request.timeoutInterval = 15
                request.setValue("no-cache", forHTTPHeaderField: "Cache-Control")
                let (data, response) = try await URLSession.shared.data(for: request)
                guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
                    throw URLError(.badServerResponse)
                }
                let legacy = try JSONDecoder().decode(LegacyIndex.self, from: data)
                activeBaseURL = Self.legacyBase
                patches = legacy.patches.map { item in
                    let legacyGame = (item.game ?? "").lowercased()
                    let section = (item.section ?? "").lowercased()
                    let gameKey = (legacyGame.contains("max") || legacyGame.contains("pubg") || section.contains("max"))
                        ? "max" : "normal"
                    return RemotePatch(
                        id: item.id,
                        name: item.name,
                        subtitle: item.subtitle,
                        icon: nil,
                        category: item.category.lowercased(),
                        game: gameKey,
                        fileName: item.fileName,
                        updatedAt: item.updatedAt
                    )
                }
                lastError = nil
            } catch {
                lastError = error.localizedDescription
            }
        }
    }

    func downloadURL(for patch: RemotePatch) -> URL {
        let base = activeBaseURL ?? BackendConfig.localDefault
        return base.appendingPathComponent("files").appendingPathComponent(patch.fileName)
    }

    // MARK: - Remote → local mapping

    private var mapping: [String: String] {
        get { (UserDefaults.standard.dictionary(forKey: mapKey) as? [String: String]) ?? [:] }
        set { UserDefaults.standard.set(newValue, forKey: mapKey) }
    }

    func localProjectID(for patch: RemotePatch) -> UUID? {
        guard let raw = mapping[patch.id] else { return nil }
        return UUID(uuidString: raw)
    }

    private func setLocalProjectID(_ projectID: UUID, for patch: RemotePatch) {
        var current = mapping
        current[patch.id] = projectID.uuidString
        mapping = current
    }

    /// Returns the installed local library item for a remote patch, if any.
    func installedItem(for patch: RemotePatch, in items: [PatchLibraryItem]) -> PatchLibraryItem? {
        guard let projectID = localProjectID(for: patch) else { return nil }
        return items.first(where: { $0.id == projectID })
    }

    /// Downloads the package from the backend when needed, installs it into the
    /// local patch library and returns the local item.
    @MainActor
    func ensureInstalled(_ patch: RemotePatch, store: PatchProjectStore) async throws -> PatchLibraryItem {
        if let existing = installedItem(for: patch, in: store.items) {
            return existing
        }
        var request = URLRequest(url: downloadURL(for: patch))
        request.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        request.timeoutInterval = 180
        request.setValue("no-cache", forHTTPHeaderField: "Cache-Control")
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw URLError(.badServerResponse)
        }
        let installedID: UUID = try await Task.detached(priority: .userInitiated) {
            let summary = try PatchPackageCodec.inspect(data)
            if summary.isPasswordProtected {
                throw PatchPackageError.invalidPasswordOrCorruptedPackage
            }
            let decoded = try PatchPackageCodec.decode(data, password: nil)
            let existingURL = PatchProjectLibrary.load()
                .first(where: { $0.id == summary.packageID })?.packageURL
            try PatchProjectLibrary.installImportedPackage(
                data: data,
                decoded: decoded,
                summary: summary,
                existingURL: existingURL
            )
            return summary.packageID
        }.value
        setLocalProjectID(installedID, for: patch)
        await store.reloadOnBackground()
        guard let item = store.items.first(where: { $0.id == installedID }) else {
            throw PatchPackageError.invalidProject
        }
        return item
    }

    /// Applies an installed library item (workspace projects are synced first).
    nonisolated static func apply(item: PatchLibraryItem) throws {
        guard let baseProject = item.project else {
            throw PatchPackageError.invalidProject
        }
        let started = Date()
        let project = item.summary.schemaVersion >= 2 && item.canInspectContents
            ? try PatchProjectLibrary.synchronizeWorkspace(item: item)
            : baseProject
        let synced = Date()
        _ = try DevicePatchService.apply(project: project)
        log(String(format: "patch: toggle ON sync=%.2fs device=%.2fs total=%.2fs",
                   synced.timeIntervalSince(started),
                   Date().timeIntervalSince(synced),
                   Date().timeIntervalSince(started)))
    }
}
