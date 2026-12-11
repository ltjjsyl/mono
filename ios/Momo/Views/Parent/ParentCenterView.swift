import SwiftUI

struct ParentCenterView: View {
    @EnvironmentObject var appState: AppState

    @State private var showThemeShowcase: Bool = false
    @State private var showEditChildSheet: Bool = false
    @State private var showExportSheet: Bool = false
    @State private var exportedJSON: String = ""
    @State private var showDeleteConfirm: Bool = false

    @State private var dailyLimit: Int = 60
    @State private var allowedStart: String = "07:00"
    @State private var allowedEnd: String = "21:30"
    @State private var blockedKeywordsText: String = ""
    @State private var saveToast: String?

    var body: some View {
        let theme = appState.visualTheme
        let tokens = theme.tokens

        NavigationStack {
            ZStack {
                MomoThemeBackground(theme: theme)

                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 18) {
                        // Parent Mode Active Header
                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("家长中心")
                                    .font(.system(size: 26, weight: .bold, design: .rounded))
                                    .foregroundStyle(tokens.primaryText)
                                Text("监护人：\(appState.guardian?.displayName ?? "家长") · 今日已听 \(Int(appState.usageStatus?.usedMinutesToday ?? 0)) / \(appState.controls.dailyLimitMinutes) 分钟")
                                    .font(.system(size: 12))
                                    .foregroundStyle(tokens.secondaryText)
                            }
                            Spacer()
                            Button {
                                appState.lockParentGate()
                            } label: {
                                Label("锁定门禁", systemImage: "lock.fill")
                                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                                    .foregroundStyle(tokens.primaryText)
                                    .padding(.horizontal, 12)
                                    .frame(minHeight: 36)
                                    .background(tokens.surface)
                                    .clipShape(Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(.top, 8)

                        // 1. Voice Management Entry Card (aligned with mono-demo.png Screen 6)
                        NavigationLink {
                            VoiceManagementView()
                                .environmentObject(appState)
                        } label: {
                            MomoCard(theme: theme) {
                                HStack(spacing: 14) {
                                    ZStack {
                                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                                            .fill(tokens.accentPrimary.opacity(0.22))
                                            .frame(width: 52, height: 52)
                                        Image(systemName: "waveform.and.mic")
                                            .font(.system(size: 24))
                                            .foregroundStyle(tokens.accentPrimary)
                                    }
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text("声音管理（爸爸 / 妈妈 / 家人）")
                                            .font(.system(size: 16, weight: .bold, design: .rounded))
                                            .foregroundStyle(tokens.primaryText)
                                        Text("已授权可用 \(appState.readyParentVoices.count) 个 · 录制、试听与撤销")
                                            .font(.system(size: 12))
                                            .foregroundStyle(tokens.secondaryText)
                                    }
                                    Spacer()
                                    Image(systemName: "chevron.right")
                                        .foregroundStyle(tokens.secondaryText)
                                }
                            }
                        }
                        .buttonStyle(.plain)

                        // 2. Child Profile Summary & Edit
                        Button {
                            showEditChildSheet = true
                        } label: {
                            MomoCard(theme: theme) {
                                HStack(spacing: 14) {
                                    ZStack {
                                        Circle()
                                            .fill(tokens.accentSecondary.opacity(0.24))
                                            .frame(width: 48, height: 48)
                                        Image(systemName: "face.smiling.fill")
                                            .font(.system(size: 24))
                                            .foregroundStyle(tokens.accentSecondary)
                                    }
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text("孩子档案 · \(appState.activeChild?.nickname ?? "宝贝")")
                                            .font(.system(size: 16, weight: .bold, design: .rounded))
                                            .foregroundStyle(tokens.primaryText)
                                        Text("\(appState.activeChild?.ageGroup ?? "3-4") 岁 · 偏好：\(appState.activeChild?.interests.joined(separator: "、") ?? "恐龙、太空")")
                                            .font(.system(size: 12))
                                            .foregroundStyle(tokens.secondaryText)
                                    }
                                    Spacer()
                                    Image(systemName: "chevron.right")
                                        .foregroundStyle(tokens.secondaryText)
                                }
                            }
                        }
                        .buttonStyle(.plain)

                        // 3. Three Visual Themes Switcher (A / B / C)
                        MomoCard(theme: theme) {
                            VStack(alignment: .leading, spacing: 12) {
                                HStack {
                                    Label("视觉方案选择（A / B / C）", systemImage: "paintbrush.fill")
                                        .font(.system(size: 16, weight: .bold, design: .rounded))
                                        .foregroundStyle(tokens.primaryText)
                                    Spacer()
                                    Button("三套并排对比 ›") {
                                        showThemeShowcase = true
                                    }
                                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                                    .foregroundStyle(tokens.accentPrimary)
                                }

                                HStack(spacing: 10) {
                                    ForEach(MomoVisualTheme.allCases) { candidate in
                                        let active = appState.visualTheme == candidate
                                        Button {
                                            appState.selectVisualTheme(candidate)
                                        } label: {
                                            VStack(spacing: 4) {
                                                Text(candidate.badge)
                                                    .font(.system(size: 10, weight: .bold))
                                                Text(candidate.title)
                                                    .font(.system(size: 13, weight: .bold, design: .rounded))
                                            }
                                            .frame(maxWidth: .infinity, minHeight: 50)
                                            .background(active ? tokens.accentPrimary : Color.clear)
                                            .foregroundStyle(active ? tokens.ctaText : tokens.primaryText)
                                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                                            .overlay(
                                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                                    .stroke(tokens.surfaceBorder, lineWidth: 1)
                                            )
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                            }
                        }

                        // 4. Time Limit & Content Safety Controls
                        MomoCard(theme: theme) {
                            VStack(alignment: .leading, spacing: 14) {
                                Label("使用时长与内容安全控制", systemImage: "hourglass")
                                    .font(.system(size: 16, weight: .bold, design: .rounded))
                                    .foregroundStyle(tokens.primaryText)

                                Stepper("每日使用上限：\(dailyLimit) 分钟", value: $dailyLimit, in: 15...180, step: 15)
                                    .font(.system(size: 14, weight: .medium))
                                    .foregroundStyle(tokens.primaryText)

                                HStack(spacing: 12) {
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text("可用开始时段")
                                            .font(.system(size: 12))
                                            .foregroundStyle(tokens.secondaryText)
                                        TextField("07:00", text: $allowedStart)
                                            .padding(10)
                                            .background(theme.isDarkCanvas ? Color.white.opacity(0.1) : Color.black.opacity(0.05))
                                            .foregroundStyle(tokens.primaryText)
                                            .clipShape(RoundedRectangle(cornerRadius: 10))
                                    }
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text("可用结束时段")
                                            .font(.system(size: 12))
                                            .foregroundStyle(tokens.secondaryText)
                                        TextField("21:30", text: $allowedEnd)
                                            .padding(10)
                                            .background(theme.isDarkCanvas ? Color.white.opacity(0.1) : Color.black.opacity(0.05))
                                            .foregroundStyle(tokens.primaryText)
                                            .clipShape(RoundedRectangle(cornerRadius: 10))
                                    }
                                }

                                VStack(alignment: .leading, spacing: 4) {
                                    Text("家长自定义屏蔽词（逗号分隔）")
                                        .font(.system(size: 12))
                                        .foregroundStyle(tokens.secondaryText)
                                    TextField("例如：怪兽,打雷", text: $blockedKeywordsText)
                                        .padding(10)
                                        .background(theme.isDarkCanvas ? Color.white.opacity(0.1) : Color.black.opacity(0.05))
                                        .foregroundStyle(tokens.primaryText)
                                        .clipShape(RoundedRectangle(cornerRadius: 10))
                                }

                                Button {
                                    var updated = appState.controls
                                    updated.dailyLimitMinutes = dailyLimit
                                    updated.allowedStartTime = allowedStart
                                    updated.allowedEndTime = allowedEnd
                                    updated.blockedKeywords = blockedKeywordsText
                                        .split(separator: ",")
                                        .map { $0.trimmingCharacters(in: .whitespaces) }
                                        .filter { !$0.isEmpty }
                                    Task {
                                        await appState.saveParentalControls(updated)
                                        saveToast = "家长控制设置已保存生效"
                                    }
                                } label: {
                                    Text("保存时长与内容规则")
                                        .font(.system(size: 14, weight: .bold, design: .rounded))
                                        .foregroundStyle(tokens.ctaText)
                                        .frame(maxWidth: .infinity, minHeight: 44)
                                        .background(tokens.accentPrimary)
                                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                                }
                                .buttonStyle(.plain)

                                if let saveToast {
                                    Text(saveToast)
                                        .font(.system(size: 12, weight: .semibold))
                                        .foregroundStyle(Color(hex: "34D399"))
                                }
                            }
                        }

                        // 5. Privacy, Data Export & Complete Account Deletion (P0 Compliance)
                        MomoCard(theme: theme) {
                            VStack(alignment: .leading, spacing: 12) {
                                Label("儿童隐私与数据管理", systemImage: "lock.doc.fill")
                                    .font(.system(size: 16, weight: .bold, design: .rounded))
                                    .foregroundStyle(tokens.primaryText)

                                Button {
                                    Task {
                                        exportedJSON = await appState.exportDataJSON()
                                        showExportSheet = true
                                    }
                                } label: {
                                    HStack {
                                        Image(systemName: "square.and.arrow.up")
                                        Text("导出家庭与授权数据（JSON）")
                                        Spacer()
                                    }
                                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                                    .foregroundStyle(tokens.primaryText)
                                    .padding(12)
                                    .background(theme.isDarkCanvas ? Color.white.opacity(0.08) : Color.black.opacity(0.04))
                                    .clipShape(RoundedRectangle(cornerRadius: 12))
                                }
                                .buttonStyle(.plain)

                                Button {
                                    showDeleteConfirm = true
                                } label: {
                                    HStack {
                                        Image(systemName: "trash.fill")
                                        Text("一键彻底删除账号与全部数据")
                                        Spacer()
                                    }
                                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                                    .foregroundStyle(Color(hex: "FF6B6B"))
                                    .padding(12)
                                    .background(Color(hex: "FF6B6B").opacity(0.12))
                                    .clipShape(RoundedRectangle(cornerRadius: 12))
                                }
                                .buttonStyle(.plain)

                                Button("退出当前账号") {
                                    appState.logout()
                                }
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(tokens.secondaryText)
                                .frame(maxWidth: .infinity)
                                .padding(.top, 4)
                            }
                        }
                        .padding(.bottom, 28)
                    }
                    .padding(.horizontal, 20)
                }
            }
            .onAppear {
                dailyLimit = appState.controls.dailyLimitMinutes
                allowedStart = appState.controls.allowedStartTime
                allowedEnd = appState.controls.allowedEndTime
                blockedKeywordsText = appState.controls.blockedKeywords.joined(separator: ",")
            }
            .sheet(isPresented: $showThemeShowcase) {
                ThemeShowcaseView()
                    .environmentObject(appState)
            }
            .sheet(isPresented: $showEditChildSheet) {
                ChildProfileEditorSheet()
                    .environmentObject(appState)
            }
            .sheet(isPresented: $showExportSheet) {
                NavigationStack {
                    ScrollView {
                        Text(exportedJSON)
                            .font(.system(size: 12, design: .monospaced))
                            .padding()
                            .textSelection(.enabled)
                    }
                    .navigationTitle("隐私数据导出预览")
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("关闭") { showExportSheet = false }
                        }
                    }
                }
            }
            .alert("确认彻底删除全部家庭数据？", isPresented: $showDeleteConfirm) {
                Button("取消", role: .cancel) {}
                Button("永久删除", role: .destructive) {
                    Task { _ = await appState.deleteAllFamilyData() }
                }
            } message: {
                Text("此操作不可撤销，将立即清除孩子档案、家长声音录音与克隆模型、所有定制故事以及监护人账号。")
            }
        }
    }
}

