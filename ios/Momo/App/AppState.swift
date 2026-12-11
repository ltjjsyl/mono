import Foundation
import SwiftUI

/// Global application coordinator holding guardian auth, active child profile,
/// voice models, story catalog, bedtime tracks, parental controls, and active visual theme (A/B/C).
@MainActor
final class AppState: ObservableObject {
    @Published var isDemoMode: Bool = false
    @Published var isAuthenticated: Bool = false
    @Published var isLoading: Bool = false
    @Published var errorBanner: String?

    @Published var serverURL: String {
        didSet {
            UserDefaults.standard.set(serverURL, forKey: "momo_server_url")
            api.baseURLString = serverURL
        }
    }

    @Published var guardian: Guardian?
    @Published var children: [ChildProfile] = []
    @Published var activeChild: ChildProfile?
    @Published var voices: [VoiceProfile] = []
    @Published var stories: [Story] = []
    @Published var sleepTracks: [SleepTrack] = []
    @Published var controls: ParentalControlSettings = .default
    @Published var usageStatus: UsageStatus?

    @Published var visualTheme: MomoVisualTheme = .starryNight {
        didSet {
            UserDefaults.standard.set(visualTheme.rawValue, forKey: "momo_visual_theme")
            controls.visualTheme = visualTheme.rawValue
        }
    }

    @Published var isParentGateUnlocked: Bool = false
    @Published var parentGateUnlockedAt: Date?

    let api: APIClient
    let audioPlayer = AudioPlayerService()

    private let tokenKey = "momo_guardian_jwt"

    init() {
        let savedURL = UserDefaults.standard.string(forKey: "momo_server_url") ?? "http://127.0.0.1:8000"
        self.serverURL = savedURL
        self.api = APIClient(baseURLString: savedURL)

        if let savedTheme = UserDefaults.standard.string(forKey: "momo_visual_theme"),
           let parsed = MomoVisualTheme(rawValue: savedTheme) {
            self.visualTheme = parsed
        }

        if let savedToken = KeychainService.load(forKey: tokenKey) {
            self.api.accessToken = savedToken
            Task { await restoreSession() }
        }
    }

    var readyParentVoices: [VoiceProfile] {
        voices.filter { $0.status == .ready && $0.consentGranted }
    }

    var recentStories: [Story] {
        let played = stories.filter { $0.lastPlayedAt != nil }
        return played.isEmpty ? Array(stories.prefix(2)) : played
    }

    // MARK: - Auth & Onboarding

    func restoreSession() async {
        isLoading = true
        defer { isLoading = false }
        do {
            guardian = try await api.fetchMe()
            isAuthenticated = true
            isDemoMode = false
            await refreshAllData()
        } catch {
            KeychainService.delete(forKey: tokenKey)
            api.accessToken = nil
            isAuthenticated = false
        }
    }

    func registerGuardian(
        email: String,
        displayName: String,
        password: String,
        parentPin: String,
        childNickname: String,
        ageGroup: String,
        interests: [String]
    ) async -> Bool {
        isLoading = true
        errorBanner = nil
        defer { isLoading = false }
        do {
            let auth = try await api.register(
                email: email,
                displayName: displayName,
                password: password,
                parentPin: parentPin
            )
            KeychainService.save(auth.accessToken, forKey: tokenKey)
            api.accessToken = auth.accessToken
            guardian = auth.guardian
            isDemoMode = false

            let createdChild = try await api.createChild(
                nickname: childNickname,
                ageGroup: ageGroup,
                interests: interests,
                bedtimeTarget: "20:30"
            )
            children = [createdChild]
            activeChild = createdChild
            isAuthenticated = true
            await refreshAllData()
            return true
        } catch {
            errorBanner = error.localizedDescription
            return false
        }
    }

    func loginGuardian(email: String, password: String) async -> Bool {
        isLoading = true
        errorBanner = nil
        defer { isLoading = false }
        do {
            let auth = try await api.login(email: email, password: password)
            KeychainService.save(auth.accessToken, forKey: tokenKey)
            api.accessToken = auth.accessToken
            guardian = auth.guardian
            isDemoMode = false
            isAuthenticated = true
            await refreshAllData()
            return true
        } catch {
            errorBanner = error.localizedDescription
            return false
        }
    }

