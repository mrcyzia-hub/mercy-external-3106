import Foundation
import Darwin

/// The container-access backend selected for the running OS.
///
/// - `kernel`: iOS 17/18 kernel exploit chain (unchanged from 3105).
/// - `badQuery`: the original bad_query grant for iOS 26.0–26.6.1.
/// - `worseQuery`: worse_query sandbox escape for iOS 26.7+ and 27.x.
enum SandboxBackend: String {
    case kernel
    case badQuery
    case worseQuery
    case hotd0g
    case direct
    case unsupported

    var displayName: String {
        switch self {
        case .kernel: return "kernel"
        case .badQuery: return "bad_query"
        case .worseQuery: return "worse_query"
        case .hotd0g: return "hotd0g"
        case .direct: return "direct"
        case .unsupported: return "unsupported"
        }
    }
}

/// One place for every sandbox grant. Callers keep treating the return value as
/// an opaque `Int64` handle, so the rest of the app did not need to change.
enum SandboxAccess {
    static var backend: SandboxBackend {
        let v = AppInfo.versionTuple
        if ExploitSupportPolicy.supportsKernelExploit(
            major: v.major,
            minor: v.minor,
            patch: v.patch,
            isA10: DeviceCPU.isA10
        ) {
            return .kernel
        }
        if ExploitSupportPolicy.supportsWorseQuery(major: v.major, minor: v.minor, patch: v.patch, build: AppInfo.cachedOSBuild) {
            return .worseQuery
        }
        if ExploitSupportPolicy.supportsBadQuery(major: v.major, minor: v.minor, patch: v.patch) {
            return .badQuery
        }
        // iOS 27.4–27.5.x: still try worse_query once; the real grant + write
        // probe decides whether this build is actually escaped. iOS 27.3
        // beta 2+ is covered by hotd0g below (worse_query was patched there).
        if ExploitSupportPolicy.supportsWorseQueryAttempt(major: v.major, minor: v.minor, patch: v.patch),
           v.minor >= 4 {
            if directAccessAvailable { return .direct }
            return .worseQuery
        }
        // iOS 16: direct / MHA container-access tier. hotd0g is never used on
        // iOS 16 (VoiceShortcuts reply shape differs and can terminate the
        // app). MHA lease activation happens during container resolution.
        if v.major == 16 { return .direct }
        // When the environment already allows direct container access
        // (TrollStore, no-sandbox entitlement, jailbreak) no grant is needed.
        if directAccessAvailable { return .direct }
        // hotd0g sandbox escape (VoiceShortcuts bookmark bug): iOS 16 signed
        // installs without direct access, iOS 18.7.2+, iOS 26.6.2+ past the
        // bad_query/worse_query windows, and iOS 27.3 beta 2+.
        if ExploitSupportPolicy.supportsHotd0g(
            major: v.major, minor: v.minor, patch: v.patch, build: AppInfo.cachedOSBuild
        ) {
            return .hotd0g
        }
        return .unsupported
    }

    // MARK: - Direct access (no-sandbox environment)

    private static let directLock = NSLock()
    private static var directCache: Bool?

    /// Real-I/O probe: can this process already open the shared data containers
    /// root without any sandbox extension? True on no-sandbox / TrollStore /
    /// jailbroken setups (notably iOS 16), false on stock sandboxed installs.
    static var directAccessAvailable: Bool {
        directLock.lock()
        if let cached = directCache { directLock.unlock(); return cached }
        directLock.unlock()
        var ok = false
        let root = ContainerStore.appDataRoot
        let fd = open(root, O_RDONLY | O_DIRECTORY | O_CLOEXEC)
        if fd >= 0 {
            ok = true
            close(fd)
        } else if let foreign = ContainerStore.resolveAppContainerPath(bundleID: "com.apple.Preferences") {
            var st = stat()
            ok = lstat(foreign, &st) == 0
        }
        directLock.lock()
        directCache = ok
        directLock.unlock()
        if ok { log("sandbox: direct container access available (no-sandbox environment)") }
        return ok
    }

    // MARK: - hotd0g (VoiceShortcuts bookmark sandbox escape)

    private static let hotd0gLock = NSLock()
    private static var hotd0gState: Bool?
    /// Synthetic positive handle. hotd0g consumes one process-wide sandbox
    /// extension for the whole containers tree, so grant/release come down to
    /// "permission already present" and never revoke it mid-flight.
    private static let hotd0gHandle: Int64 = 0x4844_3047

