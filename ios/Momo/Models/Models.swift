import Foundation

// MARK: - Auth & Guardian

struct Guardian: Codable, Identifiable, Equatable {
    let id: String
    let email: String
    let displayName: String
    let hasActiveConsent: Bool
    let consentVersion: String?
    let createdAt: String

    enum CodingKeys: String, CodingKey {
        case id, email
        case displayName = "display_name"
        case hasActiveConsent = "has_active_consent"
        case consentVersion = "consent_version"
        case createdAt = "created_at"
    }
}

struct AuthTokenResponse: Codable {
    let accessToken: String
    let tokenType: String
    let guardian: Guardian

    enum CodingKeys: String, CodingKey {
        case accessToken = "access_token"
        case tokenType = "token_type"
        case guardian
    }
}

struct ParentGateVerifyResponse: Codable {
    let verified: Bool
    let parentGateToken: String
    let expiresInSec: Int

    enum CodingKeys: String, CodingKey {
        case verified
        case parentGateToken = "parent_gate_token"
        case expiresInSec = "expires_in_sec"
    }
}

// MARK: - Child Profile

struct ChildProfile: Codable, Identifiable, Equatable {
    let id: String
    var nickname: String
    var ageGroup: String
    var avatarKey: String
    var interests: [String]
    var bedtimeTarget: String

    enum CodingKeys: String, CodingKey {
        case id, nickname, interests
        case ageGroup = "age_group"
        case avatarKey = "avatar_key"
        case bedtimeTarget = "bedtime_target"
    }
}

// MARK: - Parent Voice Cloning & Authorization

enum VoiceStatus: String, Codable {
    case unrecorded
    case recording
    case processing
    case ready
    case paused
    case revoked

    var displayLabel: String {
        switch self {
        case .unrecorded: return "未录制"
        case .recording: return "需重录"
        case .processing: return "待授权/处理中"
        case .ready: return "已授权可用"
        case .paused: return "已暂停使用"
        case .revoked: return "已撤销删除"
        }
    }
}

struct VoiceAuditLog: Codable, Identifiable, Equatable {
    let id: String
    let action: String
    let actor: String
    let detail: String
    let createdAt: String

    enum CodingKeys: String, CodingKey {
        case id, action, actor, detail
        case createdAt = "created_at"
    }
}

struct VoiceProfile: Codable, Identifiable, Equatable {
    let id: String
    let role: String
    let displayName: String
    let speakerName: String
    let avatarKey: String
    var status: VoiceStatus
    var sampleDurationSec: Double?
    var qualityScore: Double?
    var qualityFeedback: String?
    var previewAudioURL: String?
    var providerName: String
    var consentGranted: Bool
    var consentPurpose: String
    var authorizedAt: String?
    var revokedAt: String?
    var auditLogs: [VoiceAuditLog]

    enum CodingKeys: String, CodingKey {
        case id, role, status
        case displayName = "display_name"
        case speakerName = "speaker_name"
        case avatarKey = "avatar_key"
        case sampleDurationSec = "sample_duration_sec"
        case qualityScore = "quality_score"
        case qualityFeedback = "quality_feedback"
        case previewAudioURL = "preview_audio_url"
        case providerName = "provider_name"
        case consentGranted = "consent_granted"
        case consentPurpose = "consent_purpose"
        case authorizedAt = "authorized_at"
        case revokedAt = "revoked_at"
        case auditLogs = "audit_logs"
    }
}

struct VoiceQualityResult: Codable, Equatable {
    let passed: Bool
    let durationSec: Double
    let rmsDb: Double
    let silenceRatio: Double
    let score: Double
    let feedback: String

    enum CodingKeys: String, CodingKey {
        case passed, score, feedback
        case durationSec = "duration_sec"
        case rmsDb = "rms_db"
        case silenceRatio = "silence_ratio"
    }
}

struct VoiceUploadResponse: Codable {
    let quality: VoiceQualityResult
    let voice: VoiceProfile
}

// MARK: - Stories & Pipeline

struct Story: Codable, Identifiable, Equatable {
    let id: String
    let title: String
    let subtitle: String
    let category: String
    let ageGroup: String
    let coverKey: String
    let contentText: String
    let narratorLabel: String
    let isParentVoiceSynthesized: Bool
    let aiDisclosureNote: String
    let voiceProfileId: String?
    let audioURL: String
    let durationSec: Int
    var isFavorite: Bool
    var lastPositionSec: Int
    var playCount: Int
    var lastPlayedAt: String?

    enum CodingKeys: String, CodingKey {
        case id, title, subtitle, category
        case ageGroup = "age_group"
        case coverKey = "cover_key"
        case contentText = "content_text"
        case narratorLabel = "narrator_label"
        case isParentVoiceSynthesized = "is_parent_voice_synthesized"
        case aiDisclosureNote = "ai_disclosure_note"
        case voiceProfileId = "voice_profile_id"
        case audioURL = "audio_url"
        case durationSec = "duration_sec"
        case isFavorite = "is_favorite"
        case lastPositionSec = "last_position_sec"
        case playCount = "play_count"
        case lastPlayedAt = "last_played_at"
    }
}