    /// Enables instant local demo mode when testing UI/themes before starting the FastAPI server.
    func enterOfflineDemoMode(childNickname: String, ageGroup: String, interests: [String]) {
        isDemoMode = true
        isAuthenticated = true
        guardian = DemoFixtures.guardian
        var child = DemoFixtures.child
        if !childNickname.trimmingCharacters(in: .whitespaces).isEmpty {
            child.nickname = childNickname
        }
        child.ageGroup = ageGroup
        if !interests.isEmpty {
            child.interests = interests
        }
        children = [child]
        activeChild = child
        voices = DemoFixtures.voices
        stories = DemoFixtures.stories
        sleepTracks = DemoFixtures.sleepTracks
        controls = .default
        controls.visualTheme = visualTheme.rawValue
        usageStatus = UsageStatus(
            date: "2026-12-11",
            usedMinutesToday: 12,
            dailyLimitMinutes: 60,
            remainingMinutes: 48,
            isLimitReached: false,
            isWithinAllowedHours: true,
            allowedWindow: "07:00-21:30",
            canPlay: true,
            blockReason: nil
        )
    }

    func logout() {
        audioPlayer.stop()
        KeychainService.delete(forKey: tokenKey)
        api.accessToken = nil
        api.parentGateToken = nil
        isAuthenticated = false
        isDemoMode = false
        isParentGateUnlocked = false
        guardian = nil
        children = []
        activeChild = nil
        voices = []
        stories = []
    }

    // MARK: - Data Sync

    func refreshAllData() async {
        guard !isDemoMode else { return }
        do {
            async let cTask = api.fetchChildren()
            async let vTask = api.fetchVoices()
            async let sTask = api.fetchStories()
            async let slTask = api.fetchSleepTracks()
            async let pTask = api.fetchParentalControls()
            async let uTask = api.fetchTodayUsage(localHHMM: currentLocalHHMM())

            let (fetchedChildren, fetchedVoices, fetchedStories, fetchedSleep, fetchedControls, fetchedUsage) =
                try await (cTask, vTask, sTask, slTask, pTask, uTask)

            children = fetchedChildren
            if activeChild == nil || !fetchedChildren.contains(where: { $0.id == activeChild?.id }) {
                activeChild = fetchedChildren.first
            }
            voices = fetchedVoices
            stories = fetchedStories
            sleepTracks = fetchedSleep
            controls = fetchedControls
            usageStatus = fetchedUsage

            if let serverTheme = MomoVisualTheme(rawValue: fetchedControls.visualTheme) {
                visualTheme = serverTheme
            }
        } catch {
            errorBanner = error.localizedDescription
        }
    }

    // MARK: - Parental Gate

    func unlockParentGate(pin: String) async -> Bool {
        if isDemoMode {
            // In demo mode accept default 1234 or any 4-digit PIN
            if pin.count >= 4 {
                isParentGateUnlocked = true
                parentGateUnlockedAt = Date()
                return true
            }
            return false
        }
        do {
            let res = try await api.verifyParentGate(pin: pin)
            api.parentGateToken = res.parentGateToken
            isParentGateUnlocked = true
            parentGateUnlockedAt = Date()
            return true
        } catch {
            errorBanner = error.localizedDescription
            return false
        }
    }

    func unlockParentGate(challengeA: Int, challengeB: Int, answer: Int) async -> Bool {
        if isDemoMode {
            let ok = (challengeA * challengeB) == answer
            if ok {
                isParentGateUnlocked = true
                parentGateUnlockedAt = Date()
            }
            return ok
        }
        do {
            let res = try await api.verifyParentGate(challengeA: challengeA, challengeB: challengeB, answer: answer)
            api.parentGateToken = res.parentGateToken
            isParentGateUnlocked = true
            parentGateUnlockedAt = Date()
            return true
        } catch {
            errorBanner = error.localizedDescription
            return false
        }
    }

    func lockParentGate() {
        isParentGateUnlocked = false
        api.parentGateToken = nil
    }

    // MARK: - Story Actions