    @discardableResult
    private static func hotd0gEnsure() -> Bool {
        hotd0gLock.lock()
        defer { hotd0gLock.unlock() }
        if let cached = hotd0gState { return cached }
        // Hard safety gate: hotd0g is only safe on iOS 17+ for this app.
        guard ProcessInfo.processInfo.operatingSystemVersion.majorVersion >= 17 else {
            log("hotd0g: skipped on iOS < 17 (direct / MHA tier handles iOS 16)")
            hotd0gState = false
            return false
        }
        let connectInfo: [AnyHashable: Any] = hd_connect() as? [AnyHashable: Any] ?? [:]
        let connected = connectInfo["ok"] as? Bool ?? false
        guard connected else {
            log("hotd0g: VoiceShortcuts XPC unavailable — sign with a Siri-enabled profile and keep the bundle id")
            hotd0gState = false
            return false
        }
        // PhotosFileProvider traversal into the app-container tree. The
        // consumed extension covers /private/var/mobile/Containers and
        // everything under it (all app data containers).
        let root = "/private/var/mobile/Containers/Data/Application"
        let grantInfo: [AnyHashable: Any] = hd_photos_grant(root) as? [AnyHashable: Any] ?? [:]
        let ok = (grantInfo["ok"] as? Bool) ?? false
        if ok {
            log("hotd0g: container access active (token=\(grantInfo["tokenClass"] ?? "?") path=\(grantInfo["standardizedResolvedPath"] ?? root))")
            // Shared Media store (wallpapers, launch artwork, exports).
            let mediaInfo: [AnyHashable: Any] = hd_photos_grant("/private/var/mobile/Media") as? [AnyHashable: Any] ?? [:]
            log("hotd0g: media grant ok=\(mediaInfo["ok"] ?? false)")
        } else {
            log("hotd0g: grant failed stage=\(grantInfo["stage"] ?? "?") error=\(grantInfo["error"] ?? "?")")
        }
        hotd0gState = ok
        return ok
    }

    static var hotd0gAvailable: Bool { hotd0gEnsure() }

    // MARK: - hotd0g fallback (worse_query token failures)

    private static let hotd0gFallbackLock = NSLock()
    private static var hotd0gFallbackFailedAt: Date = .distantPast

    /// Folder-scoped hotd0g grant used when worse_query cannot issue or verify
    /// a token on this device (e.g. unusual App Group signing on iOS 26.7+/27.x).
    @discardableResult
    static func hotd0gGrantFolder(_ rawPath: String) -> Bool {
        let normalized = rawPath.hasPrefix("/var/") ? "/private" + rawPath : rawPath
        guard normalized.hasPrefix("/private/var/mobile/Containers") || normalized.hasPrefix("/private/var/mobile/Media") else {
            return false
        }
        hotd0gFallbackLock.lock()
        defer { hotd0gFallbackLock.unlock() }
        if Date().timeIntervalSince(hotd0gFallbackFailedAt) < 60 { return false }
        let connectInfo: [AnyHashable: Any] = hd_connect() as? [AnyHashable: Any] ?? [:]
        guard (connectInfo["ok"] as? Bool) ?? false else {
            hotd0gFallbackFailedAt = Date()
            log("hotd0g fallback: VoiceShortcuts XPC unavailable — \(connectInfo["error"] ?? "unknown")")
            return false
        }
        let info: [AnyHashable: Any] = hd_photos_grant(normalized) as? [AnyHashable: Any] ?? [:]
        let ok = (info["ok"] as? Bool) ?? false
        if ok {
            log("hotd0g fallback: folder grant OK path=\(normalized)")
        } else {
            hotd0gFallbackFailedAt = Date()
            log("hotd0g fallback: grant failed path=\(normalized) stage=\(info["stage"] ?? "?") error=\(info["error"] ?? "?")")
        }
        return ok
    }

    static var appGroup: String? {
        worse_query_app_group()
    }

    static var hasAppGroup: Bool { appGroup != nil }

    static var needsWorseQuery: Bool { backend == .worseQuery }

    /// System Data and System Groups are only reachable through worse_query on
    /// iOS 27; iOS 26 (either backend) and the kernel path keep their old
    /// visibility rules.
    static var systemAreasReachable: Bool {
        switch backend {
        case .kernel, .badQuery, .direct, .hotd0g:
            return true
        case .worseQuery:
            return AppInfo.versionTuple.major >= 27
        case .unsupported:
            return false
        }
    }

    /// True when the current backend can reach Shared/SystemGroup containers
    /// (MobileGestalt cache, ConfigurationProfiles → Supervised Mode, …).
    /// Only worse_query grants those on iOS 26.7+; the bad_query backend
    /// (iOS 26.0–26.6.1) covers app/daemon/group containers only, and the
    /// kernel backend reaches whatever the kernel permits but historically
    /// the 3105 lineage used it without SystemGroup writes.
    static var systemGroupWritable: Bool {
        // kernel (iOS 17/18) escapes the sandbox entirely and reaches system
        // groups; worse_query grants them on 26.7+/27. Only bad_query
        // (26.0-26.6.1) cannot.
        // hotd0g reaches app containers, Media and Library only; system groups
        // (MobileGestalt cache, ConfigurationProfiles) stay unreachable.
        backend == .worseQuery || backend == .kernel || backend == .direct
    }

