import SwiftUI
import UIKit

private struct AppUpdateNotice: Identifiable {
    let id = UUID()
    let version: String
    let notes: String
    let url: URL?
    let required: Bool
}

/// Root of the app: a valid license key is required before the MRCY/Demon panel.
/// Anti-crack guard runs on every launch and foreground transition.
struct MRCYRootView: View {
    @EnvironmentObject private var patchStore: PatchProjectStore
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var license = LicenseManager()
    @State private var updateNotice: AppUpdateNotice?
    @State private var securityIssue: String?

    var body: some View {
        ZStack {
            if let securityIssue {
                SecurityLockView(message: securityIssue)
                    .transition(.opacity)
            } else if license.state == .active {
                PatchProjectsView()
                    .transition(.opacity)
            } else if license.state == .locked {
                KeyGateView()
                    .transition(.opacity)
            } else {
                AppBackground()
                    .overlay(ProgressView().tint(AppTheme.accent))
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.22), value: license.state)
        .tint(AppTheme.accent)
        .imageScale(.small)
        .preferredColorScheme(.dark)
        .environmentObject(license)
        .patchStorePresentation(patchStore)
        .task {
            evaluateSecurity()
            await license.verifySaved()
            await checkForRemoteUpdate()
        }
        .onChange(of: scenePhase) { phase in
            guard phase == .active else { return }
            evaluateSecurity()
            Task { await license.verifySaved() }
        }
        .alert(item: $updateNotice) { notice in
            let message = notice.notes.isEmpty
                ? "Demon External \(notice.version) is available."
                : "Demon External \(notice.version) is available.\n\(notice.notes)"
            if notice.required {
                return Alert(
                    title: Text("Update Required"),
                    message: Text(message),
                    dismissButton: .default(Text("Update")) {
                        if let url = notice.url { UIApplication.shared.open(url) }
                    }
                )
            }
            return Alert(
                title: Text("Update Available"),
                message: Text(message),
                primaryButton: .default(Text("Update")) {
                    if let url = notice.url { UIApplication.shared.open(url) }
                },
                secondaryButton: .cancel(Text("Later"))
            )
        }
    }

    private func evaluateSecurity() {
        securityIssue = AntiCrackGuard.securityVerdict()
    }

    /// Checks the Admin Dashboard's published app update (live, no rebuild needed).
    @MainActor
    private func checkForRemoteUpdate() async {
        let base = await BackendConfig.resolveBaseURL()
        let url = base.appendingPathComponent("api/v1/app-update")
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        request.timeoutInterval = 8
        request.setValue("no-cache", forHTTPHeaderField: "Cache-Control")
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode),
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return }
        guard (object["enabled"] as? Bool) == true else { return }
        let remoteBuild = (object["build"] as? NSNumber)?.intValue ?? 0
        let localBuild = Int(Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "") ?? 0
        guard remoteBuild > localBuild else { return }
        let version = (object["version"] as? String) ?? ""
        let urlString = (object["url"] as? String) ?? ""
        updateNotice = AppUpdateNotice(
            version: version.isEmpty ? "new version" : version,
            notes: (object["notes"] as? String) ?? "",
            url: URL(string: urlString),
            required: (object["required"] as? Bool) == true
        )
    }
}

/// Shown instead of the panel when the anti-crack guard detects tampering.
private struct SecurityLockView: View {
    let message: String

    var body: some View {
        ZStack {
            AppBackground()
            VStack(spacing: 12) {
                Image(systemName: "exclamationmark.shield.fill")
                    .font(.system(size: 42, weight: .bold))
                    .foregroundStyle(Color(red: 1.0, green: 0.35, blue: 0.40))
                Text("SECURITY CHECK FAILED")
                    .font(.system(size: 15, weight: .heavy, design: .rounded))
                    .kerning(1.4)
                    .foregroundStyle(.white)
                Text(message)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                Text("Please install the official build from the dashboard.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .padding(24)
            .appCard(padding: 22)
            .padding(.horizontal, 24)
        }
    }
}
