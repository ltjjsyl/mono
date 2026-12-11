import SwiftUI

/// Adaptive full-screen backdrop for A / B / C themes (and forced dim mode for Bedtime Space).
struct MomoThemeBackground: View {
    let theme: MomoVisualTheme
    var forceBedtimeDim: Bool = false

    var body: some View {
        let tokens = theme.tokens
        ZStack {
            if forceBedtimeDim {
                LinearGradient(
                    colors: [Color(hex: "0F1233"), Color(hex: "1B1E4B"), Color(hex: "252459")],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            } else {
                LinearGradient(
                    colors: [tokens.backgroundTop, tokens.backgroundMiddle, tokens.backgroundBottom],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            }

            if forceBedtimeDim || theme == .starryNight {
                StarfieldDecoration(dimmed: forceBedtimeDim)
            } else if theme == .warmStorybook {
                StorybookPaperDecoration()
            } else {
                Cute3DCloudDecoration()
            }
        }
        .ignoresSafeArea()
    }
}

private struct StarfieldDecoration: View {
    let dimmed: Bool
    private let stars: [(x: CGFloat, y: CGFloat, size: CGFloat, opacity: Double)] = [
        (0.12, 0.08, 4, 0.7), (0.85, 0.11, 5, 0.8), (0.28, 0.18, 3, 0.5),
        (0.72, 0.22, 3.5, 0.6), (0.92, 0.28, 4, 0.55), (0.08, 0.34, 3, 0.45),
        (0.55, 0.12, 2.5, 0.5), (0.42, 0.26, 3, 0.4), (0.18, 0.52, 2.5, 0.35),
        (0.82, 0.48, 3, 0.4)
    ]

    var body: some View {
        GeometryReader { geo in
            ZStack {
                Circle()
                    .fill(Color(hex: "9D8DF1").opacity(dimmed ? 0.10 : 0.22))
                    .frame(width: 260, height: 260)
                    .blur(radius: 55)
                    .position(x: geo.size.width * 0.82, y: geo.size.height * 0.14)

                Circle()
                    .fill(Color(hex: "F9C74F").opacity(dimmed ? 0.07 : 0.16))
                    .frame(width: 200, height: 200)
                    .blur(radius: 50)
                    .position(x: geo.size.width * 0.18, y: geo.size.height * 0.20)

                ForEach(Array(stars.enumerated()), id: \.offset) { _, star in
                    Circle()
                        .fill(Color(hex: "FFF4CC").opacity(dimmed ? star.opacity * 0.55 : star.opacity))
                        .frame(width: star.size, height: star.size)
                        .position(x: geo.size.width * star.x, y: geo.size.height * star.y)
                }
            }
        }
        .allowsHitTesting(false)
    }
}

private struct StorybookPaperDecoration: View {
    var body: some View {
        GeometryReader { geo in
            ZStack {
                Circle()
                    .fill(Color(hex: "DDE8D5").opacity(0.55))
                    .frame(width: 260, height: 260)
                    .blur(radius: 45)
                    .position(x: geo.size.width * 0.88, y: geo.size.height * 0.12)

                Circle()
                    .fill(Color(hex: "F8DEC5").opacity(0.60))
                    .frame(width: 240, height: 240)
                    .blur(radius: 45)
                    .position(x: geo.size.width * 0.12, y: geo.size.height * 0.85)
            }
        }
        .allowsHitTesting(false)
    }
}

private struct Cute3DCloudDecoration: View {
    var body: some View {
        GeometryReader { geo in
            ZStack {
                Circle()
                    .fill(Color(hex: "C9C4FF").opacity(0.45))
                    .frame(width: 260, height: 260)
                    .blur(radius: 45)
                    .position(x: geo.size.width * 0.15, y: geo.size.height * 0.12)

                Circle()
                    .fill(Color(hex: "FFC6D9").opacity(0.45))
                    .frame(width: 260, height: 260)
                    .blur(radius: 48)
                    .position(x: geo.size.width * 0.85, y: geo.size.height * 0.25)
            }
        }
        .allowsHitTesting(false)
    }
}

/// Custom low-stimulation hero mascot illustration matching each of the 3 visual themes.
struct MomoMascotHero: View {
    let theme: MomoVisualTheme
    var size: CGFloat = 112

    var body: some View {
        ZStack {
            // Soft cloud base
            Capsule()
                .fill(
                    theme == .starryNight
                    ? Color.white.opacity(0.22)
                    : Color.white.opacity(0.82)
                )
                .frame(width: size * 1.45, height: size * 0.42)
                .offset(y: size * 0.36)
                .blur(radius: theme == .cute3DPet ? 1 : 3)

            // Outer warm halo
            Circle()
                .fill(
                    RadialGradient(
                        colors: haloColors,
                        center: .center,
                        startRadius: size * 0.1,
                        endRadius: size * 0.65
                    )
                )
                .frame(width: size * 1.18, height: size * 1.18)

            // Mascot body
            ZStack {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: mascotBodyColors,
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: size * 0.78, height: size * 0.78)
                    .shadow(color: theme.tokens.shadowColor, radius: 12, y: 6)

                Image(systemName: heroSymbol)
                    .font(.system(size: size * 0.36, weight: .semibold))
                    .foregroundStyle(heroIconColor)
            }
        }
        .frame(width: size * 1.5, height: size * 1.2)
    }

    private var haloColors: [Color] {
        switch theme {
        case .starryNight:
            return [Color(hex: "FFE082").opacity(0.42), Color.clear]
        case .warmStorybook:
            return [Color(hex: "F3C892").opacity(0.45), Color.clear]
        case .cute3DPet:
            return [Color(hex: "B9B2FF").opacity(0.45), Color.clear]
        }
    }

    private var mascotBodyColors: [Color] {
        switch theme {
        case .starryNight:
            return [Color(hex: "FFE694"), Color(hex: "F9B24E")]
        case .warmStorybook:
            return [Color(hex: "F2B880"), Color(hex: "DC8854")]
        case .cute3DPet:
            return [Color(hex: "FFFFFF"), Color(hex: "EAE6FF")]
        }
    }

    private var heroSymbol: String {
        switch theme {
        case .starryNight: return "star.fill"
        case .warmStorybook: return "book.closed.fill"
        case .cute3DPet: return "hare.fill"
        }
    }

    private var heroIconColor: Color {
        switch theme {
        case .starryNight: return Color(hex: "6B3E00")
        case .warmStorybook: return Color.white
        case .cute3DPet: return Color(hex: "7C72F2")
        }
    }
}

/// Child-friendly primary CTA button (minimum height 58pt >= 44pt usability rule).
struct MomoPrimaryButton: View {
    let title: String
    let icon: String
    let theme: MomoVisualTheme
    var isDisabled: Bool = false
    let action: () -> Void

