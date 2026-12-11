import SwiftUI

struct StoryPlayerView: View {
    @EnvironmentObject var appState: AppState
    @EnvironmentObject var player: AudioPlayerService
    @Environment(\.dismiss) private var dismiss

    let story: Story

    @State private var isFavorite: Bool = false
    @State private var sleepDimMode: Bool = false
    @State private var showTimerSheet: Bool = false
    @State private var showTranscript: Bool = false
    @State private var startedAt: Date = Date()

    var body: some View {
        let theme = appState.visualTheme

        ZStack {
            MomoThemeBackground(theme: theme, forceBedtimeDim: sleepDimMode || theme == .starryNight)

            VStack(spacing: 18) {
                // Top Bar
                HStack {
                    Button {
                        finishAndDismiss()
                    } label: {
                        Image(systemName: "chevron.down")
                            .font(.system(size: 18, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: 44, height: 44)
                            .background(Color.white.opacity(0.14))
                            .clipShape(Circle())
                    }
                    Spacer()
                    Text("故事播放")
                        .font(.system(size: 16, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white.opacity(0.9))
                    Spacer()
                    Button {
                        showTranscript.toggle()
                    } label: {
                        Image(systemName: showTranscript ? "doc.text.fill" : "doc.text")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(width: 44, height: 44)
                            .background(Color.white.opacity(0.14))
                            .clipShape(Circle())
                    }
                }
                .padding(.top, 8)

                // Cover Art or Transcript
                if showTranscript {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("故事绘本文字")
                                .font(.system(size: 14, weight: .bold, design: .rounded))
                                .foregroundStyle(Color(hex: "F9C74F"))
                            Text(story.contentText)
                                .font(.system(size: 17, weight: .regular, design: .rounded))
                                .lineSpacing(8)
                                .foregroundStyle(.white.opacity(0.94))
                        }
                        .padding(20)
                    }
                    .frame(maxHeight: 280)
                    .background(Color.white.opacity(0.10))
                    .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                } else {
                    StoryCoverArt(coverKey: story.coverKey, cornerRadius: 28)
                        .frame(height: 270)
                        .opacity(sleepDimMode ? 0.65 : 1.0)
                        .shadow(color: .black.opacity(0.35), radius: 20, y: 12)
                }

                // Title & Clear AI / Parent Voice Attribution (Compliance requirement)
                VStack(spacing: 6) {
                    Text(story.title)
                        .font(.system(size: 24, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.center)

                    HStack(spacing: 6) {
                        Image(systemName: story.isParentVoiceSynthesized ? "waveform.circle.fill" : "sparkles")
                            .font(.system(size: 12))
                        Text("来自：\(story.narratorLabel)")
                            .font(.system(size: 14, weight: .semibold, design: .rounded))
                    }
                    .foregroundStyle(Color(hex: "F9C74F"))

                    Text(story.aiDisclosureNote)
                        .font(.system(size: 11))
                        .foregroundStyle(Color(hex: "C9C5E8"))
                        .multilineTextAlignment(.center)
                }
                .padding(.horizontal, 12)

                // Progress Slider
                VStack(spacing: 6) {
                    Slider(
                        value: Binding(
                            get: { player.currentTimeSec },
                            set: { player.seek(to: $0) }
                        ),
                        in: 0...max(1, player.durationSec)
                    )
                    .tint(Color(hex: "F9C74F"))

                    HStack {
                        Text(formatTime(player.currentTimeSec))
                        Spacer()
                        if let timerRem = player.sleepTimerRemainingSec {
                            Label(
                                player.isFadingOut ? "音量渐弱中 \(formatTime(Double(timerRem)))" : "定时 \(formatTime(Double(timerRem)))",
                                systemImage: "timer"
                            )
                            .foregroundStyle(Color(hex: "F9C74F"))
                        }
                        Spacer()
                        Text(formatTime(player.durationSec))
                    }
                    .font(.system(size: 12, design: .monospaced))
                    .foregroundStyle(Color(hex: "D3CEEE"))
                }

                // Playback Controls (Large child/parent-friendly targets >= 52pt)
                HStack(spacing: 34) {
                    Button {
                        player.skip(by: -15)
                    } label: {
                        Image(systemName: "gobackward.15")
                            .font(.system(size: 28, weight: .medium))
                            .foregroundStyle(.white)
                            .frame(width: 52, height: 52)
                    }

                    Button {
                        player.togglePlayPause()
                    } label: {
                        ZStack {
                            Circle()
                                .fill(
                                    LinearGradient(
                                        colors: [Color(hex: "9D8DF1"), Color(hex: "6C63FF")],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    )
                                )
                                .frame(width: 78, height: 78)
                                .shadow(color: Color(hex: "6C63FF").opacity(0.45), radius: 14, y: 6)
                            Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                                .font(.system(size: 30, weight: .bold))
                                .foregroundStyle(.white)
                        }
                    }

                    Button {
                        player.skip(by: 15)
                    } label: {
                        Image(systemName: "goforward.15")
                            .font(.system(size: 28, weight: .medium))
                            .foregroundStyle(.white)
                            .frame(width: 52, height: 52)
                    }
                }
                .padding(.vertical, 4)

                Spacer(minLength: 4)

                // Bottom Utility Row (matches mono-demo.png Screen 3: 定时关闭 / 睡眠模式 / 收藏)
                HStack {
                    bottomAction(
                        icon: "timer",
                        label: player.sleepTimerRemainingSec != nil ? "已定时" : "定时关闭",
                        active: player.sleepTimerRemainingSec != nil
                    ) {
                        showTimerSheet = true
                    }
                    Spacer()
                    bottomAction(
                        icon: "moon.zzz.fill",
                        label: sleepDimMode ? "护眼已开" : "睡眠模式",
                        active: sleepDimMode
                    ) {
                        withAnimation(.easeInOut(duration: 0.3)) {
                            sleepDimMode.toggle()
                        }
                    }
                    Spacer()
                    bottomAction(
                        icon: isFavorite ? "heart.fill" : "heart",
                        label: isFavorite ? "已收藏" : "收藏",
                        active: isFavorite
                    ) {
                        isFavorite.toggle()
                        Task { await appState.toggleFavorite(story) }
                    }
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 18)
            }
            .padding(.horizontal, 22)
        }
        .onAppear {
            isFavorite = story.isFavorite
            startedAt = Date()
            appState.audioPlayer.play(
                urlString: story.audioURL,
                title: story.title,
                subtitle: story.narratorLabel,
                fallbackDurationSec: story.durationSec,
                loop: false,
                startPositionSec: Double(story.lastPositionSec)
            )
        }
        .confirmationDialog("选择睡前定时停止（最后 30 秒音量平滑渐弱）", isPresented: $showTimerSheet, titleVisibility: .visible) {
            Button("15 分钟后渐弱停止") {
                appState.audioPlayer.startSleepTimer(minutes: 15, fadeOutSec: appState.controls.bedtimeFadeOutSec)
            }
            Button("30 分钟后渐弱停止") {
                appState.audioPlayer.startSleepTimer(minutes: 30, fadeOutSec: appState.controls.bedtimeFadeOutSec)
            }
            Button("45 分钟后渐弱停止") {
                appState.audioPlayer.startSleepTimer(minutes: 45, fadeOutSec: appState.controls.bedtimeFadeOutSec)
            }
            if appState.audioPlayer.sleepTimerRemainingSec != nil {
                Button("取消定时", role: .destructive) {
                    appState.audioPlayer.cancelSleepTimer()
                }
            }
            Button("关闭", role: .cancel) {}
        }
    }

    private func bottomAction(icon: String, label: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(active ? Color(hex: "F9C74F") : .white.opacity(0.85))
                Text(label)
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundStyle(active ? Color(hex: "F9C74F") : Color(hex: "D3CEEE"))
            }
            .frame(minWidth: 68, minHeight: 50)
        }
        .buttonStyle(.plain)
    }

    private func finishAndDismiss() {
        let listened = max(0, Int(Date().timeIntervalSince(startedAt)))
        let pos = Int(appState.audioPlayer.currentTimeSec)
        let completed = appState.audioPlayer.currentTimeSec >= max(1, appState.audioPlayer.durationSec - 2)
        appState.audioPlayer.stop()
        Task {
            await appState.recordPlayback(story: story, positionSec: pos, deltaSec: listened, completed: completed)
        }
        dismiss()
    }

    private func formatTime(_ sec: Double) -> String {
        let total = max(0, Int(sec))
        return String(format: "%02d:%02d", total / 60, total % 60)
    }
}
