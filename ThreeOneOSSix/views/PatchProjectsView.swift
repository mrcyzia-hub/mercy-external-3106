import SwiftUI
import UIKit
import UniformTypeIdentifiers

private enum PatchPackagePickerPolicy {
    static let packageType = UTType(filenameExtension: "3105") ?? .data
    static let allowedContentTypes: [UTType] = [packageType, .data]
    static let copiesSelectedDocument = true
}

extension Notification.Name {
    /// Posted whenever a patch is applied or restored so every row stays in sync.
    static let patchActivationDidChange = Notification.Name("mrcy.patchActivationDidChange")
}

enum AppLinks {
    /// Official MRCY WhatsApp channel.
    static let whatsAppChannel = URL(string: "https://chat.whatsapp.com/IsV6DwhPkeJH40vC17XJV2?s=cl&p=i&iam=2")!
    /// Official MRCY channel (WhatsApp channel).
    static let officialChannel = URL(string: "https://whatsapp.com/channel/0029Vb9DUCQ3bbV7Vnf1j21a")!
}

/// The two supported games. Features and patches stay completely separate.
enum GameChoice: String, CaseIterable, Identifiable {
    case freeFireNormal = "normal"
    case freeFireMax = "max"

    var id: String { rawValue }

    var shortTitle: String {
        self == .freeFireNormal ? "FF Normal" : "FF Max"
    }

    var gameTag: String {
        self == .freeFireNormal ? "FF NORMAL" : "FF MAX"
    }

    var gameKey: String { rawValue }

    var symbol: String {
        self == .freeFireNormal ? "bolt.fill" : "crown.fill"
    }
}

enum PanelTab: String, CaseIterable, Identifiable {
    // Order defines the bottom tab bar: AIMBOT | HOLOGRAMS | MODE SKIN | EXTRAS | INFO
    case aim, hologram, skin, extras, info

    var id: String { rawValue }

    var title: String {
        switch self {
        case .aim: return "Aimbot"
        case .hologram: return "Holograms"
        case .skin: return "Mode Skin"
        case .extras: return "Extras"
        case .info: return "Info"
        }
    }

    var symbol: String {
        switch self {
        case .aim: return "flame.fill"
        case .hologram: return "square.3.layers.3d"
        case .skin: return "tshirt.fill"
        case .extras: return "square.grid.2x2.fill"
        case .info: return "info.circle.fill"
        }
    }

    var patchCategory: String {
        switch self {
        case .aim: return "app"
        case .hologram: return "hologram"
        case .skin: return "skin"
        case .extras: return "extras"
        case .info: return ""
        }
    }

    var defaultIcon: String {
        switch self {
        case .aim: return "scope"
        case .hologram: return "cube.transparent"
        case .skin: return "tshirt.fill"
        case .extras: return "square.grid.2x2.fill"
        case .info: return "info.circle.fill"
        }
    }
}

/// Main MRCY External panel: FF Normal / FF Max switch on top, feature list with
/// ON/OFF switches, and a 4-tab bottom bar.
struct PatchProjectsView: View {
    @Environment(\.appLanguage) private var language
    @EnvironmentObject private var store: PatchProjectStore
    @StateObject private var remote = RemotePatchService.shared
    @EnvironmentObject private var license: LicenseManager
    @State private var selectedGame: GameChoice = .freeFireNormal
    @State private var selectedTab: PanelTab = .aim
    @State private var showDeveloperInfo = false
    @State private var copiedKey = false
    @State private var channelURL: URL = AppLinks.officialChannel
    @State private var panelError: String?

    init(onOpenSettings: @escaping () -> Void = {}, onOpenLogs: @escaping () -> Void = {}) {
        _ = (onOpenSettings, onOpenLogs)
    }

    private func remotePatches(in category: String, for game: GameChoice) -> [RemotePatch] {
        remote.patches.filter {
            $0.category.lowercased() == category && $0.gameKey == game.gameKey
        }
    }

