import SwiftUI

/// Three visual exploration directions specified in Momo_需求方案.docx & mono-demo.png:
/// - Direction A: 梦幻星空 (Starry Night) — Primary recommended baseline
/// - Direction B: 温暖绘本 (Warm Storybook) — Natural healing cream/sage aesthetic
/// - Direction C: 3D 萌宠 (Cute 3D Pet) — Soft pastel 3D clay-card companion style
enum MomoVisualTheme: String, CaseIterable, Identifiable, Codable {
    case starryNight = "starry_night"
    case warmStorybook = "warm_storybook"
    case cute3DPet = "cute_3d_pet"

    var id: String { rawValue }

    var badge: String {
        switch self {
        case .starryNight: return "A · 推荐"
        case .warmStorybook: return "B · 绘本"
        case .cute3DPet: return "C · 萌宠"
        }
    }

    var title: String {
        switch self {
        case .starryNight: return "梦幻星空"
        case .warmStorybook: return "温暖绘本"
        case .cute3DPet: return "3D 萌宠"
        }
    }

    var subtitle: String {
        switch self {
        case .starryNight: return "深蓝薰衣草夜空 · 温柔发光 · 睡前情绪识别"
        case .warmStorybook: return "奶油白与鼠尾草绿 · 自然治愈 · 阅读陪伴感"
        case .cute3DPet: return "柔和 3D 立体卡片 · 萌宠亲和 · 低刺激圆润交互"
        }
    }

    var mascotSymbol: String {
        switch self {
        case .starryNight: return "sparkles"
        case .warmStorybook: return "leaf.fill"
        case .cute3DPet: return "pawprint.fill"
        }
    }

    var mascotName: String {
        switch self {
        case .starryNight: return "小星星 Momo"
        case .warmStorybook: return "森林小狐狸"
        case .cute3DPet: return "云朵小兔"
        }
    }

    var isDarkCanvas: Bool {
        switch self {
        case .starryNight: return true
        case .warmStorybook, .cute3DPet: return false
        }
    }

    var tokens: ThemeTokens {
        switch self {
        case .starryNight:
            return ThemeTokens(
                backgroundTop: Color(hex: "1B2057"),
                backgroundMiddle: Color(hex: "2B2B6F"),
                backgroundBottom: Color(hex: "463F88"),
                surface: Color.white.opacity(0.14),
                surfaceElevated: Color(hex: "2A2F6E").opacity(0.88),
                surfaceBorder: Color.white.opacity(0.22),
                primaryText: Color(hex: "FAF8FF"),
                secondaryText: Color(hex: "D3CEEE"),
                accentPrimary: Color(hex: "F9C74F"),
                accentSecondary: Color(hex: "9D8DF1"),
                ctaGradientStart: Color(hex: "FFD166"),
                ctaGradientEnd: Color(hex: "F4A261"),
                ctaText: Color(hex: "2E1D07"),
                cardCornerRadius: 24,
                buttonCornerRadius: 28,
                shadowColor: Color(hex: "0D1036").opacity(0.45),
                shadowRadius: 16
            )
        case .warmStorybook:
            return ThemeTokens(
                backgroundTop: Color(hex: "FDF6EC"),
                backgroundMiddle: Color(hex: "F8EDDC"),
                backgroundBottom: Color(hex: "EEF2E6"),
                surface: Color(hex: "FFFFFF").opacity(0.92),
                surfaceElevated: Color(hex: "FFFBF4"),
                surfaceBorder: Color(hex: "E6D8C3"),
                primaryText: Color(hex: "3D312A"),
                secondaryText: Color(hex: "7B6B5D"),
                accentPrimary: Color(hex: "7A9D7E"),
                accentSecondary: Color(hex: "E3976B"),
                ctaGradientStart: Color(hex: "E8A87C"),
                ctaGradientEnd: Color(hex: "D98A5C"),
                ctaText: Color.white,
                cardCornerRadius: 22,
                buttonCornerRadius: 24,
                shadowColor: Color(hex: "B8A28B").opacity(0.22),
                shadowRadius: 10
            )
        case .cute3DPet:
            return ThemeTokens(
                backgroundTop: Color(hex: "EEF2FF"),
                backgroundMiddle: Color(hex: "F6EDFF"),
                backgroundBottom: Color(hex: "FFF1F5"),
                surface: Color.white.opacity(0.95),
                surfaceElevated: Color.white,
                surfaceBorder: Color(hex: "DCD6FA"),
                primaryText: Color(hex: "2F2952"),
                secondaryText: Color(hex: "6E6893"),
                accentPrimary: Color(hex: "7C72F2"),
                accentSecondary: Color(hex: "FF8FB1"),
                ctaGradientStart: Color(hex: "8A7FF6"),
                ctaGradientEnd: Color(hex: "F78CA2"),
                ctaText: Color.white,
                cardCornerRadius: 28,
                buttonCornerRadius: 30,
                shadowColor: Color(hex: "7C72F2").opacity(0.24),
                shadowRadius: 18
            )
        }
    }
}

struct ThemeTokens {
    let backgroundTop: Color
    let backgroundMiddle: Color
    let backgroundBottom: Color
    let surface: Color
    let surfaceElevated: Color
    let surfaceBorder: Color
    let primaryText: Color
    let secondaryText: Color
    let accentPrimary: Color
    let accentSecondary: Color
    let ctaGradientStart: Color
    let ctaGradientEnd: Color
    let ctaText: Color
    let cardCornerRadius: CGFloat
    let buttonCornerRadius: CGFloat
    let shadowColor: Color
    let shadowRadius: CGFloat
}

extension Color {
    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&int)
        let r, g, b: UInt64
        switch cleaned.count {
        case 6:
            (r, g, b) = ((int >> 16) & 0xFF, (int >> 8) & 0xFF, int & 0xFF)
        default:
            (r, g, b) = (128, 128, 128)
        }
        self.init(
            .sRGB,
            red: Double(r) / 255.0,
            green: Double(g) / 255.0,
            blue: Double(b) / 255.0,
            opacity: 1.0
        )
    }
}