private struct ChildProfileEditorSheet: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.dismiss) private var dismiss

    @State private var nickname: String = ""
    @State private var ageGroup: String = "3-4"
    @State private var bedtime: String = "20:30"
    @State private var interestsText: String = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("孩子基本信息") {
                    TextField("孩子昵称", text: $nickname)
                    Picker("年龄段", selection: $ageGroup) {
                        Text("2～3 岁").tag("2-3")
                        Text("3～4 岁").tag("3-4")
                        Text("4～5 岁").tag("4-5")
                    }
                    TextField("习惯入睡时间（如 20:30）", text: $bedtime)
                }
                Section("故事兴趣偏好（逗号分隔）") {
                    TextField("恐龙,太空,森林", text: $interestsText)
                }
                Section {
                    Button("保存孩子档案") {
                        Task { await save() }
                    }
                }
            }
            .navigationTitle("编辑孩子档案")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
            }
            .onAppear {
                if let child = appState.activeChild {
                    nickname = child.nickname
                    ageGroup = child.ageGroup
                    bedtime = child.bedtimeTarget
                    interestsText = child.interests.joined(separator: ",")
                }
            }
        }
    }

    private func save() async {
        let interests = interestsText
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }

        if appState.isDemoMode {
            if var child = appState.activeChild {
                child.nickname = nickname
                child.ageGroup = ageGroup
                child.bedtimeTarget = bedtime
                child.interests = interests
                appState.activeChild = child
                appState.children = [child]
            }
            dismiss()
            return
        }

        if let child = appState.activeChild,
           let updated = try? await appState.api.updateChild(
               id: child.id,
               nickname: nickname,
               ageGroup: ageGroup,
               interests: interests,
               bedtimeTarget: bedtime
           ) {
            appState.activeChild = updated
            if let idx = appState.children.firstIndex(where: { $0.id == updated.id }) {
                appState.children[idx] = updated
            }
        }
        dismiss()
    }
}
