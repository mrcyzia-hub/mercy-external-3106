import SwiftUI

// MARK: - Demon External theme (platinum + graphite VIP, ember crimson highlights)

enum AppTheme {
    /// Primary brand color — liquid platinum.
    static let accent = Color(
        uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor(red: 0.94, green: 0.95, blue: 0.98, alpha: 1.00)
                : UIColor(red: 0.18, green: 0.19, blue: 0.24, alpha: 1.00)
        }
    )
    /// Secondary brand color — brushed steel.
    static let accentSecondary = Color(
        uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor(red: 0.64, green: 0.67, blue: 0.74, alpha: 1.00)
                : UIColor(red: 0.36, green: 0.38, blue: 0.44, alpha: 1.00)
        }
    )
    /// Hot ember crimson — active states, glows and selected highlights.
    static let accentHot = Color(
        uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor(red: 1.00, green: 0.25, blue: 0.31, alpha: 1.00)
                : UIColor(red: 0.78, green: 0.09, blue: 0.16, alpha: 1.00)
        }
    )
    /// Soft platinum wash for icon wells and badges.
    static let accentSoft = Color(
        uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor(red: 0.94, green: 0.95, blue: 0.98, alpha: 0.10)
                : UIColor(red: 0.18, green: 0.19, blue: 0.24, alpha: 0.08)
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

    /// Deep obsidian graphite gradient with a faint crimson undertone.
    static let backgroundGradient = LinearGradient(
        colors: [
            Color(red: 0.032, green: 0.033, blue: 0.040),
            Color(red: 0.085, green: 0.086, blue: 0.100),
            Color(red: 0.045, green: 0.020, blue: 0.024),
            Color(red: 0.022, green: 0.022, blue: 0.028)
        ],
        startPoint: .top,
        endPoint: .bottom
    )

    /// Dark graphite glass card surface.
    static let cardFill = Color(
        uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor(red: 0.105, green: 0.108, blue: 0.125, alpha: 0.96)
                : UIColor(red: 1.00, green: 1.00, blue: 1.00, alpha: 0.92)
        }
    )

    static let cardStroke = Color(
        uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor(red: 0.92, green: 0.94, blue: 1.00, alpha: 0.16)
                : UIColor(red: 0.30, green: 0.30, blue: 0.34, alpha: 0.22)
        }
    )

    /// Platinum → steel → ember brand gradient (wordmark accent / filled pills).
    static let brandGradient = LinearGradient(
        colors: [
            Color(red: 0.98, green: 0.98, blue: 1.00),
            Color(red: 0.72, green: 0.75, blue: 0.82),
            Color(red: 1.00, green: 0.36, blue: 0.42)
        ],
        startPoint: .leading,
        endPoint: .trailing
    )

    /// Liquid-metal gradient for the DEMON wordmark and emblems.
    static let metalGradient = LinearGradient(
        colors: [
            Color(white: 1.00),
            Color(red: 0.82, green: 0.85, blue: 0.92),
            Color(white: 0.96),
            Color(red: 0.62, green: 0.65, blue: 0.72)
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    /// Platinum gradient for filled pill buttons.
    static let pillGradient = LinearGradient(
        colors: [
            Color(red: 0.99, green: 0.99, blue: 1.00),
            Color(red: 0.80, green: 0.83, blue: 0.90),
            Color(red: 0.56, green: 0.59, blue: 0.68)
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    /// Signature rim gradient — platinum edge with an ember heartbeat.
    static let rimGradient = LinearGradient(
        colors: [
            Color(red: 0.98, green: 0.99, blue: 1.00).opacity(0.85),
            Color(red: 0.66, green: 0.69, blue: 0.78).opacity(0.45),
            Color(red: 1.00, green: 0.30, blue: 0.36).opacity(0.80)
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
}

// MARK: - Background

/// Obsidian backdrop with platinum light sweeps, an ember bloom and a huge
/// rotated sigil diamond — same dark VIP mood as MRCY External, richer depth.
struct AppBackground: View {
    var body: some View {
        ZStack {
            AppTheme.backgroundGradient
            GeometryReader { proxy in
                let w = proxy.size.width
                let h = proxy.size.height

                // Platinum glow (top-left)
                Circle()
                    .fill(Color(red: 0.80, green: 0.84, blue: 0.95).opacity(0.18))
                    .frame(width: w * 0.95)
                    .blur(radius: 100)
                    .offset(x: -w * 0.32, y: -h * 0.34)

                // Ember bloom (bottom-right)
                Circle()
                    .fill(AppTheme.accentHot.opacity(0.24))
                    .frame(width: w * 0.90)
                    .blur(radius: 110)
                    .offset(x: w * 0.38, y: h * 0.36)

                // Faint central halo
                Circle()
                    .fill(Color.white.opacity(0.05))
                    .frame(width: w * 0.55)
                    .blur(radius: 80)
                    .offset(x: w * 0.02, y: h * 0.02)

                // Rotated sigil frames (diamond lattice)
                ZStack {
                    RoundedRectangle(cornerRadius: 40, style: .continuous)
                        .strokeBorder(AppTheme.rimGradient, lineWidth: 1.1)
                        .frame(width: w * 0.92, height: w * 0.92)
                        .opacity(0.22)
                    RoundedRectangle(cornerRadius: 56, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.10), lineWidth: 1)
                        .frame(width: w * 0.68, height: w * 0.68)
                    RoundedRectangle(cornerRadius: 72, style: .continuous)
                        .strokeBorder(AppTheme.accentHot.opacity(0.16), lineWidth: 1)
                        .frame(width: w * 0.44, height: w * 0.44)
                }
                .rotationEffect(.degrees(45))
                .offset(x: w * 0.06, y: -h * 0.04)

                // Platinum streaks
                Group {
                    streak(width: w * 1.25, height: 3, opacity: 0.42)
                        .offset(x: -w * 0.18, y: -h * 0.35)
                    streak(width: w * 0.95, height: 2, opacity: 0.28)
                        .offset(x: w * 0.16, y: -h * 0.30)
                    streak(width: w * 1.15, height: 3, opacity: 0.30)
                        .offset(x: -w * 0.10, y: h * 0.38)
                    streak(width: w * 0.90, height: 2, opacity: 0.22)
                        .offset(x: w * 0.20, y: h * 0.33)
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
                        Color.white.opacity(0),
                        Color.white.opacity(opacity),
                        Color.white.opacity(0)
                    ],
                    startPoint: .leading,
                    endPoint: .trailing
                )
            )
            .frame(width: width, height: height)
            .blur(radius: height * 0.9)
    }
}

extension View {
    /// Puts the Demon External backdrop behind this view.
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
                    Color.white.opacity(0.52),
                    Color.white.opacity(0.10),
                    AppTheme.accentHot.opacity(0.38)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            lineWidth: 1.1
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
                            Color(red: 0.145, green: 0.148, blue: 0.170).opacity(0.97),
                            Color(red: 0.070, green: 0.072, blue: 0.088).opacity(0.98)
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
                            colors: [Color.white.opacity(0.10), Color.clear],
                            startPoint: .top,
                            endPoint: .center
                        )
                    )
                    .allowsHitTesting(false)
            )
            .overlay(AppCardBorder())
            .shadow(color: Color.black.opacity(0.62), radius: 14, x: 0, y: 6)
            .shadow(color: AppTheme.accentHot.opacity(0.12), radius: 10, x: 0, y: 0)
    }
}