struct StoryJob: Codable, Identifiable {
    let id: String
    let status: String
    let progressPercent: Int
    let stageMessage: String
    let storyId: String?
    let story: Story?
    let errorMessage: String?

    enum CodingKeys: String, CodingKey {
        case id, status, story
        case progressPercent = "progress_percent"
        case stageMessage = "stage_message"
        case storyId = "story_id"
        case errorMessage = "error_message"
    }
}

// MARK: - Sleep / Bedtime Space

struct SleepTrack: Codable, Identifiable, Equatable {
    let id: String
    let title: String
    let subtitle: String
    let trackType: String
    let iconKey: String
    let audioURL: String
    let durationSec: Int

    enum CodingKeys: String, CodingKey {
        case id, title, subtitle
        case trackType = "track_type"
        case iconKey = "icon_key"
        case audioURL = "audio_url"
        case durationSec = "duration_sec"
    }
}

// MARK: - Parental Controls & Usage

struct ParentalControlSettings: Codable, Equatable {
    var dailyLimitMinutes: Int
    var allowedStartTime: String
    var allowedEndTime: String
    var allowedThemes: [String]
    var blockedKeywords: [String]
    var requireParentGate: Bool
    var visualTheme: String
    var bedtimeFadeOutSec: Int

    enum CodingKeys: String, CodingKey {
        case dailyLimitMinutes = "daily_limit_minutes"
        case allowedStartTime = "allowed_start_time"
        case allowedEndTime = "allowed_end_time"
        case allowedThemes = "allowed_themes"
        case blockedKeywords = "blocked_keywords"
        case requireParentGate = "require_parent_gate"
        case visualTheme = "visual_theme"
        case bedtimeFadeOutSec = "bedtime_fade_out_sec"
    }

    static let `default` = ParentalControlSettings(
        dailyLimitMinutes: 60,
        allowedStartTime: "07:00",
        allowedEndTime: "21:30",
        allowedThemes: ["恐龙", "太空", "森林", "海洋", "睡前", "成长", "认知", "冒险"],
        blockedKeywords: [],
        requireParentGate: true,
        visualTheme: "starry_night",
        bedtimeFadeOutSec: 30
    )
}

struct UsageStatus: Codable, Equatable {
    let date: String
    let usedMinutesToday: Double
    let dailyLimitMinutes: Int
    let remainingMinutes: Double
    let isLimitReached: Bool
    let isWithinAllowedHours: Bool
    let allowedWindow: String
    let canPlay: Bool
    let blockReason: String?

    enum CodingKeys: String, CodingKey {
        case date
        case usedMinutesToday = "used_minutes_today"
        case dailyLimitMinutes = "daily_limit_minutes"
        case remainingMinutes = "remaining_minutes"
        case isLimitReached = "is_limit_reached"
        case isWithinAllowedHours = "is_within_allowed_hours"
        case allowedWindow = "allowed_window"
        case canPlay = "can_play"
        case blockReason = "block_reason"
    }
}

// MARK: - Built-in Offline Demo Fixtures

enum DemoFixtures {
    static let guardian = Guardian(
        id: "demo-guardian",
        email: "demo@momo.family",
        displayName: "小宇妈妈",
        hasActiveConsent: true,
        consentVersion: "2026.1-P0",
        createdAt: "2026-12-11T12:00:00Z"
    )

    static let child = ChildProfile(
        id: "demo-child",
        nickname: "宝贝",
        ageGroup: "3-4",
        avatarKey: "star_kid",
        interests: ["恐龙", "太空", "森林"],
        bedtimeTarget: "20:30"
    )

    static let voices: [VoiceProfile] = [
        VoiceProfile(
            id: "demo-dad",
            role: "dad",
            displayName: "爸爸的声音",
            speakerName: "爸爸",
            avatarKey: "dad_avatar",
            status: .ready,
            sampleDurationSec: 18.5,
            qualityScore: 94.0,
            qualityFeedback: "音质清晰温暖，已通过授权建模",
            previewAudioURL: nil,
            providerName: "mock",
            consentGranted: true,
            consentPurpose: "仅限本家庭账户内为孩子合成适龄故事与晚安留言音频",
            authorizedAt: "2026-12-11T12:05:00Z",
            revokedAt: nil,
            auditLogs: [
                VoiceAuditLog(
                    id: "log-1",
                    action: "authorized",
                    actor: "爸爸",
                    detail: "完成本人明确授权并启用声音模型",
                    createdAt: "2026-12-11T12:05:00Z"
                )
            ]
        ),
        VoiceProfile(
            id: "demo-mom",
            role: "mom",
            displayName: "妈妈的声音",
            speakerName: "妈妈",
            avatarKey: "mom_avatar",
            status: .ready,
            sampleDurationSec: 21.0,
            qualityScore: 96.5,
            qualityFeedback: "音质极佳，已通过授权建模",
            previewAudioURL: nil,
            providerName: "mock",
            consentGranted: true,
            consentPurpose: "仅限本家庭账户内为孩子合成适龄故事与晚安留言音频",
            authorizedAt: "2026-12-11T12:10:00Z",
            revokedAt: nil,
            auditLogs: []
        )
    ]