    /// True when worse_query's App-Group technique is REQUIRED but the
    /// device cannot run it (e.g. iOS 26.0–26.6.1 on bad_query, or a
    /// missing App Group entitlement).
    static var systemGroupFeaturesUnavailable: Bool {
        !systemGroupWritable
    }

    /// System Groups' parent cannot be listed on 27.0.1; callers fall back to
    /// probing known container names.
    static var systemGroupParentListable: Bool {
        let v = AppInfo.versionTuple
        return !(v.major == 27 && v.minor == 0 && v.patch == 1)
    }

    /// Heals an interrupted Caches swap. Called once at launch.
    static func prepare() {
        guard backend == .worseQuery else { return }
        if worse_query_recover() {
            invalidateProbeCache()
        } else {
            log("sandbox: worse_query recovery failed even after reset — "
                + "open Settings → Reset Access Cache")
        }
    }

    /// A lightweight activation probe used by the UI. It verifies the App Group
    /// exists for worse_query, and that the previous grant path is usable for
    /// bad_query.
    static func probe() -> Bool {
        switch backend {
        case .kernel:
            return KernelExploit.hasKernelSandboxAccess()
        case .direct:
            return directAccessAvailable
        case .hotd0g:
            return hotd0gEnsure()
        case .badQuery:
            let handle = grant(path: ContainerStore.appDataRoot)
            if handle >= 0 {
                release(handle)
                return true
            }
            return false
        case .worseQuery:
            guard let group = appGroup,
                  let groupURL = FileManager.default.containerURL(
                    forSecurityApplicationGroupIdentifier: group
                  ) else {
                log("sandbox: no App Group entitlement — worse_query cannot run")
                return false
            }
            // Exercise the real query path on our own group container first;
            // the parent container root is not grantable on every iOS 26 build.
            // The writable grant runs the T-005 write probe, so a read-only
            // token no longer passes activation (spec D-04).
            if grant(path: groupURL.path, writable: true) >= 0 {
                return true
            }
            let handle = grant(path: ContainerStore.appDataRoot, writable: true)
            if handle >= 0 {
                return true
            }
            log("sandbox: worse_query probe failed on the App Group and app-data root")
            return false
        case .unsupported:
            return false
        }
    }

    // MARK: - Cached probe (T-006)

    private static let probeCacheLock = NSLock()
    private static var probeCache: (value: Bool, at: Date)?
    private static let probeCacheTTL: TimeInterval = 30

    /// `probe()` with a 30-second TTL cache. `hasSandboxAccess()` runs on
    /// every listFiles refresh (ContainerStore), so the real grant chain must
    /// not re-run per refresh. `invalidateWorseQueryCache()` clears this so a
    /// retry never trusts a stale probe result.
    static func probeCached() -> Bool {
        probeCacheLock.lock()
        if let cached = probeCache, Date().timeIntervalSince(cached.at) < probeCacheTTL {
            probeCacheLock.unlock()
            return cached.value
        }
        probeCacheLock.unlock()

        let value = probe()
        probeCacheLock.lock()
        probeCache = (value, Date())
        probeCacheLock.unlock()
        return value
    }

    /// Drops the 30s probe result. Must run after a repair, otherwise probe
    /// keeps reporting the pre-repair failure and every caller stays blocked.
    static func invalidateProbeCache() {
        probeCacheLock.lock()
        probeCache = nil
        probeCacheLock.unlock()
        hotd0gLock.lock()
        hotd0gState = nil
        hotd0gLock.unlock()
        worse_query_invalidate_caches()
    }

    private static let repairLock = NSLock()
    private static var lastRepairAt: Date = .distantPast
    private static let repairInterval: TimeInterval = 60

    /// Repairs the App Group's access cache at most once a minute. Returns
    /// true when it was reset, so the caller can retry the grant immediately.
    @discardableResult
    static func repairAccessCacheIfNeeded() -> Bool {
        repairLock.lock()
        defer { repairLock.unlock() }
        guard Date().timeIntervalSince(lastRepairAt) >= repairInterval else { return false }
        lastRepairAt = Date()
        let ok = worse_query_reset_access_cache()
        if ok {
            invalidateProbeCache()
            log("sandbox: access cache reset — retrying the grant chain")
        } else {
            log("sandbox: access cache reset failed — Settings → Reset Access Cache")
        }
        return ok
    }