extension View {
    /// Wraps the content in a platinum-edged graphite VIP card.
    func appCard(padding: CGFloat = 14) -> some View {
        modifier(AppCardModifier(padding: padding))
    }
}

// MARK: - Icons

/// Diamond emblem badge with platinum rim and ember base glow.
struct AppRowIcon: View {
    let systemName: String
    var tint: Color = AppTheme.accent
    var symbolSize: CGFloat = AppTheme.rowIconSize
    var frameSize: CGFloat = AppTheme.rowIconFrame

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: frameSize * 0.24, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            Color(red: 0.26, green: 0.27, blue: 0.32),
                            Color(red: 0.09, green: 0.09, blue: 0.11),
                            Color(red: 0.16, green: 0.05, blue: 0.07)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: frameSize * 0.76, height: frameSize * 0.76)
                .rotationEffect(.degrees(45))
            RoundedRectangle(cornerRadius: frameSize * 0.24, style: .continuous)
                .strokeBorder(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(0.90),
                            Color(red: 0.70, green: 0.73, blue: 0.82).opacity(0.70),
                            AppTheme.accentHot.opacity(0.85)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: max(1.1, frameSize * 0.034)
                )
                .frame(width: frameSize * 0.76, height: frameSize * 0.76)
                .rotationEffect(.degrees(45))
            Image(systemName: systemName)
                .font(.system(size: symbolSize, weight: .semibold))
                .foregroundStyle(
                    LinearGradient(
                        colors: [Color.white, tint],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
        }
        .frame(width: frameSize, height: frameSize)
        .shadow(color: AppTheme.accentHot.opacity(0.35), radius: 6, x: 0, y: 0)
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

/// Demon External sigil: platinum hexagon frame with a liquid-metal "D"
/// monogram and ember crown. Same metallic VIP family as the MRCY crown mark.
struct MRCYBrandLogo: View {
    var size: CGFloat = 64

    var body: some View {
        ZStack {
            // Outer glow
            Image(systemName: "hexagon.fill")
                .font(.system(size: size * 1.06, weight: .black))
                .foregroundStyle(AppTheme.accentHot.opacity(0.65))
                .blur(radius: size * 0.16)

            // Hexagon frame — brushed platinum
            Image(systemName: "hexagon.fill")
                .font(.system(size: size * 1.04, weight: .black))
                .foregroundStyle(
                    LinearGradient(
                        colors: [
                            Color(red: 1.00, green: 1.00, blue: 1.00),
                            Color(red: 0.72, green: 0.75, blue: 0.84),
                            Color(red: 0.96, green: 0.97, blue: 1.00),
                            Color(red: 0.50, green: 0.53, blue: 0.62)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .shadow(color: Color.white.opacity(0.40), radius: size * 0.12)

            // Inner obsidian core
            Image(systemName: "hexagon.fill")
                .font(.system(size: size * 0.88, weight: .black))
                .foregroundStyle(
                    LinearGradient(
                        colors: [
                            Color(red: 0.16, green: 0.16, blue: 0.19),
                            Color(red: 0.045, green: 0.045, blue: 0.055)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            // Inner hairline
            Image(systemName: "hexagon")
                .font(.system(size: size * 0.74, weight: .semibold))
                .foregroundStyle(
                    LinearGradient(
                        colors: [Color.white.opacity(0.35), AppTheme.accentHot.opacity(0.45)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )

            VStack(spacing: -size * 0.05) {
                Image(systemName: "crown.fill")
                    .font(.system(size: size * 0.22, weight: .black))
                    .foregroundStyle(
                        LinearGradient(
                            colors: [
                                Color(red: 1.00, green: 0.62, blue: 0.64),
                                AppTheme.accentHot
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .shadow(color: AppTheme.accentHot.opacity(0.85), radius: size * 0.07)

                Text("D")
                    .font(.system(size: size * 0.44, weight: .black, design: .rounded))
                    .italic()
                    .foregroundStyle(AppTheme.metalGradient)
                    .shadow(color: Color.white.opacity(0.45), radius: size * 0.06)
                    .shadow(color: AppTheme.accentHot.opacity(0.55), radius: size * 0.08)
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// Compact hexagon emblem with platinum "D".
struct MRCYLogoMark: View {
    var size: CGFloat = 44

    var body: some View {
        ZStack {
            Image(systemName: "hexagon.fill")
                .font(.system(size: size * 1.04, weight: .black))
                .foregroundStyle(
                    LinearGradient(
                        colors: [Color.white, Color(red: 0.70, green: 0.73, blue: 0.82), Color(red: 0.40, green: 0.42, blue: 0.50)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
            Image(systemName: "hexagon.fill")
                .font(.system(size: size * 0.86, weight: .black))
                .foregroundStyle(
                    LinearGradient(
                        colors: [Color(red: 0.15, green: 0.15, blue: 0.18), Color(red: 0.04, green: 0.04, blue: 0.05)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
            Text("D")
                .font(.system(size: size * 0.58, weight: .black, design: .rounded))
                .italic()
                .foregroundStyle(AppTheme.metalGradient)
                .shadow(color: AppTheme.accentHot.opacity(0.65), radius: size * 0.12)
        }
        .frame(width: size, height: size)
        .shadow(color: AppTheme.accentHot.opacity(0.45), radius: size * 0.2)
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
                    Circle().fill(Color(red: 0.07, green: 0.07, blue: 0.09))
                    Image(systemName: "scope")
                        .font(.system(size: size * 0.46, weight: .bold))
                        .foregroundStyle(AppTheme.accent)
                }
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .overlay(
            Circle().strokeBorder(AppTheme.rimGradient, lineWidth: max(1.5, size * 0.045))
        )
        .shadow(color: AppTheme.accentHot.opacity(0.55), radius: 10, x: 0, y: 0)
        .accessibilityHidden(true)
    }
}
