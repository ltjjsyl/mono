import AVFoundation
import Foundation

/// Background-capable AVFoundation audio engine with Bedtime Sleep Timer & gentle volume fade-out.
///
/// Follows Momo bedtime UX principles:
/// - Configures AVAudioSession `.playback` for lock-screen / screen-off bedtime listening.
/// - Supports 15 / 30 / 45 min sleep timer countdown.
/// - Gradually fades volume down over the final `fadeOutSec` (default 30s) so audio never cuts abruptly.
/// - Falls back smoothly to timer-driven playback when running in Offline Demo mode without a backend URL.
@MainActor
final class AudioPlayerService: ObservableObject {
    @Published var isPlaying: Bool = false
    @Published var currentTitle: String = ""
    @Published var currentSubtitle: String = ""
    @Published var currentTimeSec: Double = 0
    @Published var durationSec: Double = 1
    @Published var sleepTimerRemainingSec: Int? = nil
    @Published var isFadingOut: Bool = false
    @Published var loopPlayback: Bool = false

    private var player: AVPlayer?
    private var timeObserver: Any?
    private var endObserver: NSObjectProtocol?
    private var sleepTimerTask: Task<Void, Never>?
    private var demoTickerTask: Task<Void, Never>?
    private var fadeOutWindowSec: Int = 30
    private var isDemoSimulated: Bool = false

    init() {
        configureAudioSession()
    }

    private func configureAudioSession() {
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .spokenAudio, options: [.allowAirPlay, .allowBluetoothA2DP])
            try session.setActive(true)
        } catch {
            // Simulator or background environment may ignore some options
        }
    }

    func play(
        urlString: String,
        title: String,
        subtitle: String,
        fallbackDurationSec: Int,
        loop: Bool = false,
        startPositionSec: Double = 0
    ) {
        stop(keepTimer: true)
        configureAudioSession()

        currentTitle = title
        currentSubtitle = subtitle
        durationSec = max(1, Double(fallbackDurationSec))
        currentTimeSec = min(startPositionSec, durationSec)
        loopPlayback = loop

        guard !urlString.isEmpty, let url = URL(string: urlString) else {
            // Offline Demo Mode: simulate smooth playback progress so UI & sleep fade-out remain fully demonstrable
            isDemoSimulated = true
            isPlaying = true
            startDemoTicker()
            return
        }

        isDemoSimulated = false
        let item = AVPlayerItem(url: url)
        let avPlayer = AVPlayer(playerItem: item)
        avPlayer.volume = 1.0
        self.player = avPlayer

        if startPositionSec > 0 {
            let target = CMTime(seconds: startPositionSec, preferredTimescale: 600)
            avPlayer.seek(to: target)
        }

        let interval = CMTime(seconds: 0.5, preferredTimescale: 600)
        timeObserver = avPlayer.addPeriodicTimeObserver(forInterval: interval, queue: .main) { [weak self] time in
            Task { @MainActor in
                guard let self else { return }
                let sec = time.seconds
                if sec.isFinite && sec >= 0 {
                    self.currentTimeSec = sec
                }
                if let itemDuration = avPlayer.currentItem?.duration.seconds,
                   itemDuration.isFinite && itemDuration > 0 {
                    self.durationSec = itemDuration
                }
            }
        }

        endObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime,
            object: item,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                guard let self else { return }
                if self.loopPlayback {
                    avPlayer.seek(to: .zero)
                    avPlayer.play()
                } else {
                    self.isPlaying = false
                }
            }
        }

        avPlayer.play()
        isPlaying = true
    }

    func togglePlayPause() {
        if isDemoSimulated {
            isPlaying.toggle()
            if isPlaying {
                startDemoTicker()
            } else {
                demoTickerTask?.cancel()
            }
            return
        }

        guard let player else { return }
        if isPlaying {
            player.pause()
            isPlaying = false
        } else {
            player.play()
            isPlaying = true
        }
    }

    func seek(to seconds: Double) {
        let clamped = max(0, min(seconds, durationSec))
        currentTimeSec = clamped
        if !isDemoSimulated, let player {
            player.seek(to: CMTime(seconds: clamped, preferredTimescale: 600))
        }
    }

    func skip(by delta: Double) {
        seek(to: currentTimeSec + delta)
    }

    /// Starts sleep countdown (e.g. 15 / 30 / 45 minutes) with gentle fade-out at the end.
    func startSleepTimer(minutes: Int, fadeOutSec: Int = 30) {
        cancelSleepTimer()
        fadeOutWindowSec = max(5, fadeOutSec)
        sleepTimerRemainingSec = minutes * 60
        isFadingOut = false
        player?.volume = 1.0

        sleepTimerTask = Task { [weak self] in
            while let self, !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                guard let remaining = self.sleepTimerRemainingSec else { break }
                let next = remaining - 1
                self.sleepTimerRemainingSec = next

                if next <= self.fadeOutWindowSec && next > 0 {
                    self.isFadingOut = true
                    let ratio = Float(next) / Float(self.fadeOutWindowSec)
                    self.player?.volume = max(0.02, ratio)
                }

                if next <= 0 {
                    self.stop(keepTimer: false)
                    break
                }
            }
        }
    }

    func cancelSleepTimer() {
        sleepTimerTask?.cancel()
        sleepTimerTask = nil
        sleepTimerRemainingSec = nil
        isFadingOut = false
        player?.volume = 1.0
    }

    func stop(keepTimer: Bool = false) {
        demoTickerTask?.cancel()
        demoTickerTask = nil

        if let observer = timeObserver, let player {
            player.removeTimeObserver(observer)
            timeObserver = nil
        }
        if let endObserver {
            NotificationCenter.default.removeObserver(endObserver)
            self.endObserver = nil
        }
        player?.pause()
        player = nil
        isPlaying = false
        if !keepTimer {
            cancelSleepTimer()
        }
    }

    private func startDemoTicker() {
        demoTickerTask?.cancel()
        demoTickerTask = Task { [weak self] in
            while let self, !Task.isCancelled, self.isPlaying {
                try? await Task.sleep(for: .seconds(1))
                if self.currentTimeSec + 1 >= self.durationSec {
                    if self.loopPlayback {
                        self.currentTimeSec = 0
                    } else {
                        self.currentTimeSec = self.durationSec
                        self.isPlaying = false
                        break
                    }
                } else {
                    self.currentTimeSec += 1
                }
            }
        }
    }
}