    static func grant(path: String, writable: Bool = false) -> Int64 {
        let clean = path.hasSuffix("/") && path.count > 1 ? String(path.dropLast()) : path
        var handle: Int64
        switch backend {
        case .kernel, .direct:
            handle = -1
        case .hotd0g:
            // One process-wide extension covers /private/var/mobile/Containers;
            // anything outside that tree is not reachable through hotd0g.
            let normalized = clean.hasPrefix("/var/") ? "/private" + clean : clean
            if normalized.hasPrefix("/private/var/mobile/Containers") {
                handle = hotd0gEnsure() ? hotd0gHandle : -1
            } else {
                handle = -1
            }
        case .badQuery:
            var pathC = clean.utf8CString.map { Int8($0) }
            handle = bad_query(&pathC, true, nil, false)
        case .worseQuery:
            var pathC = clean.utf8CString.map { Int8($0) }
            // writable=true routes through grant_ex so a read-only token can
            // no longer fake a successful grant (spec D-03.3/D-04).
            handle = writable ? worse_query_grant_ex(&pathC, 1) : worse_query_grant(&pathC)
            // -5 = the App Group's Library/Caches is in a state the swap
            // cannot start from. Repair once (throttled) and ask again.
            if handle == -5, repairAccessCacheIfNeeded() {
                pathC = clean.utf8CString.map { Int8($0) }
                handle = writable ? worse_query_grant_ex(&pathC, 1) : worse_query_grant(&pathC)
            }
            // Fallback: worse_query could not issue/verify a token for this
            // folder (seen on iOS 26.7+/27.x with certain signing setups).
            // A folder-scoped hotd0g grant keeps writes working.
            if handle < 0, hotd0gGrantFolder(clean) {
                handle = hotd0gHandle
            }
        case .unsupported:
            handle = -1
        }
        // Diagnostics-only side effect (spec 02-00-ios27-grant-hardening):
        // the ~20 call sites keep treating the return value as opaque, so
        // failures surface here instead of being swallowed upstream.
        SandboxDiagnostics.record(code: handle, path: clean, backend: backend.displayName)
        return handle
    }

    /// Throwing variant for services that surface grant failures to the user
    /// instead of letting a negative handle cascade into a generic write error.
    static func grantOrThrow(path: String, writable: Bool = false) throws -> Int64 {
        let handle = grant(path: path, writable: writable)
        guard handle >= 0 else {
            throw GrantFailure.denied(
                code: handle,
                path: path,
                backend: backend.displayName
            )
        }
        return handle
    }

    /// Drops every cached worse_query token. Used by the retry path when a
    /// write hits EPERM/EACCES despite a successful grant — a stale token in
    /// the LRU cache is the usual suspect.
    static func invalidateWorseQueryCache() {
        guard backend == .worseQuery else { return }
        worse_query_forget_all()
        probeCacheLock.lock()
        probeCache = nil
        probeCacheLock.unlock()
        log("sandbox: worse_query token cache invalidated")
    }

    /// Grant → body → on EPERM/EACCES drop the token cache, re-grant and
    /// retry the body exactly once (spec D-05). Backend split:
    /// - kernel (iOS 17/18): grants do not exist here (-1 = "not needed"),
    ///   the body runs bare, exactly like the pre-hardening call sites that
    ///   ignored the handle.
    /// - badQuery (26.0–26.6.1): legacy grant-then-run semantics, no retry
    ///   (that backend has its own, already-verified behavior).
    /// - worseQuery (26.7+/27): the full retry chain via GrantRetry.withRetry.
    ///
    /// macOS harness note: on macOS the backend resolves to worseQuery
    /// (Darwin 27) but grants are meaningless — grant returns -1 and the
    /// verify_* harnesses rely on that being non-fatal — so the retry chain
    /// is iOS-only.
    static func withGrant<T>(
        directory: String,
        writable: Bool = false,
        body: () throws -> T
    ) throws -> T {
        switch backend {
        case .kernel, .direct, .hotd0g:
            return try body()
        case .badQuery:
            _ = grant(path: directory)
            return try body()
        case .worseQuery:
#if os(iOS)
            return try GrantRetry.withRetry(
                directory: directory,
                backend: backend.displayName,
                grant: { grant(path: $0, writable: writable) },
                invalidate: { invalidateWorseQueryCache() },
                body: body
            )
#else
            _ = grant(path: directory, writable: writable)
            return try body()
#endif
        case .unsupported:
            throw GrantFailure.denied(
                code: -1,
                path: directory,
                backend: backend.displayName
            )
        }
    }

    static func release(_ handle: Int64) {
        guard handle >= 0 else { return }
        switch backend {
        case .kernel, .direct, .hotd0g:
            break
        case .badQuery:
            bad_query_release(handle)
        case .worseQuery:
            if handle == hotd0gHandle { break }
            worse_query_release(handle)
        case .unsupported:
            break
        }
    }
}