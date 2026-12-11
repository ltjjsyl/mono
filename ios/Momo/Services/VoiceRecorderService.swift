import AVFoundation
import Foundation

/// Records 16kHz 16-bit mono PCM WAV samples for parent voice enrollment with live meter levels.
@MainActor
final class VoiceRecorderService: NSObject, ObservableObject {
    @Published var isRecording: Bool = false
    @Published var elapsedSec: Double = 0
    @Published var normalizedPower: Double = 0.0
    @Published var lastRecordedURL: URL?
    @Published var permissionDenied: Bool = false
    @Published var errorMessage: String?

    private var recorder: AVAudioRecorder?
    private var meterTask: Task<Void, Never>?

    func startRecording() async {
        errorMessage = nil
        let granted = await AVAudioApplication.requestRecordPermission()
        guard granted else {
            permissionDenied = true
            errorMessage = "请在 iOS 设置中允许 Momo 访问麦克风，以录制家长授权声音。"
            return
        }

        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker])
            try session.setActive(true)

            let fileURL = FileManager.default.temporaryDirectory
                .appendingPathComponent("momo_voice_\(UUID().uuidString).wav")

            let settings: [String: Any] = [
                AVFormatIDKey: Int(kAudioFormatLinearPCM),
                AVSampleRateKey: 16000.0,
                AVNumberOfChannelsKey: 1,
                AVLinearPCMBitDepthKey: 16,
                AVLinearPCMIsFloatKey: false,
                AVLinearPCMIsBigEndianKey: false
            ]

            let avRecorder = try AVAudioRecorder(url: fileURL, settings: settings)
            avRecorder.isMeteringEnabled = true
            avRecorder.record()

            self.recorder = avRecorder
            self.lastRecordedURL = fileURL
            self.elapsedSec = 0
            self.isRecording = true
            startMetering()
        } catch {
            errorMessage = "启动录音失败：\(error.localizedDescription)"
        }
    }

    func stopRecording() {
        meterTask?.cancel()
        meterTask = nil
        recorder?.stop()
        recorder = nil
        isRecording = false
        normalizedPower = 0
    }

    func discardRecording() {
        stopRecording()
        if let url = lastRecordedURL {
            try? FileManager.default.removeItem(at: url)
            lastRecordedURL = nil
        }
        elapsedSec = 0
    }

    private func startMetering() {
        meterTask?.cancel()
        meterTask = Task { [weak self] in
            while let self, !Task.isCancelled, self.isRecording {
                try? await Task.sleep(for: .milliseconds(120))
                guard let recorder = self.recorder else { break }
                recorder.updateMeters()
                self.elapsedSec = recorder.currentTime
                let db = recorder.averagePower(forChannel: 0) // -160...0
                let normalized = max(0.05, min(1.0, Double((db + 55.0) / 55.0)))
                self.normalizedPower = normalized
            }
        }
    }
}
