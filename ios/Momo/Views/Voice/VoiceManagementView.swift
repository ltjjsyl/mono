import SwiftUI

struct VoiceManagementView: View {
    @EnvironmentObject var appState: AppState

    @State private var selectedVoiceForRecording: VoiceProfile?
    @State private var showAddFamilySheet: Bool = false
    @State private var newDisplayName: String = "奶奶的声音"
    @State private var newSpeakerName: String = "奶奶"
    @State private var voiceToRevoke: VoiceProfile?
    @State private var statusFeedback: String?

    var body: some View {
        let theme = appState.visualTheme
        let tokens = theme.tokens

        ZStack {
            MomoThemeBackground(theme: theme)

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 18) {
                    // Compliance notice banner
                    MomoCard(theme: theme, padding: 14) {
                        HStack(alignment: .top, spacing: 12) {
                            Image(systemName: "shield.checkered")
                                .font(.system(size: 22))
                                .foregroundStyle(tokens.accentPrimary)
                            VStack(alignment: .leading, spacing: 4) {
                                Text("声音授权与隐私承诺")
                                    .font(.system(size: 14, weight: .bold, design: .rounded))
                                    .foregroundStyle(tokens.primaryText)
                                Text("声音克隆需由声音本人明确授权，仅限本家庭账户内为孩子合成故事与晚安留言。随时可试听、暂停或一键彻底撤销删除。")
                                    .font(.system(size: 12))
                                    .foregroundStyle(tokens.secondaryText)
                            }
                        }
                    }

                    if let feedback = statusFeedback {
                        Text(feedback)
                            .font(.system(size: 13, weight: .semibold, design: .rounded))
                            .foregroundStyle(tokens.accentPrimary)
                            .padding(.horizontal, 6)
                    }

                    // Voice Profiles List (Dad, Mom, Family)
                    ForEach(appState.voices) { voice in
                        voiceCard(voice)
                    }

                    // Add Family Member Voice CTA (matches mono-demo.png Screen 6)
                    Button {
                        showAddFamilySheet = true
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "plus.circle.fill")
                                .font(.system(size: 20))
                            Text("添加家人声音（如爷爷 / 奶奶 / 外婆）")
                                .font(.system(size: 15, weight: .bold, design: .rounded))
                        }
                        .foregroundStyle(tokens.primaryText)
                        .frame(maxWidth: .infinity, minHeight: 54)
                        .background(tokens.surface)
                        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 20, style: .continuous)
                                .stroke(tokens.accentPrimary.opacity(0.6), style: StrokeStyle(lineWidth: 1.5, dash: [6]))
                        )
                    }
                    .buttonStyle(.plain)
                    .padding(.bottom, 24)
                }
                .padding(.horizontal, 20)
                .padding(.top, 12)
            }
        }
        .navigationTitle("父母声音管理")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $selectedVoiceForRecording) { voice in
            VoiceRecordingAuthorizationSheet(voice: voice) { updated in
                if let idx = appState.voices.firstIndex(where: { $0.id == updated.id }) {
                    appState.voices[idx] = updated
                }
                statusFeedback = "「\(updated.displayName)」已完成录制与本人授权，可用于故事合成。"
            }
            .environmentObject(appState)
        }
        .sheet(isPresented: $showAddFamilySheet) {
            NavigationStack {
                Form {
                    Section("家人声音信息") {
                        TextField("展示名称（如：奶奶的声音）", text: $newDisplayName)
                        TextField("声音本人称呼（如：奶奶）", text: $newSpeakerName)
                    }
                    Section {
                        Button("创建声音档案") {
                            Task { await addFamilyVoice() }
                        }
                    }
                }
                .navigationTitle("添加家人声音")
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("取消") { showAddFamilySheet = false }
                    }
                }
            }
            .presentationDetents([.medium])
        }
        .alert("确认撤销授权并彻底删除声音模型？", isPresented: Binding(
            get: { voiceToRevoke != nil },
            set: { if !$0 { voiceToRevoke = nil } }
        )) {
            Button("取消", role: .cancel) { voiceToRevoke = nil }
            Button("确认撤销并删除", role: .destructive) {
                if let target = voiceToRevoke {
                    Task { await revokeVoice(target) }
                }
                voiceToRevoke = nil
            }
        } message: {
            Text("撤销后将立即删除原始录音样本与已生成的声音模型，且不再允许用于新故事合成。")
        }
    }

    private func voiceCard(_ voice: VoiceProfile) -> some View {
        let theme = appState.visualTheme
        let tokens = theme.tokens

        return MomoCard(theme: theme) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 14) {
                    ZStack {
                        Circle()
                            .fill(roleTint(voice.role).opacity(0.24))
                            .frame(width: 54, height: 54)
                        Image(systemName: voice.role == "mom" ? "person.crop.circle.fill" : "person.fill")
                            .font(.system(size: 26))
                            .foregroundStyle(roleTint(voice.role))
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 6) {
                            Text(voice.displayName)
                                .font(.system(size: 17, weight: .bold, design: .rounded))
                                .foregroundStyle(tokens.primaryText)
                            statusBadge(voice.status)
                        }
                        Text("声音本人：\(voice.speakerName) · 引擎：\(voice.providerName)")
                            .font(.system(size: 12))
                            .foregroundStyle(tokens.secondaryText)
                    }
                    Spacer()
                }

                if let feedback = voice.qualityFeedback {
                    Text(feedback)
                        .font(.system(size: 12))
                        .foregroundStyle(tokens.secondaryText)
                }

                // Action Row
                HStack(spacing: 10) {
                    if voice.status == .unrecorded || voice.status == .recording || voice.status == .processing {
                        Button {
                            selectedVoiceForRecording = voice
                        } label: {
                            Label(voice.status == .unrecorded ? "开始录制与授权" : "重新录制 / 授权", systemImage: "mic.fill")
                                .font(.system(size: 13, weight: .bold, design: .rounded))
                                .foregroundStyle(tokens.ctaText)
                                .padding(.horizontal, 14)
                                .frame(minHeight: 40)
                                .background(tokens.accentPrimary)
                                .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }

                    if voice.status == .ready || voice.status == .paused {
                        Button {
                            appState.audioPlayer.play(
                                urlString: voice.previewAudioURL ?? "",
                                title: "\(voice.displayName)试听",
                                subtitle: "授权声音试听样本",
                                fallbackDurationSec: 6
                            )
                            statusFeedback = "正在试听「\(voice.displayName)」合成样例..."
                        } label: {
                            Label("试听", systemImage: "speaker.wave.2.fill")
                                .font(.system(size: 13, weight: .semibold, design: .rounded))
                                .foregroundStyle(tokens.primaryText)
                                .padding(.horizontal, 12)
                                .frame(minHeight: 40)
                                .background(tokens.accentPrimary.opacity(0.18))
                                .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)

                        Button {
                            Task { await togglePause(voice) }
                        } label: {
                            Text(voice.status == .ready ? "暂停使用" : "恢复使用")
                                .font(.system(size: 13, weight: .semibold, design: .rounded))
                                .foregroundStyle(tokens.primaryText)
                                .padding(.horizontal, 12)
                                .frame(minHeight: 40)
                                .background(Color.gray.opacity(0.2))
                                .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)

                        Spacer()

                        Button {
                            voiceToRevoke = voice
                        } label: {
                            Label("撤销删除", systemImage: "trash")
                                .font(.system(size: 12, weight: .semibold, design: .rounded))
                                .foregroundStyle(Color(hex: "FF6B6B"))
                                .frame(minHeight: 40)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private func statusBadge(_ status: VoiceStatus) -> some View {
        let color: Color = {
            switch status {
            case .ready: return Color(hex: "34D399")
            case .paused: return Color(hex: "FBBF24")
            case .revoked: return Color(hex: "F87171")
            default: return Color(hex: "94A3B8")
            }
        }()
        return Text(status.displayLabel)
            .font(.system(size: 11, weight: .bold, design: .rounded))
            .foregroundStyle(color)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(color.opacity(0.18))
            .clipShape(Capsule())
    }

    private func roleTint(_ role: String) -> Color {
        switch role {
        case "dad": return Color(hex: "60A5FA")
        case "mom": return Color(hex: "F472B6")
        default: return Color(hex: "A78BFA")
        }
    }

    private func addFamilyVoice() async {
        showAddFamilySheet = false
        if appState.isDemoMode {
            let demoVoice = VoiceProfile(
                id: "demo-fam-\(UUID().uuidString.prefix(5))",
                role: "family",
                displayName: newDisplayName,
                speakerName: newSpeakerName,
                avatarKey: "dad_avatar",
                status: .unrecorded,
                sampleDurationSec: nil,
                qualityScore: nil,
                qualityFeedback: nil,
                previewAudioURL: nil,
                providerName: "mock",
                consentGranted: false,
                consentPurpose: "仅限本家庭账户内为孩子合成适龄故事",
                authorizedAt: nil,
                revokedAt: nil,
                auditLogs: []
            )
            appState.voices.append(demoVoice)
            return
        }
        if let created = try? await appState.api.createVoice(role: "family", displayName: newDisplayName, speakerName: newSpeakerName) {
            appState.voices.append(created)
        }
    }

    private func togglePause(_ voice: VoiceProfile) async {
        if appState.isDemoMode {
            if let idx = appState.voices.firstIndex(where: { $0.id == voice.id }) {
                appState.voices[idx].status = (voice.status == .ready) ? .paused : .ready
            }
            return
        }
        let updated = voice.status == .ready
            ? try? await appState.api.pauseVoice(voiceId: voice.id)
            : try? await appState.api.resumeVoice(voiceId: voice.id)
        if let updated, let idx = appState.voices.firstIndex(where: { $0.id == updated.id }) {
            appState.voices[idx] = updated
        }
    }

    private func revokeVoice(_ voice: VoiceProfile) async {
        if appState.isDemoMode {
            if let idx = appState.voices.firstIndex(where: { $0.id == voice.id }) {
                appState.voices[idx].status = .revoked
                appState.voices[idx].consentGranted = false
            }
            statusFeedback = "已撤销「\(voice.displayName)」授权并删除样本。"
            return
        }
        if let updated = try? await appState.api.revokeVoice(voiceId: voice.id),
           let idx = appState.voices.firstIndex(where: { $0.id == updated.id }) {
            appState.voices[idx] = updated
            statusFeedback = "已撤销「\(updated.displayName)」授权并彻底删除模型。"
        }
    }
}

/// Guided recording + quality check + explicit voice-owner authorization sheet.
private struct VoiceRecordingAuthorizationSheet: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.dismiss) private var dismiss
    @StateObject private var recorder = VoiceRecorderService()

    let voice: VoiceProfile
    let onCompleted: (VoiceProfile) -> Void

    @State private var qualityResult: VoiceQualityResult?
    @State private var speakerIdentityConfirmed: Bool = false
    @State private var familyScopeConsent: Bool = false
    @State private var isSubmitting: Bool = false
    @State private var localError: String?

    private let readingScript = "“宝贝，晚上好呀。今天小星星亮起来啦，盖好软软的小被子，听我给你讲一个温暖的睡前故事吧。不管我在不在身边，熟悉的声音都会温柔地陪伴着你。”"

    var body: some View {
        let theme = appState.visualTheme
        let tokens = theme.tokens

        NavigationStack {
            ZStack {
                MomoThemeBackground(theme: theme)

                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        // Step 1: Guided reading script
                        MomoCard(theme: theme) {
                            VStack(alignment: .leading, spacing: 10) {
                                Text("第 1 步 · 请声音本人用温柔语速朗读（建议 6～20 秒）")
                                    .font(.system(size: 14, weight: .bold, design: .rounded))
                                    .foregroundStyle(tokens.accentPrimary)
                                Text(readingScript)
                                    .font(.system(size: 16, weight: .medium, design: .rounded))
                                    .lineSpacing(6)
                                    .foregroundStyle(tokens.primaryText)
                            }
                        }

                        // Step 2: Live Recorder & Waveform Meter
                        MomoCard(theme: theme) {
                            VStack(spacing: 14) {
                                // Live audio meter bar
                                GeometryReader { geo in
                                    ZStack(alignment: .leading) {
                                        Capsule().fill(Color.gray.opacity(0.25))
                                        Capsule()
                                            .fill(tokens.accentPrimary)
                                            .frame(width: max(12, geo.size.width * recorder.normalizedPower))
                                            .animation(.easeOut(duration: 0.1), value: recorder.normalizedPower)
                                    }
                                }
                                .frame(height: 12)

                                Text(recorder.isRecording
                                     ? String(format: "正在录音 %.1f 秒...", recorder.elapsedSec)
                                     : (recorder.lastRecordedURL != nil ? String(format: "已录制 %.1f 秒", recorder.elapsedSec) : "点击下方按钮开始录制"))
                                    .font(.system(size: 14, weight: .semibold, design: .monospaced))
                                    .foregroundStyle(tokens.primaryText)

                                HStack(spacing: 16) {
                                    Button {
                                        Task {
                                            if recorder.isRecording {
                                                recorder.stopRecording()
                                                await uploadAndCheckQuality()
                                            } else {
                                                qualityResult = nil
                                                localError = nil
                                                await recorder.startRecording()
                                            }
                                        }
                                    } label: {
                                        HStack(spacing: 8) {
                                            Image(systemName: recorder.isRecording ? "stop.fill" : "mic.fill")
                                            Text(recorder.isRecording ? "停止并检测音质" : "开始录音")
                                        }
                                        .font(.system(size: 15, weight: .bold, design: .rounded))
                                        .foregroundStyle(.white)
                                        .padding(.horizontal, 22)
                                        .frame(minHeight: 48)
                                        .background(recorder.isRecording ? Color(hex: "EF4444") : Color(hex: "6C63FF"))
                                        .clipShape(Capsule())
                                    }
                                    .buttonStyle(.plain)

                                    if recorder.lastRecordedURL != nil && !recorder.isRecording {
                                        Button("重录") {
                                            recorder.discardRecording()
                                            qualityResult = nil
                                        }
                                        .font(.system(size: 14, weight: .semibold))
                                        .foregroundStyle(tokens.secondaryText)
                                    }
                                }

                                if let err = recorder.errorMessage ?? localError {
                                    Text(err)
                                        .font(.system(size: 12))
                                        .foregroundStyle(Color(hex: "FF7B7B"))
                                        .multilineTextAlignment(.center)
                                }

                                if let quality = qualityResult {
                                    HStack(alignment: .top, spacing: 8) {
                                        Image(systemName: quality.passed ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                                            .foregroundStyle(quality.passed ? Color(hex: "34D399") : Color(hex: "FBBF24"))
                                        Text("\(quality.feedback)（评分 \(Int(quality.score))）")
                                            .font(.system(size: 12, weight: .medium))
                                            .foregroundStyle(tokens.primaryText)
                                    }
                                    .padding(10)
                                    .background(Color.black.opacity(0.12))
                                    .clipShape(RoundedRectangle(cornerRadius: 12))
                                }
                            }
                        }

                        // Step 3: Explicit Voice-Owner Authorization
                        MomoCard(theme: theme) {
                            VStack(alignment: .leading, spacing: 12) {
                                Text("第 2 步 · 声音本人明确授权")
                                    .font(.system(size: 14, weight: .bold, design: .rounded))
                                    .foregroundStyle(tokens.accentPrimary)

                                checkRow(
                                    isOn: $speakerIdentityConfirmed,
                                    label: "我确认以上录音由「\(voice.speakerName)」本人亲自录制，未冒用他人声音。"
                                )
                                checkRow(
                                    isOn: $familyScopeConsent,
                                    label: "我授权 Momo 仅在本家庭账户内生成儿童故事与晚安音频，且知晓可随时撤销删除。"
                                )
                            }
                        }

                        MomoPrimaryButton(
                            title: isSubmitting ? "正在授权并建模..." : "确认授权并启用声音",
                            icon: "checkmark.seal.fill",
                            theme: theme,
                            isDisabled: isSubmitting || !(speakerIdentityConfirmed && familyScopeConsent && (qualityResult?.passed == true || appState.isDemoMode))
                        ) {
                            Task { await authorizeVoice() }
                        }
                    }
                    .padding(20)
                }
            }
            .navigationTitle("录制「\(voice.displayName)」")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("关闭") {
                        recorder.stopRecording()
                        dismiss()
                    }
                }
            }
        }
    }

    private func checkRow(isOn: Binding<Bool>, label: String) -> some View {
        let tokens = appState.visualTheme.tokens
        return Button {
            isOn.wrappedValue.toggle()
        } label: {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: isOn.wrappedValue ? "checkmark.square.fill" : "square")
                    .font(.system(size: 20))
                    .foregroundStyle(isOn.wrappedValue ? tokens.accentPrimary : tokens.secondaryText)
                Text(label)
                    .font(.system(size: 13))
                    .foregroundStyle(tokens.primaryText)
                    .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
            }
        }
        .buttonStyle(.plain)
    }

    private func uploadAndCheckQuality() async {
        if appState.isDemoMode {
            let passed = recorder.elapsedSec >= 3.0
            qualityResult = VoiceQualityResult(
                passed: passed,
                durationSec: recorder.elapsedSec,
                rmsDb: -18.0,
                silenceRatio: 0.15,
                score: passed ? 93.0 : 40.0,
                feedback: passed ? "音质检测通过，声音清晰温暖（离线演示检测）" : "录音时长不足 3 秒，请重新录制"
            )
            return
        }
        guard let url = recorder.lastRecordedURL else { return }
        do {
            let res = try await appState.api.uploadVoiceSample(voiceId: voice.id, fileURL: url)
            qualityResult = res.quality
        } catch {
            localError = error.localizedDescription
        }
    }

    private func authorizeVoice() async {
        isSubmitting = true
        defer { isSubmitting = false }
        if appState.isDemoMode {
            var updated = voice
            updated.status = .ready
            updated.consentGranted = true
            updated.qualityScore = qualityResult?.score ?? 94.0
            updated.qualityFeedback = "已完成录音与本人授权（演示）"
            onCompleted(updated)
            dismiss()
            return
        }
        do {
            let updated = try await appState.api.authorizeVoice(voiceId: voice.id)
            onCompleted(updated)
            dismiss()
        } catch {
            localError = error.localizedDescription
        }
    }
}
