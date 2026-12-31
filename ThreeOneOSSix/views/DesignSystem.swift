import SwiftUI

// MARK: - Dual Purpose theme (black + neon red)

enum AppTheme {
    /// Primary brand color — neon red.
    static let accent = Color(
        uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor(red: 0.92, green: 0.92, blue: 0.95, alpha: 1.00)
                : UIColor(red: 0.30, green: 0.30, blue: 0.34, alpha: 1.00)
        }
    )
    /// Secondary brand color — hot orange-red.
    static let accentSecondary = Color(
        uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor(red: 0.66, green: 0.66, blue: 0.71, alpha: 1.00)
                : UIColor(red: 0.42, green: 0.42, blue: 0.46, alpha: 1.00)
        }
    )
    /// Soft red wash for icon wells and badges.
    static let accentSoft = Color(
        uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor(red: 1.00, green: 1.00, blue: 1.00, alpha: 0.10)
                : UIColor(red: 0.20, green: 0.20, blue: 0.23, alpha: 0.08)
        }
    )
    static let pageBackground = Color(uiColor: .systemBackground)
    static let consoleBackground = Color(uiColor: .secondarySystemBackground)
    static let pageInset: CGFloat = 16
    static let rowIconSize: CGFloat = 17
    static let rowIconFrame: CGFloat = 28
    static let fileRowIconSize: CGFloat = 17
    static let fileRowIconFrame: CGFloat = 30
    static let fileRowHeight: CGFloat = 60
    static let appIconSize: CGFloat = 32
    static let emptyIconSize: CGFloat = 30
    static let selectionIconSize: CGFloat = 18
    static let contentCardCornerRadius: CGFloat = 22
    static let contentCardInset: CGFloat = 16
    static let contentCardPadding: CGFloat = 16

    /// Deep black-to-crimson screen gradient.
    static let backgroundGradient = LinearGradient(
        colors: [
            Color(red: 0.045, green: 0.045, blue: 0.050),
            Color(red: 0.105, green: 0.105, blue: 0.115),
            Color(red: 0.035, green: 0.035, blue: 0.040)
        ],
        startPoint: .top,
        endPoint: .bottom
    )

    /// Dark translucent red-black card surface.
    static let cardFill = Color(
        uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor(red: 0.130, green: 0.130, blue: 0.145, alpha: 0.96)
                : UIColor(red: 1.00, green: 1.00, blue: 1.00, alpha: 0.92)
        }
    )

    static let cardStroke = Color(
        uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor(red: 1.00, green: 1.00, blue: 1.00, alpha: 0.16)
                : UIColor(red: 0.30, green: 0.30, blue: 0.34, alpha: 0.22)
        }
    )

    /// Neon red → hot red brand gradient.
    static let brandGradient = LinearGradient(
        colors: [accent, accentSecondary],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    /// Metallic silver gradient for the MRCY wordmark.
    static let metalGradient = LinearGradient(
        colors: [
            Color(white: 0.98),
            Color(white: 0.72),
            Color(white: 0.95),
            Color(white: 0.60)
        ],
        startPoint: .top,
        endPoint: .bottom
    )

    /// Red gradient for filled pill buttons.
    static let pillGradient = LinearGradient(
        colors: [
            Color(red: 0.72, green: 0.72, blue: 0.76),
            Color(red: 0.42, green: 0.42, blue: 0.46)
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
}

// MARK: - Background

/// Pitch-black backdrop with crimson glows and diagonal streaks.
struct AppBackground: View {
    var body: some View {
        ZStack {
            AppTheme.backgroundGradient
            GeometryReader { proxy in
                let w = proxy.size.width
                let h = proxy.size.height

                Circle()
                    .fill(AppTheme.accent.opacity(0.30))
                    .frame(width: w * 0.95)
                    .blur(radius: 95)
                    .offset(x: -w * 0.28, y: -h * 0.32)

                Circle()
                    .fill(AppTheme.accent.opacity(0.20))
                    .frame(width: w * 0.85)
                    .blur(radius: 105)
                    .offset(x: w * 0.36, y: h * 0.40)

                Group {
                    streak(width: w * 1.25, height: 4, opacity: 0.50)
                        .offset(x: -w * 0.20, y: -h * 0.32)
                    streak(width: w * 0.95, height: 3, opacity: 0.34)
                        .offset(x: w * 0.14, y: -h * 0.27)
                    streak(width: w * 1.1, height: 3, opacity: 0.30)
                        .offset(x: -w * 0.12, y: -h * 0.20)
                    streak(width: w * 1.3, height: 4, opacity: 0.38)
                        .offset(x: w * 0.22, y: h * 0.35)
                    streak(width: w * 1.0, height: 3, opacity: 0.26)
                        .offset(x: w * 0.05, y: h * 0.31)
                }
                .rotationEffect(.degrees(-28))
            }
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }

    private func streak(width: CGFloat, height: CGFloat, opacity: Double) -> some View {
        Capsule()
            .fill(
                LinearGradient(
                    colors: [
                        AppTheme.accent.opacity(0),
                        AppTheme.accent.opacity(opacity),
                        AppTheme.accent.opacity(0)
                    ],
                    startPoint: .leading,
                    endPoint: .trailing
                )
            )
            .frame(width: width, height: height)
            .blur(radius: height * 0.8)
    }
}

extension View {
    /// Puts the Dual Purpose backdrop behind this view.
    func appScreenBackground() -> some View {
        background(AppBackground())
    }
}

// MARK: - Cards

struct AppCardBorder: View {
    var body: some View {
        RoundedRectangle(
            cornerRadius: AppTheme.contentCardCornerRadius,
            style: .continuous
        )
        .strokeBorder(
            LinearGradient(
                colors: [
                    Color.white.opacity(0.38),
                    Color.white.opacity(0.08),
                    Color.white.opacity(0.22)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            lineWidth: 1
        )
        .accessibilityHidden(true)
    }
}

struct AppCardModifier: ViewModifier {
    var padding: CGFloat = 14

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(
                RoundedRectangle(
                    cornerRadius: AppTheme.contentCardCornerRadius,
                    style: .continuous
                )
                .fill(
                    LinearGradient(
                        colors: [
                            Color(red: 0.155, green: 0.155, blue: 0.170).opacity(0.97),
                            Color(red: 0.085, green: 0.085, blue: 0.095).opacity(0.98)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
            )
            .overlay(
                RoundedRectangle(cornerRadius: AppTheme.contentCardCornerRadius, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [Color.white.opacity(0.06), Color.clear],
                            startPoint: .top,
                            endPoint: .center
                        )
                    )
                    .allowsHitTesting(false)
            )
            .overlay(AppCardBorder())
            .shadow(color: Color.black.opacity(0.6), radius: 12, x: 0, y: 5)
            .shadow(color: AppTheme.accent.opacity(0.10), radius: 8, x: 0, y: 0)
    }
}

extension View {
    /// Wraps the content in a neon-edged red-black card.
    func appCard(padding: CGFloat = 14) -> some View {
        modifier(AppCardModifier(padding: padding))
    }
}

// MARK: - Icons

struct AppRowIcon: View {
    let systemName: String
    var tint: Color = AppTheme.accent
    var symbolSize: CGFloat = AppTheme.rowIconSize
    var frameSize: CGFloat = AppTheme.rowIconFrame

    var body: some View {
        ZStack {
            Circle()
                .fill(
                    RadialGradient(
                        colors: [
                            tint.opacity(0.28),
                            Color(red: 0.06, green: 0.02, blue: 0.02)
                        ],
                        center: .center,
                        startRadius: 2,
                        endRadius: frameSize
                    )
                )
            Circle()
                .strokeBorder(tint.opacity(0.85), lineWidth: max(1.2, frameSize * 0.035))
            Image(systemName: systemName)
                .font(.system(size: symbolSize, weight: .semibold))
                .foregroundStyle(tint)
        }
        .frame(width: frameSize, height: frameSize)
        .shadow(color: tint.opacity(0.45), radius: 6, x: 0, y: 0)
        .accessibilityHidden(true)
    }
}

// MARK: - Search field

struct AppSearchField: View {
    @Binding var text: String
    let prompt: String
    let clearLabel: String

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(AppTheme.accent)
                .accessibilityHidden(true)

            TextField(prompt, text: $text)
                .font(.subheadline.weight(.medium))
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.search)

            if !text.isEmpty {
                Button {
                    text = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(.tertiary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(clearLabel)
            }
        }
        .padding(.horizontal, 13)
        .frame(minHeight: 42)
        .background(
            Capsule().fill(AppTheme.cardFill)
        )
        .overlay(
            Capsule().strokeBorder(AppTheme.cardStroke, lineWidth: 1)
        )
        .padding(.horizontal, AppTheme.pageInset)
        .padding(.vertical, 6)
    }
}

// MARK: - Logo

/// Premium MRCY brand logo: glowing red ring, crown, bold metallic "M".
struct MRCYBrandLogo: View {
    var size: CGFloat = 64

    var body: some View {
        ZStack {
            // Outer glow ring
            Circle()
                .fill(
                    AngularGradient(
                        colors: [
                            Color(red: 0.92, green: 0.92, blue: 0.95),
                            Color(red: 0.38, green: 0.38, blue: 0.43),
                            Color(red: 0.80, green: 0.80, blue: 0.85),
                            Color(red: 0.38, green: 0.38, blue: 0.43),
                            Color(red: 0.92, green: 0.92, blue: 0.95)
                        ],
                        center: .center
                    )
                )
                .frame(width: size, height: size)
                .shadow(color: AppTheme.accent.opacity(0.75), radius: size * 0.18)

            // Inner dark disc
            Circle()
                .fill(
                    RadialGradient(
                        colors: [
                            Color(red: 0.16, green: 0.16, blue: 0.18),
                            Color(red: 0.05, green: 0.05, blue: 0.06)
                        ],
                        center: .topLeading,
                        startRadius: 2,
                        endRadius: size * 0.75
                    )
                )
                .frame(width: size * 0.84, height: size * 0.84)

            // Inner thin ring
            Circle()
                .strokeBorder(Color.white.opacity(0.28), lineWidth: max(1, size * 0.018))
                .frame(width: size * 0.74, height: size * 0.74)

            VStack(spacing: -size * 0.04) {
                Image(systemName: "crown.fill")
                    .font(.system(size: size * 0.24, weight: .black))
                    .foregroundStyle(
                        LinearGradient(
                            colors: [
                                Color(red: 0.96, green: 0.96, blue: 0.98),
                                Color(red: 0.62, green: 0.62, blue: 0.67)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .shadow(color: AppTheme.accent.opacity(0.8), radius: size * 0.06)
                Text("M")
                    .font(.system(size: size * 0.42, weight: .black, design: .rounded))
                    .italic()
                    .foregroundStyle(AppTheme.metalGradient)
                    .shadow(color: AppTheme.accent.opacity(0.55), radius: size * 0.06)
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// Round MRCY emblem with a bold metallic "M".
struct MRCYLogoMark: View {
    var size: CGFloat = 44

    var body: some View {
        ZStack {
            Circle()
                .fill(
                    RadialGradient(
                        colors: [
                            Color(red: 0.42, green: 0.06, blue: 0.07),
                            Color(red: 0.09, green: 0.02, blue: 0.02),
                            Color(red: 0.03, green: 0.008, blue: 0.01)
                        ],
                        center: .topLeading,
                        startRadius: 2,
                        endRadius: size * 0.95
                    )
                )
            Circle()
                .strokeBorder(AppTheme.brandGradient, lineWidth: max(1.8, size * 0.06))
            Text("M")
                .font(.system(size: size * 0.6, weight: .black, design: .rounded))
                .foregroundStyle(
                    LinearGradient(
                        colors: [
                            Color.white,
                            Color(white: 0.80),
                            Color(red: 0.82, green: 0.82, blue: 0.86)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .shadow(color: AppTheme.accent.opacity(0.8), radius: size * 0.12)
        }
        .frame(width: size, height: size)
        .shadow(color: AppTheme.accent.opacity(0.6), radius: size * 0.2)
        .accessibilityHidden(true)
    }
}

struct AppLogo: View {
    var size: CGFloat = 44

    var body: some View {
        Group {
            if let icon = UIImage(named: "AppIcon60x60")
                ?? Bundle.main.path(forResource: "AppIcon60x60@2x", ofType: "png").flatMap(UIImage.init(contentsOfFile:))
                ?? UIImage(named: "AppIcon") {
                Image(uiImage: icon)
                    .resizable()
                    .scaledToFill()
            } else {
                ZStack {
                    Circle().fill(Color(red: 0.07, green: 0.02, blue: 0.02))
                    Image(systemName: "scope")
                        .font(.system(size: size * 0.46, weight: .bold))
                        .foregroundStyle(AppTheme.accent)
                }
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .overlay(
            Circle().strokeBorder(AppTheme.accent.opacity(0.9), lineWidth: max(1.5, size * 0.045))
        )
        .shadow(color: AppTheme.accent.opacity(0.65), radius: 10, x: 0, y: 0)
        .accessibilityHidden(true)
    }
}
