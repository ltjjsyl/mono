import SwiftUI

/// Side-by-side interactive showcase comparing the 3 visual exploration directions
/// specified in Momo_需求方案.docx (Section 05):
/// A. 梦幻星空 (推荐) | B. 温暖绘本 | C. 3D 萌宠
struct ThemeShowcaseView: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ZStack {
                MomoThemeBackground(theme: appState.visualTheme)

                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 18) {
                        Text("点击任一方案即可实时切换全 App 视觉皮肤，便于产品与设计对比评估。")
                            .font(.system(size: 13, design: .rounded))
                            .foregroundStyle(appState.visualTheme.tokens.secondaryText)

                        ForEach(MomoVisualTheme.allCases) { candidate in
                            themePreviewCard(candidate)
                        }
                    }
                    .padding(20)
                }
            }
            .navigationTitle("三种视觉方案对比")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                }
            }
        }
    }

    private func themePreviewCard(_ candidate: MomoVisualTheme) -> some View {
        let isSelected = appState.visualTheme == candidate
        let tokens = candidate.tokens

        return Button {
            withAnimation(.easeInOut(duration: 0.25)) {
                appState.selectVisualTheme(candidate)
            }
        } label: {
            VStack(spacing: 14) {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 6) {
                            Text(candidate.badge)
                                .font(.system(size: 11, weight: .bold, design: .rounded))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(tokens.accentPrimary)
                                .foregroundStyle(tokens.ctaText)
                                .clipShape(Capsule())
                            Text(candidate.title)
                                .font(.system(size: 19, weight: .bold, design: .rounded))
                                .foregroundStyle(tokens.primaryText)
                        }
                        Text(candidate.subtitle)
                            .font(.system(size: 12))
                            .foregroundStyle(tokens.secondaryText)
                    }
                    Spacer()
                    Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 24))
                        .foregroundStyle(isSelected ? tokens.accentPrimary : tokens.secondaryText)
                }

                // Mini live home preview strip rendered with this candidate's exact tokens
                HStack(spacing: 14) {
                    MomoMascotHero(theme: candidate, size: 64)

                    VStack(alignment: .leading, spacing: 8) {
                        Text("你好呀，宝贝！今天想听什么？")
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                            .foregroundStyle(tokens.primaryText)

                        HStack(spacing: 6) {
                            Image(systemName: "waveform.circle.fill")
                            Text("听爸爸妈妈讲故事")
                                .font(.system(size: 12, weight: .bold, design: .rounded))
                        }
                        .foregroundStyle(tokens.ctaText)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(
                            LinearGradient(
                                colors: [tokens.ctaGradientStart, tokens.ctaGradientEnd],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .clipShape(Capsule())
                    }
                    Spacer(minLength: 0)
                }
                .padding(12)
                .background(tokens.surface)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            }
            .padding(18)
            .background(
                LinearGradient(
                    colors: [tokens.backgroundTop, tokens.backgroundMiddle, tokens.backgroundBottom],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .stroke(isSelected ? tokens.accentPrimary : tokens.surfaceBorder, lineWidth: isSelected ? 3 : 1)
            )
            .shadow(color: tokens.shadowColor, radius: 12, y: 6)
        }
        .buttonStyle(.plain)
    }
}