    static let stories: [Story] = [
        Story(
            id: "demo-story-1",
            title: "恐龙大冒险",
            subtitle: "和小勇士一起探索温暖的恐龙山谷",
            category: "恐龙",
            ageGroup: "3-4",
            coverKey: "dino_adventure",
            contentText: "在远古温暖的绿色山谷里，住着一只爱笑的小绿龙多米。今晚，爸爸的声音陪伴宝贝一起走进露珠花园。\n\n多米轻轻走过苔藓小路，帮迷路的小萤火虫点亮回家的路。月亮爬上山坡，大家互道晚安，甜甜入梦。",
            narratorLabel: "爸爸的声音故事（AI 合成）",
            isParentVoiceSynthesized: true,
            aiDisclosureNote: "本故事由已授权的「爸爸的声音」声音模型合成，非实时真人通话",
            voiceProfileId: "demo-dad",
            audioURL: "",
            durationSec: 540,
            isFavorite: true,
            lastPositionSec: 192,
            playCount: 3,
            lastPlayedAt: "2026-12-11T12:30:00Z"
        ),
        Story(
            id: "demo-story-2",
            title: "太空奇遇记",
            subtitle: "乘坐棉花糖飞船拜访月亮姐姐",
            category: "太空",
            ageGroup: "3-4",
            coverKey: "space_journey",
            contentText: "夜空像一条深蓝色的丝绒毯子，上面洒满了闪闪发光的小星星。棉花糖小飞船稳稳飘向弯弯的月亮，月亮姐姐递来温热的星光牛奶，祝宝贝晚安好梦。",
            narratorLabel: "妈妈的声音故事（AI 合成）",
            isParentVoiceSynthesized: true,
            aiDisclosureNote: "本故事由已授权的「妈妈的声音」声音模型合成，非实时真人通话",
            voiceProfileId: "demo-mom",
            audioURL: "",
            durationSec: 480,
            isFavorite: false,
            lastPositionSec: 0,
            playCount: 1,
            lastPlayedAt: nil
        ),
        Story(
            id: "demo-story-3",
            title: "森林小伙伴",
            subtitle: "小松鼠和小熊互相分享松果的温暖故事",
            category: "森林",
            ageGroup: "2-3",
            coverKey: "forest_friends",
            contentText: "清晨的森林洒满金色阳光。小松鼠把最甜的大松果分给小熊，小熊送给它一朵香喷喷的小野花。原来和朋友一起分享，快乐会变成两倍大。",
            narratorLabel: "Momo 故事屋（AI 讲述）",
            isParentVoiceSynthesized: false,
            aiDisclosureNote: "本故事由 Momo 故事屋 AI 讲述",
            voiceProfileId: nil,
            audioURL: "",
            durationSec: 420,
            isFavorite: false,
            lastPositionSec: 0,
            playCount: 0,
            lastPlayedAt: nil
        ),
        Story(
            id: "demo-story-4",
            title: "月亮枕头的晚安歌",
            subtitle: "把一天的快乐折成星星放进枕边",
            category: "睡前",
            ageGroup: "2-3",
            coverKey: "bedtime_cloud",
            contentText: "天黑啦，小星星们换上了软软的睡衣。弯弯的月亮像蓬松的枕头，温柔的呼吸声陪伴宝贝安心入睡。",
            narratorLabel: "妈妈的声音故事（AI 合成）",
            isParentVoiceSynthesized: true,
            aiDisclosureNote: "本故事由已授权的「妈妈的声音」声音模型合成，非实时真人通话",
            voiceProfileId: "demo-mom",
            audioURL: "",
            durationSec: 360,
            isFavorite: true,
            lastPositionSec: 0,
            playCount: 2,
            lastPlayedAt: nil
        )
    ]

    static let sleepTracks: [SleepTrack] = [
        SleepTrack(
            id: "sleep-bedtime-whisper",
            title: "妈妈的晚安故事",
            subtitle: "5-10 分钟 · 轻柔入睡引导",
            trackType: "bedtime_story",
            iconKey: "moon_story",
            audioURL: "",
            durationSec: 480
        ),
        SleepTrack(
            id: "sleep-lullaby-stars",
            title: "原创摇篮曲",
            subtitle: "10 分钟 · 八音盒轻柔旋律",
            trackType: "lullaby",
            iconKey: "music_note",
            audioURL: "",
            durationSec: 600
        ),
        SleepTrack(
            id: "sleep-whitenoise-ocean",
            title: "白噪音 · 海浪声",
            subtitle: "舒缓海浪 · 帮助安定情绪",
            trackType: "white_noise",
            iconKey: "ocean_wave",
            audioURL: "",
            durationSec: 900
        ),
        SleepTrack(
            id: "sleep-ambient-starry",
            title: "星空音乐",
            subtitle: "低刺激柔光助眠氛围音",
            trackType: "ambient_music",
            iconKey: "sparkle_stars",
            audioURL: "",
            durationSec: 900
        )
    ]
}
