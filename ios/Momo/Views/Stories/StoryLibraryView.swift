import SwiftUI

struct StoryLibraryView: View {
    @EnvironmentObject var appState: AppState
    let onPlayStory: (Story) -> Void

    @State private var selectedCategory: String = "推荐"
    @State private var showFavoritesOnly: Bool = false
    @State private var showGenerateSheet: Bool = false

    private let categories = ["推荐", "恐龙", "太空", "森林", "海洋", "睡前", "成长", "认知"]

    private var filteredStories: [Story] {
        appState.stories.filter { story in
            let matchesCategory = (selectedCategory == "推荐") || (story.category == selectedCategory)
            let matchesFav = !showFavoritesOnly || story.isFavorite
            return matchesCategory && matchesFav
        }
    }

    var body: some View {
        let theme = appState.visualTheme
        let tokens = theme.tokens

        ZStack {
            MomoThemeBackground(theme: theme)

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 18) {
                    // Header
                    HStack {
                        Text("故事馆")
                            .font(.system(size: 26, weight: .bold, design: .rounded))
                            .foregroundStyle(tokens.primaryText)
                        Spacer()
                        Button {
                            showFavoritesOnly.toggle()
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: showFavoritesOnly ? "heart.fill" : "heart")
                                Text("收藏")
                                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                            }
                            .foregroundStyle(showFavoritesOnly ? Color(hex: "FF7B9C") : tokens.primaryText)
                            .padding(.horizontal, 12)
                            .frame(minHeight: 40)
                            .background(tokens.surface)
                            .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.top, 8)

                    // Category Pills
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 10) {
                            ForEach(categories, id: \.self) { cat in
                                let active = selectedCategory == cat
                                Button {
                                    selectedCategory = cat
                                } label: {
                                    Text(cat)
                                        .font(.system(size: 14, weight: .bold, design: .rounded))
                                        .foregroundStyle(active ? tokens.ctaText : tokens.primaryText)
                                        .padding(.horizontal, 16)
                                        .frame(minHeight: 40)
                                        .background(active ? tokens.accentPrimary : tokens.surface)
                                        .clipShape(Capsule())
                                        .overlay(
                                            Capsule().stroke(
                                                active ? Color.clear : tokens.surfaceBorder,
                                                lineWidth: 1
                                            )
                                        )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    // Featured Story Banner (matches mono-demo.png Screen 2)
                    if let featured = filteredStories.first {
                        Button {
                            onPlayStory(featured)
                        } label: {
                            ZStack(alignment: .bottomLeading) {
                                StoryCoverArt(coverKey: featured.coverKey, cornerRadius: tokens.cardCornerRadius)
                                    .frame(height: 176)

                                LinearGradient(
                                    colors: [.clear, Color.black.opacity(0.72)],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                                .clipShape(RoundedRectangle(cornerRadius: tokens.cardCornerRadius, style: .continuous))

                                HStack(alignment: .bottom) {
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(featured.title)
                                            .font(.system(size: 21, weight: .bold, design: .rounded))
                                            .foregroundStyle(.white)
                                        Text(featured.subtitle)
                                            .font(.system(size: 13))
                                            .foregroundStyle(.white.opacity(0.88))
                                            .lineLimit(1)
                                    }
                                    Spacer()
                                    Image(systemName: "play.circle.fill")
                                        .font(.system(size: 44))
                                        .foregroundStyle(.white)
                                }
                                .padding(16)
                            }
                        }
                        .buttonStyle(.plain)
                    }

                    // AI Personalized Story CTA: "给我编一个故事"
                    Button {
                        showGenerateSheet = true
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: "wand.and.stars")
                                .font(.system(size: 20, weight: .bold))
                            Text("给我编一个专属故事")
                                .font(.system(size: 17, weight: .bold, design: .rounded))
                        }
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity, minHeight: 54)
                        .background(
                            LinearGradient(
                                colors: [Color(hex: "8A76F9"), Color(hex: "B388FF")],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                        .shadow(color: Color(hex: "6C5CE7").opacity(0.35), radius: 12, y: 6)
                    }
                    .buttonStyle(.plain)

                    // Grid of Stories or Empty State
                    Text("热门推荐")
                        .font(.system(size: 18, weight: .bold, design: .rounded))
                        .foregroundStyle(tokens.primaryText)

                    if filteredStories.isEmpty {
                        MomoCard(theme: theme) {
                            VStack(spacing: 12) {
                                Image(systemName: "sparkles")
                                    .font(.system(size: 36))
                                    .foregroundStyle(tokens.accentPrimary)
                                Text("当前分类还没有故事哦")
                                    .font(.system(size: 16, weight: .bold, design: .rounded))
                                    .foregroundStyle(tokens.primaryText)
                                Text("点一点上方魔法按钮，马上为宝贝编一个吧")
                                    .font(.system(size: 13))
                                    .foregroundStyle(tokens.secondaryText)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 20)
                        }
                    } else {
                        LazyVGrid(columns: [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)], spacing: 14) {
                            ForEach(filteredStories) { story in
                                Button {
                                    onPlayStory(story)
                                } label: {
                                    MomoCard(theme: theme, padding: 10) {
                                        VStack(alignment: .leading, spacing: 8) {
                                            StoryCoverArt(coverKey: story.coverKey, cornerRadius: 16)
                                                .frame(height: 112)

                                            Text(story.title)
                                                .font(.system(size: 15, weight: .bold, design: .rounded))
                                                .foregroundStyle(tokens.primaryText)
                                                .lineLimit(1)

                                            HStack(spacing: 4) {
                                                Image(systemName: story.isParentVoiceSynthesized ? "waveform" : "sparkles")
                                                    .font(.system(size: 10))
                                                Text(story.isParentVoiceSynthesized ? "父母声音故事" : story.category)
                                                    .font(.system(size: 11, weight: .medium, design: .rounded))
                                            }
                                            .foregroundStyle(tokens.accentPrimary)
                                        }
                                    }
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 28)
            }
        }
        .sheet(isPresented: $showGenerateSheet) {
            StoryGeneratorSheet(onCreated: { created in
                showGenerateSheet = false
                onPlayStory(created)
            })
            .environmentObject(appState)
        }
    }
}

private struct StoryGeneratorSheet: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.dismiss) private var dismiss

    let onCreated: (Story) -> Void

    @State private var selectedTheme: String = "恐龙"
    @State private var customPrompt: String = ""
    @State private var selectedVoiceId: String? = nil
    @State private var isGenerating: Bool = false
    @State private var currentStageMessage: String = ""
    @State private var progressPercent: Int = 0

    private let themes = ["恐龙", "太空", "森林", "海洋", "睡前", "成长", "认知"]

    var body: some View {
        let theme = appState.visualTheme
        let tokens = theme.tokens

        NavigationStack {
            ZStack {
                MomoThemeBackground(theme: theme)

                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        MomoCard(theme: theme) {
                            VStack(alignment: .leading, spacing: 12) {
                                Text("选择故事主题")
                                    .font(.system(size: 16, weight: .bold, design: .rounded))
                                    .foregroundStyle(tokens.primaryText)

                                LazyVGrid(columns: [GridItem(.adaptive(minimum: 78), spacing: 8)], spacing: 8) {
                                    ForEach(themes, id: \.self) { t in
                                        let active = selectedTheme == t
                                        Button {
                                            selectedTheme = t
                                        } label: {
                                            Text(t)
                                                .font(.system(size: 14, weight: .semibold, design: .rounded))
                                                .frame(maxWidth: .infinity, minHeight: 40)
                                                .background(active ? tokens.accentPrimary : Color.clear)
                                                .foregroundStyle(active ? tokens.ctaText : tokens.primaryText)
                                                .clipShape(Capsule())
                                                .overlay(Capsule().stroke(tokens.surfaceBorder, lineWidth: 1))
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                            }
                        }

                        MomoCard(theme: theme) {
                            VStack(alignment: .leading, spacing: 12) {
                                Text("选择讲述声音")
                                    .font(.system(size: 16, weight: .bold, design: .rounded))
                                    .foregroundStyle(tokens.primaryText)

                                voiceChoiceRow(id: nil, title: "Momo 故事屋（默认温柔 AI 声音）", subtitle: "无需录制，即刻可用")

                                ForEach(appState.readyParentVoices) { voice in
                                    voiceChoiceRow(
                                        id: voice.id,
                                        title: "\(voice.displayName)故事（AI 合成）",
                                        subtitle: "已授权声音模型 · 非实时真人通话"
                                    )
                                }

                                if appState.readyParentVoices.isEmpty {
                                    Text("提示：可在「我的 → 父母声音管理」中录制并授权爸爸或妈妈的声音。")
                                        .font(.system(size: 12))
                                        .foregroundStyle(tokens.secondaryText)
                                }
                            }
                        }

                        MomoCard(theme: theme) {
                            VStack(alignment: .leading, spacing: 10) {
                                Text("补充故事小心愿（可选）")
                                    .font(.system(size: 16, weight: .bold, design: .rounded))
                                    .foregroundStyle(tokens.primaryText)
                                TextField("例如：小恐龙帮好朋友找到亮晶晶的星星", text: $customPrompt)
                                    .padding(12)
                                    .background(theme.isDarkCanvas ? Color.white.opacity(0.1) : Color.black.opacity(0.04))
                                    .foregroundStyle(tokens.primaryText)
                                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                Text("所有故事均经过 2～5 岁适龄约束与儿童安全内容审核。")
                                    .font(.system(size: 12))
                                    .foregroundStyle(tokens.secondaryText)
                            }
                        }

                        if isGenerating {
                            MomoCard(theme: theme) {
                                VStack(alignment: .leading, spacing: 10) {
                                    HStack {
                                        ProgressView()
                                        Text(currentStageMessage.isEmpty ? "正在生成专属故事..." : currentStageMessage)
                                            .font(.system(size: 14, weight: .semibold, design: .rounded))
                                            .foregroundStyle(tokens.primaryText)
                                    }
                                    ProgressView(value: Double(progressPercent), total: 100)
                                        .tint(tokens.accentPrimary)
                                }
                            }
                        }

                        MomoPrimaryButton(
                            title: isGenerating ? "魔法创作中..." : "开始创作专属故事",
                            icon: "wand.and.stars",
                            theme: theme,
                            isDisabled: isGenerating
                        ) {
                            isGenerating = true
                            Task {
                                let created = await appState.generateStory(
                                    theme: selectedTheme,
                                    customPrompt: customPrompt,
                                    voiceId: selectedVoiceId
                                ) { job in
                                    progressPercent = job.progressPercent
                                    currentStageMessage = job.stageMessage
                                }
                                isGenerating = false
                                if let created {
                                    onCreated(created)
                                }
                            }
                        }
                    }
                    .padding(20)
                }
            }
            .navigationTitle("AI 专属故事")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("关闭") { dismiss() }
                }
            }
            .onAppear {
                if selectedVoiceId == nil {
                    selectedVoiceId = appState.readyParentVoices.first?.id
                }
            }
        }
    }

    private func voiceChoiceRow(id: String?, title: String, subtitle: String) -> some View {
        let tokens = appState.visualTheme.tokens
        let selected = selectedVoiceId == id
        return Button {
            selectedVoiceId = id
        } label: {
            HStack(spacing: 12) {
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 20))
                    .foregroundStyle(selected ? tokens.accentPrimary : tokens.secondaryText)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 14, weight: .semibold, design: .rounded))
                        .foregroundStyle(tokens.primaryText)
                    Text(subtitle)
                        .font(.system(size: 11))
                        .foregroundStyle(tokens.secondaryText)
                }
                Spacer()
            }
            .padding(10)
            .background(selected ? tokens.accentPrimary.opacity(0.14) : Color.clear)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}