    var body: some View {
        CompatNavigationStack {
            ZStack {
                AppBackground()

                ScrollView {
                    VStack(spacing: 14) {
                        wordmark

                        if let panelError {
                            Text(panelError)
                                .font(.system(size: 12, weight: .semibold, design: .rounded))
                                .foregroundStyle(Color(red: 1.0, green: 0.35, blue: 0.40))
                                .multilineTextAlignment(.center)
                                .fixedSize(horizontal: false, vertical: true)
                                .padding(.horizontal, 6)
                                .transition(.opacity)
                        }

                        if selectedTab == .info {
                            infoContent
                        } else {
                            categoryContent
                        }

                        Text("DUAL PURPOSE • ZYVEX EXTERNAL")
                            .font(.system(size: 10, weight: .bold, design: .rounded))
                            .kerning(1.6)
                            .foregroundStyle(.white.opacity(0.32))
                            .padding(.top, 4)
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 6)
                    .padding(.bottom, 18)
                }
                .refreshable { await remote.refresh() }
                .compatScrollDismissesKeyboard()
            }
            .safeAreaInset(edge: .bottom, spacing: 0) { tabBar }
            .navigationTitle("")
            .navigationBarTitleDisplayMode(.inline)
            .compatHideNavigationBar()
            .task {
                await remote.refresh()
                // Live sync: poll the backend so dashboard changes appear automatically.
                while !Task.isCancelled {
                    try? await Task.sleep(nanoseconds: 20_000_000_000)
                    if Task.isCancelled { break }
                    await remote.refresh()
                }
            }
            .alert("Developer Version", isPresented: $showDeveloperInfo) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("ZYVEX EXTERNAL — Official Build\nDeveloper: ZYVEX\nDual Purpose VIP Panel\nManaged through the official Admin Dashboard.")
            }
        }
    }

    // MARK: - Header

    private var wordmark: some View {
        VStack(spacing: 8) {
            HStack(spacing: 14) {
                MRCYBrandLogo(size: 64)
                VStack(alignment: .leading, spacing: 0) {
                    Text("ZYVEX")
                        .font(.system(size: 42, weight: .black, design: .rounded))
                        .italic()
                        .kerning(2)
                        .foregroundStyle(AppTheme.metalGradient)
                        .shadow(color: AppTheme.accent.opacity(0.45), radius: 12)
                    Text("EXTERNAL")
                        .font(.system(size: 24, weight: .black, design: .rounded))
                        .italic()
                        .kerning(5.5)
                        .foregroundStyle(AppTheme.brandGradient)
                        .shadow(color: AppTheme.accent.opacity(0.8), radius: 10)
                }
            }
            Rectangle()
                .fill(
                    LinearGradient(
                        colors: [Color.clear, AppTheme.accent.opacity(0.55), Color.clear],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
                .frame(height: 1)
                .padding(.horizontal, 34)
        }
        .padding(.top, 2)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text("ZYVEX EXTERNAL"))
    }

    // MARK: - Game toggle (FF Normal / FF Max)

    // MARK: - Free Fire selection (Free Fire Normal / Free Fire Max)

    private var gameToggle: some View {
        HStack(spacing: 12) {
            ForEach(GameChoice.allCases) { game in
                let selected = game == selectedGame
                Button {
                    selectedGame = game
                } label: {
                    Text(game == .freeFireNormal ? "Free Fire Normal" : "Free Fire Max")
                        .font(.system(size: 16, weight: .heavy, design: .rounded))
                        .kerning(0.4)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                        .foregroundStyle(selected ? Color.black.opacity(0.9) : Color.white.opacity(0.88))
                        .frame(maxWidth: .infinity)
                        .frame(height: 54)
                        .background(
                            ZStack {
                                RoundedRectangle(cornerRadius: 16, style: .continuous)
                                    .fill(
                                        selected
                                            ? AnyShapeStyle(
                                                LinearGradient(
                                                    colors: [
                                                        Color(red: 0.96, green: 0.96, blue: 0.98),
                                                        Color(red: 0.72, green: 0.72, blue: 0.76)
                                                    ],
                                                    startPoint: .top,
                                                    endPoint: .bottom
                                                )
                                            )
                                            : AnyShapeStyle(
                                                LinearGradient(
                                                    colors: [
                                                        Color(red: 0.15, green: 0.15, blue: 0.165),
                                                        Color(red: 0.075, green: 0.075, blue: 0.085)
                                                    ],
                                                    startPoint: .top,
                                                    endPoint: .bottom
                                                )
                                            )
                                    )
                                if selected {
                                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                                        .fill(
                                            LinearGradient(
                                                colors: [Color.white.opacity(0.55), Color.clear],
                                                startPoint: .top,
                                                endPoint: .center
                                            )
                                        )
                                }
                            }
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .strokeBorder(
                                    LinearGradient(
                                        colors: selected
                                            ? [Color.white, Color.white.opacity(0.55)]
                                            : [Color.white.opacity(0.30), Color.white.opacity(0.08)],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    ),
                                    lineWidth: selected ? 1.6 : 1.0
                                )
                        )
                        .shadow(color: Color.white.opacity(selected ? 0.22 : 0.05), radius: selected ? 14 : 5, x: 0, y: 3)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(game == .freeFireNormal ? "Free Fire Normal" : "Free Fire Max"))
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
    }

    // MARK: - Feature list for the selected game

    @ViewBuilder
    private var categoryContent: some View {
        let list = remotePatches(in: selectedTab.patchCategory, for: selectedGame)

        VStack(spacing: 12) {
            // Free Fire option: shown at the top of every feature section for both Normal and Max.
            gameToggle

            if remote.licenseTier == "simple" && selectedTab != .aim {
                lockedProCard
            } else if list.isEmpty && remote.isLoading {
                ProgressView()
                    .padding(.vertical, 34)
            } else if list.isEmpty {
                emptyCategoryCard
            } else {
                VStack(spacing: 10) {
                    ForEach(list) { patch in
                        PanelPatchRow(
                            patch: PanelPatch(
                                id: patch.id,
                                name: patch.name,
                                subtitle: patch.displaySubtitle,
                                icon: patch.icon ?? "",
                                section: selectedTab.patchCategory,
                                remotePatch: patch,
                                localItem: remote.installedItem(for: patch, in: store.items)
                            ),
                            onError: { message in
                                withAnimation(.easeInOut(duration: 0.2)) { panelError = message }
                            },
                            onSuccess: {
                                if panelError != nil {
                                    withAnimation(.easeInOut(duration: 0.2)) { panelError = nil }
                                }
                            }
                        )
                    }

                    if let error = remote.lastError {
                        Text("Could not refresh features: \(error)")
                            .font(.caption)
                            .foregroundStyle(Color(red: 1.0, green: 0.35, blue: 0.40))
                            .multilineTextAlignment(.center)
                            .padding(.top, 4)
                    }
                }
            }
        }
    }

    /// Shown on Hologram / Mod Skin / Extras tabs when the active key is a Simple Key.
    private var lockedProCard: some View {
        VStack(spacing: 10) {
            AppRowIcon(systemName: "lock.fill", symbolSize: 22, frameSize: 56)
            Text("PRO FEATURE LOCKED")
                .font(.system(size: 15, weight: .heavy, design: .rounded))
                .kerning(1.1)
                .foregroundStyle(.white)
            Text("\(selectedTab.title) options are locked for your Simple Key.\nUpgrade to a Pro Key to unlock Hologram, Mod Skin and Extras.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 20)
        .appCard(padding: 14)
    }

    private var emptyCategoryCard: some View {
        VStack(spacing: 10) {
            AppRowIcon(systemName: selectedTab.defaultIcon, symbolSize: 22, frameSize: 56)
            Text("No features yet")
                .font(.system(.headline, design: .rounded).weight(.bold))
                .foregroundStyle(.white)
            Text("\(selectedGame.shortTitle) • \(selectedTab.title)\nFeatures added from the Admin Dashboard appear here automatically.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Button {
                Task { await remote.refresh() }
            } label: {
                Label("Refresh", systemImage: "arrow.clockwise")
                    .font(.system(.subheadline, design: .rounded).weight(.bold))
            }
            .buttonStyle(.borderedProminent)
            .tint(AppTheme.accent)
        }
        .frame(maxWidth: .infinity)
        .appCard(padding: 22)
    }

    // MARK: - MORE (only the official WhatsApp channel)

    private var infoContent: some View {
        VStack(spacing: 10) {
            developerVersionCard
            subscriptionCard
            officialChannelCard
            supportedDevicesCard
            logoutButton
        }
        .task { await loadRemoteConfig() }
    }

    /// Pulls the channel link managed from the Telegram Admin Board so link updates apply automatically.
    private func loadRemoteConfig() async {
        let base = await BackendConfig.resolveBaseURL()
        guard let url = URL(string: "api/v1/config", relativeTo: base.appendingPathComponent("/")) else { return }
        var request = URLRequest(url: url)
        request.timeoutInterval = 10
        request.cachePolicy = .reloadIgnoringLocalCacheData
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode),
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return }
        if let link = object["channelLink"] as? String, let url = URL(string: link),
           let scheme = url.scheme?.lowercased(), scheme == "https" || scheme == "http" {
            channelURL = url
        }
    }

    // MARK: - Info section cards

    private var developerVersionCard: some View {
        HStack(spacing: 12) {
            AppRowIcon(systemName: "hammer.fill", symbolSize: 19, frameSize: 48)

            VStack(alignment: .leading, spacing: 3) {
                Text("DEVELOPER")
                    .font(.system(size: 11, weight: .heavy, design: .rounded))
                    .kerning(1.0)
                    .foregroundStyle(AppTheme.accentSecondary)
                Text("MRCY")
                    .font(.system(size: 16, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white)
            }

            Spacer(minLength: 4)
        }
        .appCard(padding: 12)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text("Developer MRCY"))
    }

    private var officialChannelCard: some View {
        Link(destination: channelURL) {
            HStack(spacing: 12) {
                AppRowIcon(systemName: "megaphone.fill", symbolSize: 19, frameSize: 48)

                VStack(alignment: .leading, spacing: 3) {
                    Text("OFFICIAL CHANNEL")
                        .font(.system(size: 11, weight: .heavy, design: .rounded))
                        .kerning(1.0)
                        .foregroundStyle(AppTheme.accentSecondary)
                    Text("Official Channel")
                        .font(.system(size: 16, weight: .heavy, design: .rounded))
                        .foregroundStyle(.white)
                    Text("Tap to open and join the official channel")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer(minLength: 4)

                Text("JOIN")
                    .font(.system(size: 12, weight: .heavy, design: .rounded))
                    .foregroundStyle(.black.opacity(0.85))
                    .padding(.horizontal, 14)
                    .frame(height: 32)
                    .background(
                        LinearGradient(
                            colors: [Color(red: 0.96, green: 0.96, blue: 0.98), Color(red: 0.72, green: 0.72, blue: 0.76)],
                            startPoint: .top,
                            endPoint: .bottom
                        ),
                        in: Capsule()
                    )
            }
            .appCard(padding: 12)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("Official Channel"))
    }

    private var supportedDevicesCard: some View {
        Text("16.0 – 27.3")
            .font(.system(size: 15, weight: .heavy, design: .rounded))
            .kerning(1.8)
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .appCard(padding: 14)
            .accessibilityLabel(Text("16.0 to 27.3"))
    }

    private var logoutButton: some View {
        Button {
            Task { await license.logout() }
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "power")
                    .font(.system(size: 14, weight: .bold))
                Text("LOGOUT")
                    .font(.system(size: 14, weight: .heavy, design: .rounded))
                    .kerning(1.6)
            }
            .foregroundStyle(Color(red: 1.0, green: 0.45, blue: 0.45))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 13)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(Color.white.opacity(0.05))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(Color(red: 1.0, green: 0.45, blue: 0.45).opacity(0.45), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("Logout"))
    }

    // MARK: - Live subscription status (connected to the real license/expiry data)

    private var subscriptionCard: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            subscriptionContent(now: context.date)
        }
    }

    private func subscriptionContent(now: Date) -> some View {
        let expiry = license.expiryDate
        let remaining = expiry.map { max(0, $0.timeIntervalSince(now)) } ?? 0
        let isActive = expiry != nil && remaining > 0
        let total = Int(remaining.rounded(.down))
        let days = total / 86400
        let hours = (total % 86400) / 3600
        let minutes = (total % 3600) / 60
        let seconds = total % 60
        let statusColor = isActive ? Color(red: 0.35, green: 0.90, blue: 0.55) : Color(red: 1.0, green: 0.42, blue: 0.42)
        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                AppRowIcon(systemName: "key.fill", symbolSize: 17, frameSize: 42)
                VStack(alignment: .leading, spacing: 2) {
                    Text("SUBSCRIPTION")
                        .font(.system(size: 11, weight: .heavy, design: .rounded))
                        .kerning(1.0)
                        .foregroundStyle(AppTheme.accentSecondary)
                    Text(isActive ? "ACTIVE" : "EXPIRED")
                        .font(.system(size: 17, weight: .heavy, design: .rounded))
                        .foregroundStyle(statusColor)
                }
                Spacer(minLength: 4)
                HStack(spacing: 5) {
                    Circle().fill(statusColor).frame(width: 7, height: 7)
                    Text("LIVE").font(.system(size: 10, weight: .heavy, design: .rounded)).kerning(1.2).foregroundStyle(.secondary)
                }
            }

            Rectangle().fill(Color.white.opacity(0.10)).frame(height: 1)

            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("LICENSE KEY")
                        .font(.system(size: 10.5, weight: .heavy, design: .rounded))
                        .kerning(1.0)
                        .foregroundStyle(AppTheme.accentSecondary)
                    Text(license.maskedKey)
                        .font(.system(size: 14, weight: .bold, design: .monospaced))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
                Spacer(minLength: 8)
                Button {
                    UIPasteboard.general.string = license.key ?? ""
                    copiedKey = true
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) { copiedKey = false }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: copiedKey ? "checkmark" : "doc.on.doc.fill")
                            .font(.system(size: 11, weight: .bold))
                        Text(copiedKey ? "COPIED" : "COPY")
                            .font(.system(size: 11, weight: .heavy, design: .rounded))
                            .kerning(0.8)
                    }
                    .foregroundStyle(.black.opacity(0.85))
                    .padding(.horizontal, 12)
                    .frame(height: 30)
                    .background(
                        LinearGradient(
                            colors: [Color(red: 0.96, green: 0.96, blue: 0.98), Color(red: 0.72, green: 0.72, blue: 0.76)],
                            startPoint: .top,
                            endPoint: .bottom
                        ),
                        in: Capsule()
                    )
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("Copy license key"))
            }

            Rectangle().fill(Color.white.opacity(0.10)).frame(height: 1)

            subscriptionRow("Key Status", isActive ? "Active" : "Expired", color: statusColor)
            subscriptionRow("Key Duration", subscriptionDurationText)
            subscriptionRow("Activation Date", subscriptionDateText(license.activatedAt))
            subscriptionRow("Remaining Time", isActive ? "\(days)d \(hours)h \(minutes)m \(seconds)s" : "Expired", color: isActive ? .white : statusColor)

            if isActive {
                HStack(spacing: 8) {
                    countdownBox(String(format: "%02d", days), label: "DAYS", color: statusColor)
                    countdownBox(String(format: "%02d", hours), label: "HOURS", color: statusColor)
                    countdownBox(String(format: "%02d", minutes), label: "MINUTES", color: statusColor)
                    countdownBox(String(format: "%02d", seconds), label: "SECONDS", color: statusColor)
                }
            } else {
                Text("EXPIRED")
                    .font(.system(size: 20, weight: .heavy, design: .rounded))
                    .kerning(3)
                    .foregroundStyle(statusColor)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(Color.white.opacity(0.05))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .strokeBorder(statusColor.opacity(0.45), lineWidth: 1)
                    )
            }
        }
        .appCard(padding: 14)
    }

    private var subscriptionDurationText: String {
        guard let seconds = license.durationSeconds, seconds > 0 else { return "—" }
        let value = Int(seconds.rounded())
        if value % 86400 == 0 {
            let days = value / 86400
            return days == 1 ? "1 Day" : "\(days) Days"
        }
        if value % 3600 == 0 {
            let hours = value / 3600
            return hours == 1 ? "1 Hour" : "\(hours) Hours"
        }
        return "\(max(1, value / 60)) Minutes"
    }

    private func subscriptionDateText(_ raw: String?) -> String {
        guard let date = LicenseManager.parseDate(raw) else { return "—" }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "dd MMM yyyy • hh:mm a"
        return formatter.string(from: date)
    }

    private func subscriptionRow(_ label: String, _ value: String, color: Color = .white) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(label)
                .font(.system(size: 12.5, weight: .semibold))
                .foregroundStyle(.secondary)
            Spacer(minLength: 12)
            Text(value)
                .font(.system(size: 12.5, weight: .bold, design: .rounded))
                .foregroundStyle(color)
                .multilineTextAlignment(.trailing)
        }
    }

    private func countdownBox(_ value: String, label: String, color: Color) -> some View {
        VStack(spacing: 3) {
            Text(value)
                .font(.system(size: 22, weight: .heavy, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(color)
            Text(label)
                .font(.system(size: 8.5, weight: .heavy, design: .rounded))
                .kerning(1.1)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color.white.opacity(0.06))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(AppTheme.accent.opacity(0.25), lineWidth: 1)
        )
    }

    // MARK: - Bottom tab bar

    private var tabBar: some View {
        HStack(spacing: 4) {
            ForEach(PanelTab.allCases) { tab in
                Button {
                    withAnimation(.easeInOut(duration: 0.16)) {
                        selectedTab = tab
                    }
                } label: {
                    VStack(spacing: 4) {
                        Image(systemName: tab.symbol)
                            .font(.system(size: 19, weight: .semibold))
                            .frame(height: 22)
                        Text(tab.title)
                            .font(.system(size: 10, weight: .bold, design: .rounded))
                            .kerning(0.2)
                            .lineLimit(1)
                            .minimumScaleFactor(0.65)
                    }
                    .foregroundStyle(selectedTab == tab ? AppTheme.accent : Color.white.opacity(0.68))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .background(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .fill(selectedTab == tab ? AppTheme.accent.opacity(0.16) : Color.clear)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .strokeBorder(
                                selectedTab == tab ? AppTheme.accent.opacity(0.55) : Color.clear,
                                lineWidth: 1
                            )
                    )
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(tab.title))
                .accessibilityAddTraits(selectedTab == tab ? .isSelected : [])
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 7)
        .background(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(Color(red: 0.10, green: 0.10, blue: 0.115).opacity(0.97))
                .overlay(
                    RoundedRectangle(cornerRadius: 28, style: .continuous)
                        .strokeBorder(AppTheme.accent.opacity(0.42), lineWidth: 1.2)
                )
                .shadow(color: Color.black.opacity(0.7), radius: 16, x: 0, y: 6)
                .shadow(color: AppTheme.accent.opacity(0.28), radius: 14, x: 0, y: 0)
        )
        .padding(.horizontal, 12)
        .padding(.bottom, 2)
    }

}

// MARK: - Unified feature row (remote or local)

private struct PanelPatch: Identifiable {
    let id: String
    let name: String
    let subtitle: String
    let icon: String
    let section: String
    let remotePatch: RemotePatch?
    let localItem: PatchLibraryItem?
}

private struct PanelPatchRow: View {
    @Environment(\.appLanguage) private var language
    @EnvironmentObject private var store: PatchProjectStore
    @ObservedObject private var remote = RemotePatchService.shared
    let patch: PanelPatch
    var onError: (String) -> Void = { _ in }
    var onSuccess: () -> Void = {}

    @State private var isOn = false
    @State private var isWorking = false
    @State private var statusText: String?
    @State private var restoreChangedPaths: [String] = []
    @State private var showChangedRestoreConfirmation = false

    private var currentLocalItem: PatchLibraryItem? {
        if let item = patch.localItem { return item }
        if let remotePatch = patch.remotePatch {
            return remote.installedItem(for: remotePatch, in: store.items)
        }
        return nil
    }

    private var currentProjectID: UUID? {
        if let item = currentLocalItem { return item.id }
        if let remotePatch = patch.remotePatch {
            return remote.localProjectID(for: remotePatch)
        }
        return nil
    }

    private var iconName: String {
        let custom = patch.icon.trimmingCharacters(in: .whitespacesAndNewlines)
        if !custom.isEmpty { return custom }
        switch patch.section.lowercased() {
        case "app", "aim": return "square.grid.2x2.fill"
        case "hologram": return "cube.transparent"
        case "skin": return "tshirt.fill"
        case "extras": return "ellipsis.circle.fill"
        default: return "square.grid.2x2.fill"
        }
    }

    var body: some View {
        HStack(spacing: 12) {
            AppRowIcon(systemName: iconName, symbolSize: 19, frameSize: 46)

            rowLabel

            Spacer(minLength: 4)

            actionButton
        }
        .appCard(padding: 11)
        .onAppear(perform: refreshState)
        .onReceive(NotificationCenter.default.publisher(for: .patchActivationDidChange)) { _ in
            refreshState()
        }
        .confirmationDialog(
            language.text("patch.restore_changed_title"),
            isPresented: $showChangedRestoreConfirmation,
            titleVisibility: .visible
        ) {
            Button(language.text("patch.restore_changed_action"), role: .destructive) {
                restorePatch(allowChangedTargets: true)
            }
            Button(language.text("common.cancel"), role: .cancel) {}
        } message: {
            Text(changedRestoreMessage)
        }
        .contextMenu {
            if let item = currentLocalItem {
                Button(role: .destructive) {
                    store.delete(item)
                } label: {
                    Label(language.text("common.delete"), systemImage: "trash")
                }
            }
        }
    }

    @ViewBuilder
    private var rowLabel: some View {
        if let item = currentLocalItem, !item.isLocked {
            NavigationLink {
                PatchProjectDetailView(store: store, projectID: item.id)
            } label: {
                rowText
            }
            .buttonStyle(.plain)
        } else {
            Button {
                if let item = currentLocalItem, item.isLocked {
                    store.requestUnlock(for: item)
                } else if patch.remotePatch != nil {
                    handleInject()
                }
            } label: {
                rowText
            }
            .buttonStyle(.plain)
        }
    }

    private var rowText: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(patch.name.uppercased())
                .font(.system(size: 16, weight: .heavy, design: .rounded))
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Text(statusText ?? patch.subtitle)
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
    }

    private var toggleBinding: Binding<Bool> {
        Binding(
            get: { isOn },
            set: { newValue in
                guard !isWorking else { return }
                if newValue {
                    handleInject()
                } else {
                    restorePatch()
                }
            }
        )
    }

    private var actionButton: some View {
        HStack(spacing: 6) {
            Text(isOn ? "ON" : "OFF")
                .font(.system(size: 11, weight: .heavy, design: .rounded))
                .kerning(0.4)
                .foregroundStyle(isOn ? AppTheme.accent : Color.white.opacity(0.55))
                .frame(width: 26, alignment: .trailing)

            Toggle("", isOn: toggleBinding)
                .labelsHidden()
                .toggleStyle(MercySwitchStyle())
                .disabled(isWorking)
                .accessibilityLabel(Text(isOn
                    ? "\(patch.name) is ON — turn off to restore original files"
                    : "\(patch.name) is OFF — turn on to apply"))
        }
    }

    // MARK: Actions

    private func refreshState() {
        if let projectID = currentProjectID {
            isOn = DevicePatchService.latestReceipt(projectID: projectID) != nil
        } else {
            isOn = false
        }
    }

    private func handleInject() {
        guard !isWorking else { return }
        onSuccess()
        if let item = currentLocalItem {
            if item.isLocked {
                store.requestUnlock(for: item)
                refreshState()
                return
            }
            isOn = true
            applyLocal(item: item)
            return
        }
        guard let remotePatch = patch.remotePatch else {
            refreshState()
            return
        }
        isOn = true
        downloadAndApply(remotePatch)
    }

    private func applyLocal(item: PatchLibraryItem) {
        isWorking = true
        statusText = "APPLYING…"
        Task { @MainActor in
            do {
                try await Task.detached(priority: .userInitiated) {
                    try RemotePatchService.apply(item: item)
                }.value
                isWorking = false
                statusText = nil
                refreshState()
                store.reload()
                NotificationCenter.default.post(name: .patchActivationDidChange, object: nil)
            } catch let error as PatchPackageError {
                finishFailure(errorKey(for: error), errorArgument(for: error))
            } catch {
                finishFailure("patch.error.apply", nil, detail: (error as NSError).localizedDescription)
            }
        }
    }

    private func downloadAndApply(_ remotePatch: RemotePatch) {
        isWorking = true
        statusText = "DOWNLOADING…"
        Task { @MainActor in
            do {
                let item = try await RemotePatchService.shared.ensureInstalled(remotePatch, store: store)
                statusText = "APPLYING…"
                try await Task.detached(priority: .userInitiated) {
                    try RemotePatchService.apply(item: item)
                }.value
                isWorking = false
                statusText = nil
                refreshState()
                store.reload()
                NotificationCenter.default.post(name: .patchActivationDidChange, object: nil)
            } catch let error as PatchPackageError {
                finishFailure(errorKey(for: error), errorArgument(for: error))
            } catch {
                finishFailure("patch.error.apply", nil, detail: (error as NSError).localizedDescription)
            }
        }
    }

    private func restorePatch(allowChangedTargets: Bool = false) {
        onSuccess()
        guard let projectID = currentProjectID else {
            isOn = false
            return
        }
        guard let activeReceipt = DevicePatchService.latestReceipt(projectID: projectID) else {
            isOn = false
            return
        }
        isOn = false
        isWorking = true
        statusText = "RESTORING…"
        Task { @MainActor in
            do {
                let inspection = try await Task.detached(priority: .userInitiated) {
                    try DevicePatchService.inspectRestore(receipt: activeReceipt)
                }.value
                if !allowChangedTargets && !inspection.changedTargets.isEmpty {
                    isWorking = false
                    statusText = nil
                    refreshState()
                    restoreChangedPaths = inspection.changedTargets.map(\.displayPath)
                    showChangedRestoreConfirmation = true
                    return
                }
                try await Task.detached(priority: .userInitiated) {
                    try DevicePatchService.restore(
                        receipt: activeReceipt,
                        allowChangedTargets: allowChangedTargets
                    )
                }.value
                isWorking = false
                statusText = nil
                refreshState()
                store.reload()
                NotificationCenter.default.post(name: .patchActivationDidChange, object: nil)
            } catch let error as PatchPackageError {
                isWorking = false
                statusText = nil
                refreshState()
                reportError(errorKey(for: error), errorArgument(for: error))
            } catch {
                isWorking = false
                statusText = nil
                refreshState()
                reportError("patch.error.restore", nil, detail: (error as NSError).localizedDescription)
            }
        }
    }

    private func finishFailure(_ messageKey: String, _ argument: String?, detail: String? = nil) {
        isWorking = false
        statusText = nil
        refreshState()
        reportError(messageKey, argument, detail: detail)
    }

    private func reportError(_ messageKey: String, _ argument: String?, detail: String? = nil) {
        var message: String
        if let argument, !argument.isEmpty {
            message = language.text(messageKey, argument)
        } else {
            message = language.text(messageKey)
        }
        if messageKey == "patch.error.apply" || messageKey == "patch.error.restore" {
            let extra = (detail ?? PatchTransactionDiagnostics.lastDetail)
                .trimmingCharacters(in: .whitespacesAndNewlines)
            if !extra.isEmpty {
                message += "\n(" + extra.prefix(220) + ")"
            }
        }
        onError(message)
    }

    private var changedRestoreMessage: String {
        var visiblePaths = restoreChangedPaths.prefix(5).joined(separator: "\n")
        if restoreChangedPaths.count > 5 {
            visiblePaths += "\n…"
        }
        return language.text(
            "patch.restore_changed_message",
            Int64(restoreChangedPaths.count),
            visiblePaths
        )
    }

    private func errorKey(for error: PatchPackageError) -> String {
        guard let item = currentLocalItem,
              item.project?.isPrivate == true,
              !item.isAuthorCopy else {
            return error.localizationKey
        }
        return "patch.error.private_operation"
    }

    private func errorArgument(for error: PatchPackageError) -> String? {
        guard let item = currentLocalItem,
              item.project?.isPrivate == true,
              !item.isAuthorCopy else {
            return error.localizationArgument
        }
        return nil
    }
}