    func generateStory(theme: String, customPrompt: String, voiceId: String?, onStageUpdate: @escaping (StoryJob) -> Void) async -> Story? {
        if isDemoMode {
            let stages = [
                ("validating", 20, "正在校验输入与适龄主题约束..."),
                ("generating_story", 45, "正在为宝贝创作专属适龄故事..."),
                ("safety_check", 68, "正在进行儿童内容安全审核..."),
                ("synthesizing_audio", 88, "正在合成温暖的声音故事音频..."),
                ("completed", 100, "专属故事已准备就绪！")
            ]
            for (st, pct, msg) in stages {
                onStageUpdate(StoryJob(id: "demo-job", status: st, progressPercent: pct, stageMessage: msg, storyId: nil, story: nil, errorMessage: nil))
                try? await Task.sleep(for: .milliseconds(320))
            }
            let selectedVoice = voices.first(where: { $0.id == voiceId })
            let newStory = Story(
                id: "demo-gen-\(UUID().uuidString.prefix(6))",
                title: "\(activeChild?.nickname ?? "宝贝")的\(theme)奇遇",
                subtitle: customPrompt.isEmpty ? "专属定制的温暖故事" : customPrompt,
                category: theme,
                ageGroup: activeChild?.ageGroup ?? "3-4",
                coverKey: coverKeyForTheme(theme),
                contentText: "夜色温柔降临，\(selectedVoice?.displayName ?? "Momo 故事屋")轻轻讲起关于「\(theme)」的新故事。\n\n\(customPrompt.isEmpty ? "小伙伴们在星光下互相帮助，收获了满满的勇气和温暖。" : "故事里的小朋友实现了‘\(customPrompt)’的小心愿。")\n\n月亮升上天空，晚安呀，亲爱的\(activeChild?.nickname ?? "宝贝")。",
                narratorLabel: selectedVoice != nil ? "\(selectedVoice!.displayName)故事（AI 合成）" : "Momo 故事屋（AI 讲述）",
                isParentVoiceSynthesized: selectedVoice != nil,
                aiDisclosureNote: selectedVoice != nil ? "本故事由已授权的「\(selectedVoice!.displayName)」声音模型合成，非实时真人通话" : "本故事由 Momo 故事屋 AI 讲述",
                voiceProfileId: selectedVoice?.id,
                audioURL: "",
                durationSec: 360,
                isFavorite: false,
                lastPositionSec: 0,
                playCount: 0,
                lastPlayedAt: nil
            )
            stories.insert(newStory, at: 0)
            return newStory
        }

        do {
            var job = try await api.generateStory(
                childId: activeChild?.id,
                voiceProfileId: voiceId,
                theme: theme,
                customPrompt: customPrompt,
                ageGroup: activeChild?.ageGroup ?? "3-4"
            )
            onStageUpdate(job)

            for _ in 0..<25 {
                if job.status == "completed" || job.status == "failed" { break }
                try? await Task.sleep(for: .milliseconds(400))
                job = try await api.fetchStoryJob(jobId: job.id)
                onStageUpdate(job)
            }
            if let created = job.story {
                stories.insert(created, at: 0)
                return created
            } else if let err = job.errorMessage {
                errorBanner = err
            }
        } catch {
            errorBanner = error.localizedDescription
        }
        return nil
    }

    func toggleFavorite(_ story: Story) async {
        if isDemoMode {
            if let idx = stories.firstIndex(where: { $0.id == story.id }) {
                stories[idx].isFavorite.toggle()
            }
            return
        }
        do {
            let updated = try await api.toggleFavorite(storyId: story.id)
            if let idx = stories.firstIndex(where: { $0.id == story.id }) {
                stories[idx] = updated
            }
        } catch {
            errorBanner = error.localizedDescription
        }
    }

    func recordPlayback(story: Story, positionSec: Int, deltaSec: Int, completed: Bool = false) async {
        if isDemoMode { return }
        _ = try? await api.updateStoryProgress(storyId: story.id, positionSec: positionSec, deltaSec: deltaSec, completed: completed)
        usageStatus = try? await api.fetchTodayUsage(localHHMM: currentLocalHHMM())
    }

    // MARK: - Parental Controls & Privacy

    func saveParentalControls(_ newSettings: ParentalControlSettings) async {
        controls = newSettings
        if let theme = MomoVisualTheme(rawValue: newSettings.visualTheme) {
            visualTheme = theme
        }
        guard !isDemoMode else { return }
        do {
            controls = try await api.updateParentalControls(newSettings)
            usageStatus = try await api.fetchTodayUsage(localHHMM: currentLocalHHMM())
        } catch {
            errorBanner = error.localizedDescription
        }
    }

    func selectVisualTheme(_ theme: MomoVisualTheme) {
        visualTheme = theme
        var updated = controls
        updated.visualTheme = theme.rawValue
        controls = updated
        if !isDemoMode && isParentGateUnlocked {
            Task { await saveParentalControls(updated) }
        }
    }

    func exportDataJSON() async -> String {
        if isDemoMode {
            return "{\n  \"mode\": \"offline_demo\",\n  \"child\": \"\(activeChild?.nickname ?? "宝贝")\",\n  \"voices_count\": \(voices.count),\n  \"stories_count\": \(stories.count)\n}"
        }
        return (try? await api.exportPrivacyDataJSON()) ?? "{}"
    }

    func deleteAllFamilyData() async -> Bool {
        if isDemoMode {
            logout()
            return true
        }
        do {
            try await api.deleteAllData()
            logout()
            return true
        } catch {
            errorBanner = error.localizedDescription
            return false
        }
    }

    private func currentLocalHHMM() -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        return formatter.string(from: Date())
    }

    private func coverKeyForTheme(_ theme: String) -> String {
        switch theme {
        case "恐龙": return "dino_adventure"
        case "太空": return "space_journey"
        case "森林": return "forest_friends"
        case "海洋": return "ocean_whale"
        case "成长": return "growing_sprout"
        case "认知": return "discovery_garden"
        default: return "bedtime_cloud"
        }
    }
}
