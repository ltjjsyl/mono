import SwiftUI

struct HomeView: View {
    @EnvironmentObject var appState: AppState

    let onOpenStories: () -> Void
    let onOpenSleep: () -> Void
    let onPlayStory: (Story) -> Void

    @State private var showThemeShowcase: Bool = false

    var body: some View {
        let theme = appState.visualTheme
        let tokens = theme.tokens
        let childName = appState.activeChild?.nickname ?? "宝贝"

        ZStack {
            MomoThemeBackground(theme: theme)

            ScrollView(showsIndicators: false) {
                VStack(spacing: 22) {
                    // Top Bar: Child Avatar + Theme Switcher Pill
                    HStack {
                        HStack(spacing: 10) {
                            ZStack {
                                Circle()
                                    .fill(tokens.accentPrimary.opacity(0.28))
                                    .frame(width: 44, height: 44)
                                Image(systemName: "face.smiling.inverse")
                                    .font(.system(size: 22))
                                    .foregroundStyle(tokens.accentPrimary)
                            }
                            VStack(alignment: .leading, spacing: 2) {
                                Text(childName)
                                    .font(.system(size: 17, weight: .bold, design: .rounded))
                                    .foregroundStyle(tokens.primaryText)
                                Text("\(appState.activeChild?.ageGroup ?? "3-4") 岁 · \(appState.isDemoMode ? "离线演示" : "家庭守护中")")
                                    .font(.system(size: 11, weight: .medium, design: .rounded))
                                    .foregroundStyle(tokens.secondaryText)
                            }
                        }

                        Spacer()

                        // Quick visual direction comparison button (A / B / C)
                        Button {
                            showThemeShowcase = true
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "paintbrush.fill")
                                    .font(.system(size: 13))
                                Text(theme.title)
                                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                            }
                            .foregroundStyle(tokens.primaryText)
                            .padding(.horizontal, 12)
                            .frame(minHeight: 40)
                            .background(tokens.surface)
                            .clipShape(Capsule())
                            .overlay(Capsule().stroke(tokens.surfaceBorder, lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.top, 8)

                    // Hero Mascot & Warm Greeting (matches mono-demo.png Screen 1)
                    VStack(spacing: 10) {
                        MomoMascotHero(theme: theme, size: 118)

                        Text("你好呀，\(childName)！")
                            .font(.system(size: 24, weight: .bold, design: .rounded))
                            .foregroundStyle(tokens.primaryText)

                        Text("今天想听什么温暖的故事呢？")
                            .font(.system(size: 15, weight: .medium, design: .rounded))
                            .foregroundStyle(tokens.secondaryText)
                    }
                    .padding(.vertical, 4)

                    // Primary CTA: "听爸爸妈妈讲故事"
                    MomoPrimaryButton(
                        title: "听爸爸妈妈讲故事",
                        icon: "waveform.circle.fill",
                        theme: theme
                    ) {
                        if let parentStory = appState.stories.first(where: { $0.isParentVoiceSynthesized }) ?? appState.stories.first {
                            onPlayStory(parentStory)
                        } else {
                            onOpenStories()
                        }
                    }

                    // Large Icon Entry Cards (Strict P0: Story Library, Parent Voices, Bedtime Space)
                    HStack(spacing: 12) {
                        quickEntryTile(
                            title: "故事馆",
                            subtitle: "专属主题",
                            icon: "book.fill",
                            tint: Color(hex: "6495ED"),
                            action: onOpenStories
                        )
                        quickEntryTile(
                            title: "去睡觉",
                            subtitle: "哄睡仪式",
                            icon: "moon.stars.fill",
                            tint: Color(hex: "F9C74F"),
                            action: onOpenSleep
                        )
                        quickEntryTile(
                            title: "换风格",
                            subtitle: "A/B/C对比",
                            icon: "sparkles",
                            tint: Color(hex: "9D8DF1"),
                            action: { showThemeShowcase = true }
                        )
                    }

                    // Authorized Parent Voices Status Strip
                    if !appState.readyParentVoices.isEmpty {
                        MomoCard(theme: theme, padding: 14) {
                            HStack(spacing: 12) {
                                Image(systemName: "checkmark.seal.fill")
                                    .font(.system(size: 22))
                                    .foregroundStyle(Color(hex: "6EE7B7"))
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("已授权声音陪伴中")
                                        .font(.system(size: 14, weight: .bold, design: .rounded))
                                        .foregroundStyle(tokens.primaryText)
                                    Text(appState.readyParentVoices.map(\.displayName).joined(separator: " · ") + "（AI 合成标注）")
                                        .font(.system(size: 12))
                                        .foregroundStyle(tokens.secondaryText)
                                }
                                Spacer()
                            }
                        }
                    }

                    // Continue Listening / Recent Playback (matches mono-demo.png Screen 1 bottom)
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text("最近播放")
                                .font(.system(size: 18, weight: .bold, design: .rounded))
                                .foregroundStyle(tokens.primaryText)
                            Spacer()
                            Button("更多 ›", action: onOpenStories)
                                .font(.system(size: 14, weight: .semibold, design: .rounded))
                                .foregroundStyle(tokens.secondaryText)
                        }

                        ForEach(appState.recentStories.prefix(3)) { story in
                            Button {
                                onPlayStory(story)
                            } label: {
                                MomoCard(theme: theme, padding: 12) {
                                    HStack(spacing: 14) {
                                        StoryCoverArt(coverKey: story.coverKey, cornerRadius: 14)
                                            .frame(width: 64, height: 64)

                                        VStack(alignment: .leading, spacing: 5) {
                                            Text(story.title)
                                                .font(.system(size: 16, weight: .bold, design: .rounded))
                                                .foregroundStyle(tokens.primaryText)
                                                .lineLimit(1)

                                            Text(story.narratorLabel)
                                                .font(.system(size: 12, weight: .medium, design: .rounded))
                                                .foregroundStyle(tokens.accentPrimary)
                                                .lineLimit(1)

                                            Text("\(max(1, story.durationSec / 60)) 分钟 · \(story.category)")
                                                .font(.system(size: 12))
                                                .foregroundStyle(tokens.secondaryText)
                                        }

                                        Spacer()

                                        ZStack {
                                            Circle()
                                                .fill(tokens.accentPrimary.opacity(0.22))
                                                .frame(width: 44, height: 44)
                                            Image(systemName: "play.fill")
                                                .font(.system(size: 16))
                                                .foregroundStyle(tokens.accentPrimary)
                                        }
                                    }
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.bottom, 24)
                }
                .padding(.horizontal, 20)
            }
        }
        .sheet(isPresented: $showThemeShowcase) {
            ThemeShowcaseView()
                .environmentObject(appState)
        }
    }

    private func quickEntryTile(
        title: String,
        subtitle: String,
        icon: String,
        tint: Color,
        action: @escaping () -> Void
    ) -> some View {
        let theme = appState.visualTheme
        let tokens = theme.tokens
        return Button(action: action) {
            MomoCard(theme: theme, padding: 12) {
                VStack(spacing: 8) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(tint.opacity(0.22))
                            .frame(width: 48, height: 48)
                        Image(systemName: icon)
                            .font(.system(size: 22, weight: .semibold))
                            .foregroundStyle(tint)
                    }
                    Text(title)
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .foregroundStyle(tokens.primaryText)
                    Text(subtitle)
                        .font(.system(size: 11, design: .rounded))
                        .foregroundStyle(tokens.secondaryText)
                }
                .frame(maxWidth: .infinity, minHeight: 96)
            }
        }
        .buttonStyle(.plain)
    }
}