/// Reference-style switch: red pill track when ON, dark track with grey knob when OFF.
struct MercySwitchStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button {
            configuration.isOn.toggle()
        } label: {
            ZStack(alignment: configuration.isOn ? .trailing : .leading) {
                Capsule()
                    .fill(
                        configuration.isOn
                            ? AnyShapeStyle(Color(red: 0.36, green: 0.36, blue: 0.40))
                            : AnyShapeStyle(Color(red: 0.17, green: 0.17, blue: 0.19))
                    )
                    .overlay(
                        Capsule().strokeBorder(
                            configuration.isOn ? Color.white.opacity(0.45) : AppTheme.accent.opacity(0.45),
                            lineWidth: 1.2
                        )
                    )
                    .frame(width: 56, height: 30)
                    .shadow(color: Color.white.opacity(configuration.isOn ? 0.20 : 0.06), radius: 7)

                Circle()
                    .fill(Color.white)
                    .frame(width: 22, height: 22)
                    .padding(.horizontal, 4)
                    .shadow(color: Color.black.opacity(0.35), radius: 2, x: 0, y: 1)
            }
            .animation(.easeInOut(duration: 0.16), value: configuration.isOn)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Unlock

struct PatchUnlockView: View {
    @Environment(\.appLanguage) private var language
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var store: PatchProjectStore
    let request: PatchPasswordRequest
    @State private var password = ""

    var body: some View {
        CompatNavigationStack {
            Form {
                Section {
                    SecureField(language.text("patch.password"), text: $password)
                        .textContentType(.password)
                        .submitLabel(.done)
                        .onSubmit(unlock)
                        .onChange(of: password) { _ in
                            store.clearUnlockError()
                        }
                    if let errorKey = store.unlockErrorKey {
                        Text(language.text(errorKey))
                            .font(.footnote)
                            .foregroundStyle(.red)
                    }
                } footer: {
                    if let origin = request.origin {
                        Text(language.text(
                            "patch.password_repo_contact",
                            origin.repositoryName
                        ))
                    } else {
                        Text(language.text("patch.password_once_message"))
                    }
                }
            }
            .navigationTitle(language.text("patch.unlock"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(language.text("common.cancel")) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(language.text("patch.unlock"), action: unlock)
                        .disabled(password.isEmpty || store.isBusy)
                }
            }
        }
    }

    private func unlock() {
        guard !password.isEmpty else { return }
        store.unlock(password: password)
    }
}

private struct PatchStorePresentationModifier: ViewModifier {
    @Environment(\.appLanguage) private var language
    @ObservedObject var store: PatchProjectStore

    func body(content: Content) -> some View {
        content
            .sheet(item: $store.passwordRequest, onDismiss: store.cancelUnlock) { request in
                PatchUnlockView(store: store, request: request)
            }
            .alert(item: $store.alert) { alert in
                Alert(
                    title: Text(language.text(alert.titleKey)),
                    message: Text(alert.message(language: language)),
                    dismissButton: .default(Text(language.text("common.ok")))
                )
            }
    }
}

extension View {
    func patchStorePresentation(_ store: PatchProjectStore) -> some View {
        modifier(PatchStorePresentationModifier(store: store))
    }
}

// MARK: - Detail

private struct PatchProjectDetailView: View {
    @Environment(\.appLanguage) private var language
    @ObservedObject var store: PatchProjectStore
    let projectID: UUID
    @State private var showEditor = false
    @State private var editingRule: PatchRule?
    @State private var showChangedRestoreConfirmation = false
    @State private var restoreChangedPaths: [String] = []
    @State private var isWorking = false
    @State private var shareRequest: PatchShareRequest?
    @State private var receipt: PatchTransactionReceipt?
    @State private var detailError: String?
    @State private var actionAlert: PatchStoreAlert?

    private var item: PatchLibraryItem? {
        store.items.first(where: { $0.id == projectID })
    }

    private var isApplied: Bool {
        receipt != nil
    }

    private var isWorkspaceProject: Bool {
        (item?.summary.schemaVersion ?? 1) >= 2
    }

    private var toggleBinding: Binding<Bool> {
        Binding(
            get: { isApplied },
            set: { newValue in
                guard !isWorking else { return }
                if newValue {
                    apply()
                } else {
                    prepareRestore()
                }
            }
        )
    }

    var body: some View {
        ZStack {
            AppBackground()

            List {
                if let item, let project = item.project {
                    Section {
                        if let detailError {
                            Text(detailError)
                                .font(.system(size: 12, weight: .semibold, design: .rounded))
                                .foregroundStyle(Color(red: 1.0, green: 0.35, blue: 0.40))
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        HStack(spacing: 14) {
                            ZStack {
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(isApplied
                                        ? AnyShapeStyle(AppTheme.brandGradient)
                                        : AnyShapeStyle(AppTheme.accentSoft))
                                    .frame(width: 44, height: 44)
                                Image(systemName: isApplied ? "checkmark.shield.fill" : "shield")
                                    .font(.system(size: 19, weight: .semibold))
                                    .foregroundStyle(isApplied ? Color.white : AppTheme.accent)
                            }
                            VStack(alignment: .leading, spacing: 3) {
                                Text(language.text(isApplied
                                    ? "patch.toggle.on_title"
                                    : "patch.toggle.off_title"))
                                    .font(.system(.body, design: .rounded).weight(.semibold))
                                Text(language.text(isWorking
                                    ? "patch.toggle.working_detail"
                                    : (isApplied
                                        ? "patch.toggle.on_detail"
                                        : "patch.toggle.off_detail")))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            Spacer(minLength: 8)
                            if isWorking {
                                ProgressView()
                                    .controlSize(.small)
                            }
                            Toggle("", isOn: toggleBinding)
                                .labelsHidden()
                                .toggleStyle(SwitchToggleStyle(tint: AppTheme.accent))
                                .disabled(isWorking)
                                .accessibilityLabel(language.text("patch.toggle.on_title"))
                        }
                        .padding(.vertical, 4)
                    } footer: {
                        Text(language.text("patch.toggle.footer"))
                    }

                    Section(language.text("patch.information")) {
                        if !project.author.isEmpty {
                            patchInfoRow(
                                label: language.text("patch.author"),
                                value: project.author
                            )
                        }
                        patchInfoRow(label: language.text("patch.privacy")) {
                            Label(
                                language.text(project.isPrivate
                                    ? "patch.private"
                                    : "patch.public"),
                                systemImage: project.isPrivate
                                    ? "eye.slash.fill"
                                    : "eye"
                            )
                            .foregroundStyle(project.isPrivate ? AppTheme.accent : Color.secondary)
                        }
                        if let origin = item.origin {
                            patchInfoRow(
                                label: language.text("repository.source"),
                                value: origin.repositoryName
                            )
                        }
                    }

                    if project.isPrivate && !item.canInspectContents {
                        Section {
                            VStack(spacing: 10) {
                                ZStack {
                                    Circle()
                                        .fill(AppTheme.accentSoft)
                                        .frame(width: 72, height: 72)
                                    Image(systemName: "lock.shield.fill")
                                        .font(.system(size: 28, weight: .semibold))
                                        .foregroundStyle(AppTheme.accent)
                                }
                                Text(language.text("patch.private_hidden_title"))
                                    .font(.headline)
                                Text(language.text("patch.private_hidden_message"))
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                                    .multilineTextAlignment(.center)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 16)
                        }
                    } else if isWorkspaceProject {
                        Section {
                            ForEach(project.allBundleIdentifiers, id: \.self) { bundleID in
                                Label {
                                    Text(bundleID)
                                        .font(.subheadline.monospaced())
                                } icon: {
                                    Image(systemName: "app.dashed")
                                        .foregroundStyle(AppTheme.accent)
                                }
                            }
                            CompatLabeledContent(language.text("patch.files")) {
                                Text("\(project.rules.count)")
                            }
                            CompatLabeledContent(language.text("patch.folders")) {
                                Text("\(project.directories.count)")
                            }
                            if let workspaceURL = item.workspaceURL {
                                if #available(iOS 16.0, *) {
                                    NavigationLink {
                                        FileBrowserView(
                                            containerPath: workspaceURL.path,
                                            title: project.name,
                                            bundleID: nil
                                        )
                                    } label: {
                                        Label(
                                            language.text("patch.open_workspace"),
                                            systemImage: "folder"
                                        )
                                    }
                                } else {
                                    Label(
                                        language.text("patch.open_workspace"),
                                        systemImage: "folder"
                                    )
                                    .foregroundStyle(.secondary)
                                }
                            }
                        } header: {
                            Text(language.text("patch.workspace"))
                        } footer: {
                            Text(language.text("patch.workspace_detail_footer"))
                        }
                    } else {
                        Section {
                            ForEach(project.rules) { rule in
                                Button {
                                    editingRule = rule
                                } label: {
                                    HStack(spacing: 10) {
                                        ruleSummary(rule)
                                        Spacer(minLength: 8)
                                        Image(systemName: "chevron.right")
                                            .font(.caption.weight(.semibold))
                                            .foregroundStyle(.tertiary)
                                    }
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .accessibilityHint(language.text("patch.edit_rule_hint"))
                            }
                        } header: {
                            Text(language.text("patch.rules"))
                        } footer: {
                            Text(language.text("patch.legacy_footer"))
                        }
                    }

                    Section(language.text("patch.password")) {
                        HStack(spacing: 12) {
                            Image(systemName: item.summary.isPasswordProtected ? "lock.fill" : "lock.open")
                                .foregroundStyle(AppTheme.accent)
                                .frame(width: 24)
                            Text(language.text(item.summary.isPasswordProtected
                                ? "patch.password_locked"
                                : "patch.no_password"))
                                .font(.subheadline)
                        }
                    }

                }
            }
            .listStyle(.insetGrouped)
            .compatScrollContentBackgroundHidden()
        }
        .navigationTitle(item?.project?.name ?? language.text("patch.title"))
        .navigationBarTitleDisplayMode(.inline)
        .compatToolbarBackgroundHidden()
        .onAppear {
            receipt = DevicePatchService.latestReceipt(projectID: projectID)
        }
        .onReceive(NotificationCenter.default.publisher(for: .patchActivationDidChange)) { _ in
            receipt = DevicePatchService.latestReceipt(projectID: projectID)
        }
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                if isWorking {
                    ProgressView()
                } else {
                    HStack(spacing: 14) {
                        Button(action: prepareExport) {
                            Image(systemName: "square.and.arrow.up")
                        }
                        .disabled(item?.project == nil)
                        .accessibilityLabel(language.text("patch.export"))

                        if !isWorkspaceProject, item?.canInspectContents == true {
                            Button(language.text("patch.edit")) { showEditor = true }
                                .disabled(item?.project == nil)
                        }
                    }
                }
            }
        }
        .sheet(isPresented: $showEditor) {
            if let item, let project = item.project {
                PatchProjectEditorView(
                    existingProject: project,
                    passwordIsProtected: item.summary.isPasswordProtected
                ) { updatedProject, _ in
                    store.update(project: updatedProject)
                }
            }
        }
        .sheet(item: $editingRule) { rule in
            PatchRuleEditorView(rule: rule) { updatedRule in
                updateRule(updatedRule)
            }
        }
        .confirmationDialog(
            language.text("patch.restore_changed_title"),
            isPresented: $showChangedRestoreConfirmation,
            titleVisibility: .visible
        ) {
            Button(language.text("patch.restore_changed_action"), role: .destructive) {
                restore(allowChangedTargets: true)
            }
            Button(language.text("common.cancel"), role: .cancel) {}
        } message: {
            Text(changedRestoreMessage)
        }
        .alert(item: $actionAlert) { alert in
            Alert(
                title: Text(language.text(alert.titleKey)),
                message: Text(alert.message(language: language)),
                dismissButton: .default(Text(language.text("common.ok")))
            )
        }
        .sheet(item: $shareRequest) { request in
            PatchActivityView(items: [request.url])
                .ignoresSafeArea()
        }
    }

    private func patchInfoRow(
        label: String,
        value: String
    ) -> some View {
        patchInfoRow(label: label) {
            Text(value)
                .foregroundStyle(.primary)
        }
    }

    private func patchInfoRow<Content: View>(
        label: String,
        @ViewBuilder value: () -> Content
    ) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(label)
                .foregroundStyle(.secondary)
            Spacer(minLength: 16)
            value()
                .multilineTextAlignment(.trailing)
                .fixedSize(horizontal: false, vertical: true)
        }
        .font(.subheadline)
        .padding(.vertical, 5)
    }

    private func ruleSummary(_ rule: PatchRule) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(rule.bundleID)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.primary)
            Text(rule.relativePath)
                .font(.caption.monospaced())
                .foregroundStyle(.secondary)
                .lineLimit(2)
            Label(rule.replacementFilename, systemImage: "arrow.triangle.2.circlepath")
                .font(.caption)
                .foregroundStyle(AppTheme.accent)
        }
        .padding(.vertical, 3)
    }

    private func updateRule(_ updatedRule: PatchRule) {
        guard var project = item?.project,
              let index = project.rules.firstIndex(where: { $0.id == updatedRule.id }) else {
            return
        }
        detailError = nil
        project.rules[index] = updatedRule
        project.updatedAt = Date()
        do {
            try PatchPackageCodec.validate(project)
            store.update(project: project)
        } catch let error as PatchPackageError {
            setDetailError(error.localizationKey, error.localizationArgument)
        } catch {
            setDetailError("patch.error.invalid_project", nil)
        }
    }

    private func apply() {
        guard let item, let baseProject = item.project else { return }
        isWorking = true
        detailError = nil
        Task.detached(priority: .userInitiated) {
            do {
                let project = item.summary.schemaVersion >= 2 && item.canInspectContents
                    ? try PatchProjectLibrary.synchronizeWorkspace(item: item)
                    : baseProject
                _ = try DevicePatchService.apply(project: project)
                await MainActor.run {
                    store.reload()
                    receipt = DevicePatchService.latestReceipt(projectID: projectID)
                    isWorking = false
                    NotificationCenter.default.post(name: .patchActivationDidChange, object: nil)
                    actionAlert = PatchStoreAlert(titleKey: "common.done", messageKey: "patch.applied_message")
                }
            } catch let error as PatchPackageError {
                await MainActor.run {
                    isWorking = false
                    setDetailError(privateErrorKey(for: error), privateErrorArgument(for: error), detail: (error as NSError).localizedDescription)
                }
            } catch {
                await MainActor.run {
                    isWorking = false
                    setDetailError("patch.error.apply", nil, detail: (error as NSError).localizedDescription)
                }
            }
        }
    }

    private func prepareExport() {
        guard let item else { return }
        isWorking = true
        detailError = nil
        Task.detached(priority: .userInitiated) {
            do {
                if item.summary.schemaVersion >= 2, item.canInspectContents {
                    _ = try PatchProjectLibrary.synchronizeWorkspace(item: item)
                }
                await MainActor.run {
                    store.reload()
                    isWorking = false
                    shareRequest = PatchShareRequest(url: item.packageURL)
                }
            } catch let error as PatchPackageError {
                await MainActor.run {
                    isWorking = false
                    setDetailError(privateErrorKey(for: error), privateErrorArgument(for: error), detail: (error as NSError).localizedDescription)
                }
            } catch {
                await MainActor.run {
                    isWorking = false
                    setDetailError("patch.error.invalid_project", nil)
                }
            }
        }
    }

    private func setDetailError(_ key: String, _ argument: String?, detail: String? = nil) {
        var message: String
        if let argument, !argument.isEmpty {
            message = language.text(key, argument)
        } else {
            message = language.text(key)
        }
        if key == "patch.error.apply" || key == "patch.error.restore" {
            let extra = (detail ?? PatchTransactionDiagnostics.lastDetail)
                .trimmingCharacters(in: .whitespacesAndNewlines)
            if !extra.isEmpty {
                message += "\n(" + extra.prefix(220) + ")"
            }
        }
        detailError = message
    }

    private var changedRestoreMessage: String {
        guard item?.project?.isPrivate != true || item?.isAuthorCopy == true else {
            return language.text(
                "patch.restore_changed_private_message",
                Int64(restoreChangedPaths.count)
            )
        }
        var visiblePaths = restoreChangedPaths.prefix(5).joined(separator: "\n")
        if restoreChangedPaths.count > 5 {
            visiblePaths += "\n…"
        }
        return language.text(
            "patch.restore_changed_message",
            Int64(restoreChangedPaths.count),
            visiblePaths
        )
    }

    private func prepareRestore() {
        guard let activeReceipt = receipt else { return }
        isWorking = true
        detailError = nil
        Task.detached(priority: .userInitiated) {
            do {
                let inspection = try DevicePatchService.inspectRestore(receipt: activeReceipt)
                if inspection.changedTargets.isEmpty {
                    try DevicePatchService.restore(receipt: activeReceipt)
                    await MainActor.run {
                        receipt = DevicePatchService.latestReceipt(projectID: projectID)
                        isWorking = false
                        NotificationCenter.default.post(name: .patchActivationDidChange, object: nil)
                        actionAlert = PatchStoreAlert(
                            titleKey: "common.done",
                            messageKey: "patch.restored_message"
                        )
                    }
                } else {
                    await MainActor.run {
                        isWorking = false
                        restoreChangedPaths = inspection.changedTargets.map(\.displayPath)
                        showChangedRestoreConfirmation = true
                    }
                }
            } catch let error as PatchPackageError {
                await MainActor.run {
                    isWorking = false
                    setDetailError(privateErrorKey(for: error), privateErrorArgument(for: error), detail: (error as NSError).localizedDescription)
                }
            } catch {
                await MainActor.run {
                    isWorking = false
                    setDetailError("patch.error.restore", nil, detail: (error as NSError).localizedDescription)
                }
            }
        }
    }

    private func restore(allowChangedTargets: Bool) {
        guard let activeReceipt = receipt else { return }
        isWorking = true
        detailError = nil
        Task.detached(priority: .userInitiated) {
            do {
                try DevicePatchService.restore(
                    receipt: activeReceipt,
                    allowChangedTargets: allowChangedTargets
                )
                await MainActor.run {
                    receipt = DevicePatchService.latestReceipt(projectID: projectID)
                    isWorking = false
                    NotificationCenter.default.post(name: .patchActivationDidChange, object: nil)
                    actionAlert = PatchStoreAlert(titleKey: "common.done", messageKey: "patch.restored_message")
                }
            } catch let error as PatchPackageError {
                await MainActor.run {
                    isWorking = false
                    setDetailError(privateErrorKey(for: error), privateErrorArgument(for: error), detail: (error as NSError).localizedDescription)
                }
            } catch {
                await MainActor.run {
                    isWorking = false
                    setDetailError("patch.error.restore", nil, detail: (error as NSError).localizedDescription)
                }
            }
        }
    }

    private func privateErrorKey(for error: PatchPackageError) -> String {
        guard item?.project?.isPrivate == true,
              item?.isAuthorCopy == false else {
            return error.localizationKey
        }
        return "patch.error.private_operation"
    }

    private func privateErrorArgument(for error: PatchPackageError) -> String? {
        guard item?.project?.isPrivate == true,
              item?.isAuthorCopy == false else {
            return error.localizationArgument
        }
        return nil
    }
}

private struct PatchShareRequest: Identifiable {
    let id = UUID()
    let url: URL
}

private struct PatchActivityView: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(
        _ uiViewController: UIActivityViewController,
        context: Context
    ) {}
}
