import SwiftUI

struct BedtimeSpaceView: View {
    @EnvironmentObject var appState: AppState
    @EnvironmentObject var player: AudioPlayerService

    @State private var selectedTrackId: String?
    @State private var selectedMinutes: Int = 30
    @State private var isPlayingBedtime: Bool = false

    private let timerPresets = [15, 30, 45]

    private var selectedTrack: SleepTrack? {
        if let id = selectedTrackId {
            return appState.sleepTracks.first(where: { $0.id == id })
        }
        return appState.sleepTracks.first
    }

    var body: some View {
        let childName = appState.activeChild?.nickname ?? "宝贝"

        ZStack {
            // Bedtime Space always uses low-brightness, low-stimulation night mode for sleep hygiene
            MomoThemeBackground(theme: .starryNight, forceBedtimeDim: true)

            ScrollView(showsIndicators: false) {
                VStack(spacing: 20) {
                    // Header & Gentle Night Greeting (matches mono-demo.png Screen 5)
                    VStack(spacing: 8) {
                        ZStack {
                            Circle()
                                .fill(Color(hex: "F9C74F").opacity(0.14))
                                .frame(width: 112, height: 112)
                                .blur(radius: 10)
                            Image(systemName: "moon.stars.fill")
                                .font(.system(size: 54))
                                .foregroundStyle(
                                    LinearGradient(
                                        colors: [Color(hex: "FFF0B3"), Color(hex: "F9C74F")],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    )
                                )
                        }
                        .padding(.top, 12)

                        Text("晚安，\(childName)")
                            .font(.system(size: 26, weight: .bold, design: .rounded))
                            .foregroundStyle(Color(hex: "FAF8FF"))

                        Text("愿你做一个甜甜的梦 · 夜间低亮度护眼已开启")
                            .font(.system(size: 13, design: .rounded))
                            .foregroundStyle(Color(hex: "C5C0E3"))
                    }

                    // Active Countdown & Fade-Out Status Pill
                    if let remaining = player.sleepTimerRemainingSec, isPlayingBedtime {
                        HStack(spacing: 8) {
                            Image(systemName: player.isFadingOut ? "speaker.wave.1.fill" : "timer")
                                .foregroundStyle(Color(hex: "F9C74F"))
                            Text(
                                player.isFadingOut
                                ? "即将入睡 · 音量平滑渐弱中 (\(formatCountdown(remaining)))"
                                : "哄睡定时倒计时 \(formatCountdown(remaining)) · 结束前 \(appState.controls.bedtimeFadeOutSec) 秒渐弱"
                            )
                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                            .foregroundStyle(Color(hex: "FAF8FF"))
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background(Color.white.opacity(0.12))
                        .clipShape(Capsule())
                    }

                    // Sleep Tracks List (Bedtime Story, Lullaby, Ocean White Noise, Rain, Starry Music)
                    VStack(spacing: 12) {
                        ForEach(appState.sleepTracks) { track in
                            let isSelected = (selectedTrack?.id == track.id)
                            Button {
                                selectedTrackId = track.id
                                if isPlayingBedtime {
                                    startSelectedTrack(track)
                                }
                            } label: {
                                MomoCard(theme: .starryNight, padding: 14, forceDarkSurface: true) {
                                    HStack(spacing: 14) {
                                        ZStack {
                                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                                .fill(iconColor(for: track.trackType).opacity(0.24))
                                                .frame(width: 48, height: 48)
                                            Image(systemName: sfSymbol(for: track.iconKey))
                                                .font(.system(size: 20, weight: .semibold))
                                                .foregroundStyle(iconColor(for: track.trackType))
                                        }

                                        VStack(alignment: .leading, spacing: 4) {
                                            Text(track.title)
                                                .font(.system(size: 16, weight: .bold, design: .rounded))
                                                .foregroundStyle(.white)
                                            Text(track.subtitle)
                                                .font(.system(size: 12))
                                                .foregroundStyle(Color(hex: "C5C0E3"))
                                        }

                                        Spacer()

                                        if isSelected && isPlayingBedtime && player.isPlaying {
                                            Image(systemName: "waveform")
                                                .font(.system(size: 18))
                                                .foregroundStyle(Color(hex: "F9C74F"))
                                        } else {
                                            Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                                                .font(.system(size: 20))
                                                .foregroundStyle(isSelected ? Color(hex: "F9C74F") : Color.white.opacity(0.35))
                                        }
                                    }
                                }
                                .overlay(
                                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                                        .stroke(isSelected ? Color(hex: "F9C74F").opacity(0.75) : Color.clear, lineWidth: 1.5)
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    // Timer Preset Pills: 15分 / 30分 / 45分
                    VStack(spacing: 10) {
                        Text("睡眠定时（结束前自动平滑渐弱，不突兀切断）")
                            .font(.system(size: 12, design: .rounded))
                            .foregroundStyle(Color(hex: "B8B2D8"))

                        HStack(spacing: 12) {
                            ForEach(timerPresets, id: \.self) { mins in
                                let active = selectedMinutes == mins
                                Button {
                                    selectedMinutes = mins
                                    if isPlayingBedtime {
                                        appState.audioPlayer.startSleepTimer(
                                            minutes: mins,
                                            fadeOutSec: appState.controls.bedtimeFadeOutSec
                                        )
                                    }
                                } label: {
                                    Text("\(mins) 分")
                                        .font(.system(size: 15, weight: .bold, design: .rounded))
                                        .foregroundStyle(active ? Color(hex: "1B1E4B") : .white)
                                        .frame(maxWidth: .infinity, minHeight: 46)
                                        .background(active ? Color(hex: "F9C74F") : Color.white.opacity(0.12))
                                        .clipShape(Capsule())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    // Primary Start / Stop Bedtime Ritual CTA
                    Button {
                        if isPlayingBedtime && player.isPlaying {
                            appState.audioPlayer.stop()
                            isPlayingBedtime = false
                        } else if let track = selectedTrack {
                            startSelectedTrack(track)
                        }
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: (isPlayingBedtime && player.isPlaying) ? "stop.circle.fill" : "play.circle.fill")
                                .font(.system(size: 22))
                            Text((isPlayingBedtime && player.isPlaying) ? "停止哄睡播放" : "开始哄睡播放（\(selectedMinutes) 分钟）")
                                .font(.system(size: 17, weight: .bold, design: .rounded))
                        }
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity, minHeight: 56)
                        .background(
                            LinearGradient(
                                colors: (isPlayingBedtime && player.isPlaying)
                                ? [Color(hex: "5E548E"), Color(hex: "3B3466")]
                                : [Color(hex: "6C63FF"), Color(hex: "9D8DF1")],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
                        .shadow(color: Color(hex: "6C63FF").opacity(0.35), radius: 14, y: 6)
                    }
                    .buttonStyle(.plain)
                    .padding(.bottom, 28)
                }
                .padding(.horizontal, 20)
            }
        }
        .onAppear {
            if selectedTrackId == nil {
                selectedTrackId = appState.sleepTracks.first?.id
            }
        }
    }

    private func startSelectedTrack(_ track: SleepTrack) {
        isPlayingBedtime = true
        appState.audioPlayer.play(
            urlString: track.audioURL,
            title: track.title,
            subtitle: track.subtitle,
            fallbackDurationSec: track.durationSec,
            loop: true
        )
        appState.audioPlayer.startSleepTimer(
            minutes: selectedMinutes,
            fadeOutSec: appState.controls.bedtimeFadeOutSec
        )
        if !appState.isDemoMode {
            Task {
                try? await appState.api.logSleepSession(
                    childId: appState.activeChild?.id,
                    trackId: track.id,
                    durationSec: 60
                )
            }
        }
    }

    private func sfSymbol(for key: String) -> String {
        switch key {
        case "moon_story": return "moon.stars.fill"
        case "music_note": return "music.note"
        case "ocean_wave": return "water.waves"
        case "rain_cloud": return "cloud.rain.fill"
        default: return "sparkles"
        }
    }

    private func iconColor(for type: String) -> Color {
        switch type {
        case "bedtime_story": return Color(hex: "F9C74F")
        case "lullaby": return Color(hex: "B388FF")
        case "white_noise": return Color(hex: "70D6FF")
        default: return Color(hex: "9D8DF1")
        }
    }

    private func formatCountdown(_ sec: Int) -> String {
        String(format: "%02d:%02d", max(0, sec) / 60, max(0, sec) % 60)
    }
}