    var body: some View {
        let tokens = theme.tokens
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: icon)
                    .font(.system(size: 20, weight: .bold))
                Text(title)
                    .font(.system(size: 18, weight: .bold, design: .rounded))
            }
            .foregroundStyle(tokens.ctaText)
            .frame(maxWidth: .infinity, minHeight: 58)
            .padding(.horizontal, 18)
            .background(
                LinearGradient(
                    colors: isDisabled
                    ? [Color.gray.opacity(0.4), Color.gray.opacity(0.35)]
                    : [tokens.ctaGradientStart, tokens.ctaGradientEnd],
                    startPoint: .leading,
                    endPoint: .trailing
                )
            )
            .clipShape(RoundedRectangle(cornerRadius: tokens.buttonCornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: tokens.buttonCornerRadius, style: .continuous)
                    .stroke(Color.white.opacity(theme == .cute3DPet ? 0.65 : 0.30), lineWidth: 1.5)
            )
            .shadow(color: tokens.shadowColor, radius: tokens.shadowRadius, y: 8)
        }
        .disabled(isDisabled)
        .buttonStyle(.plain)
    }
}

/// Adaptive themed card container.
struct MomoCard<Content: View>: View {
    let theme: MomoVisualTheme
    var padding: CGFloat = 16
    var forceDarkSurface: Bool = false
    @ViewBuilder let content: () -> Content

    var body: some View {
        let tokens = theme.tokens
        content()
            .padding(padding)
            .background(
                forceDarkSurface
                ? Color.white.opacity(0.11)
                : tokens.surface
            )
            .clipShape(RoundedRectangle(cornerRadius: tokens.cardCornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: tokens.cardCornerRadius, style: .continuous)
                    .stroke(
                        forceDarkSurface ? Color.white.opacity(0.18) : tokens.surfaceBorder,
                        lineWidth: theme == .cute3DPet ? 2 : 1
                    )
            )
            .shadow(
                color: forceDarkSurface ? Color.black.opacity(0.25) : tokens.shadowColor,
                radius: theme == .warmStorybook ? 6 : 12,
                y: theme == .cute3DPet ? 8 : 4
            )
    }
}

/// Illustrated story cover placeholder matching story coverKey (dino, space, forest, ocean, bedtime, growth).
struct StoryCoverArt: View {
    let coverKey: String
    var cornerRadius: CGFloat = 18

    var body: some View {
        ZStack {
            LinearGradient(colors: palette, startPoint: .topLeading, endPoint: .bottomTrailing)

            // Soft decorative moon/hill circles
            Circle()
                .fill(Color.white.opacity(0.16))
                .frame(width: 90, height: 90)
                .offset(x: 34, y: -26)

            Circle()
                .fill(Color.white.opacity(0.12))
                .frame(width: 120, height: 120)
                .offset(x: -36, y: 42)

            VStack(spacing: 6) {
                Image(systemName: symbol)
                    .font(.system(size: 36, weight: .semibold))
                    .foregroundStyle(.white)
                    .shadow(color: .black.opacity(0.2), radius: 4, y: 2)
                Text(badgeText)
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.92))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 2)
                    .background(Color.black.opacity(0.18))
                    .clipShape(Capsule())
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
    }

    private var palette: [Color] {
        switch coverKey {
        case "dino_adventure": return [Color(hex: "3B8D6E"), Color(hex: "21576F")]
        case "space_journey": return [Color(hex: "313B8C"), Color(hex: "6C5CE7")]
        case "forest_friends": return [Color(hex: "5E8B63"), Color(hex: "A3B18A")]
        case "ocean_whale": return [Color(hex: "2B7A9B"), Color(hex: "1B4965")]
        case "growing_sprout": return [Color(hex: "E09F5A"), Color(hex: "C97B63")]
        case "discovery_garden": return [Color(hex: "8A6FD1"), Color(hex: "E08DAC")]
        default: return [Color(hex: "2E357A"), Color(hex: "6758A8")]
        }
    }

    private var symbol: String {
        switch coverKey {
        case "dino_adventure": return "lizard.fill"
        case "space_journey": return "sparkles"
        case "forest_friends": return "tree.fill"
        case "ocean_whale": return "water.waves"
        case "growing_sprout": return "sun.max.fill"
        case "discovery_garden": return "rainbow"
        default: return "moon.stars.fill"
        }
    }

    private var badgeText: String {
        switch coverKey {
        case "dino_adventure": return "恐龙山谷"
        case "space_journey": return "星际漫游"
        case "forest_friends": return "森林绘本"
        case "ocean_whale": return "温柔海洋"
        case "growing_sprout": return "成长习惯"
        case "discovery_garden": return "色彩认知"
        default: return "晚安星空"
        }
    }
}
