import Foundation

enum APIError: LocalizedError {
    case invalidURL
    case httpError(statusCode: Int, message: String)
    case decodingError(Error)
    case networkError(Error)

    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "服务地址无效，请在设置中检查后端 URL。"
        case .httpError(_, let message):
            return message
        case .decodingError:
            return "数据解析异常，请稍后重试。"
        case .networkError:
            return "无法连接到 Momo 服务端，请确认 FastAPI 服务已启动或切换到离线演示模式。"
        }
    }
}

private struct ErrorEnvelope: Decodable {
    let detail: String?
}

final class APIClient {
    var baseURLString: String
    var accessToken: String?
    var parentGateToken: String?

    init(baseURLString: String = "http://127.0.0.1:8000") {
        self.baseURLString = baseURLString
    }

    private func makeURL(_ path: String) throws -> URL {
        let trimmedBase = baseURLString.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        guard let url = URL(string: "\(trimmedBase)\(path)") else {
            throw APIError.invalidURL
        }
        return url
    }

    private func request<T: Decodable>(
        _ path: String,
        method: String = "GET",
        body: [String: Any]? = nil,
        includeParentGate: Bool = false
    ) async throws -> T {
        let url = try makeURL(path)
        var req = URLRequest(url: url)
        req.httpMethod = method
        req.timeoutInterval = 20
        req.setValue("application/json", forHTTPHeaderField: "Accept")

        if let token = accessToken {
            req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        if includeParentGate, let gate = parentGateToken {
            req.setValue(gate, forHTTPHeaderField: "X-Parent-Gate-Token")
        }
        if let body {
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
            req.httpBody = try JSONSerialization.data(withJSONObject: body)
        }

        let (data, response): (Data, URLResponse)
        do {
            (data, response) = try await URLSession.shared.data(for: req)
        } catch {
            throw APIError.networkError(error)
        }

        guard let http = response as? HTTPURLResponse else {
            throw APIError.httpError(statusCode: 0, message: "服务端无响应")
        }
        guard (200...299).contains(http.statusCode) else {
            let detail = (try? JSONDecoder().decode(ErrorEnvelope.self, from: data))?.detail
                ?? "请求失败 (HTTP \(http.statusCode))"
            throw APIError.httpError(statusCode: http.statusCode, message: detail)
        }

        do {
            return try JSONDecoder().decode(T.self, from: data)
        } catch {
            throw APIError.decodingError(error)
        }
    }

    private func requestRawData(
        _ path: String,
        method: String = "GET",
        includeParentGate: Bool = false
    ) async throws -> Data {
        let url = try makeURL(path)
        var req = URLRequest(url: url)
        req.httpMethod = method
        if let token = accessToken {
            req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        if includeParentGate, let gate = parentGateToken {
            req.setValue(gate, forHTTPHeaderField: "X-Parent-Gate-Token")
        }
        let (data, response) = try await URLSession.shared.data(for: req)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            throw APIError.httpError(statusCode: (response as? HTTPURLResponse)?.statusCode ?? 0, message: "请求失败")
        }
        return data
    }

    // MARK: - Auth & Consent

    func register(
        email: String,
        displayName: String,
        password: String,
        parentPin: String
    ) async throws -> AuthTokenResponse {
        try await request(
            "/api/v1/auth/register",
            method: "POST",
            body: [
                "email": email,
                "display_name": displayName,
                "password": password,
                "parent_pin": parentPin,
                "accept_child_privacy": true,
                "accept_ai_disclosure": true,
                "accept_data_minimization": true
            ]
        )
    }

    func login(email: String, password: String) async throws -> AuthTokenResponse {
        try await request(
            "/api/v1/auth/login",
            method: "POST",
            body: ["email": email, "password": password]
        )
    }

    func fetchMe() async throws -> Guardian {
        try await request("/api/v1/auth/me")
    }

    func verifyParentGate(pin: String) async throws -> ParentGateVerifyResponse {
        try await request(
            "/api/v1/auth/parent-gate/verify",
            method: "POST",
            body: ["pin": pin]
        )
    }

    func verifyParentGate(challengeA: Int, challengeB: Int, answer: Int) async throws -> ParentGateVerifyResponse {
        try await request(
            "/api/v1/auth/parent-gate/verify",
            method: "POST",
            body: [
                "challenge_a": challengeA,
                "challenge_b": challengeB,
                "challenge_answer": answer
            ]
        )
    }

    // MARK: - Child Profiles

    func fetchChildren() async throws -> [ChildProfile] {
        try await request("/api/v1/children")
    }

    func createChild(nickname: String, ageGroup: String, interests: [String], bedtimeTarget: String) async throws -> ChildProfile {
        try await request(
            "/api/v1/children",
            method: "POST",
            body: [
                "nickname": nickname,
                "age_group": ageGroup,
                "avatar_key": "star_kid",
                "interests": interests,
                "bedtime_target": bedtimeTarget
            ]
        )
    }

    func updateChild(id: String, nickname: String, ageGroup: String, interests: [String], bedtimeTarget: String) async throws -> ChildProfile {
        try await request(
            "/api/v1/children/\(id)",
            method: "PATCH",
            body: [
                "nickname": nickname,
                "age_group": ageGroup,
                "interests": interests,
                "bedtime_target": bedtimeTarget
            ]
        )
    }

    // MARK: - Voice Cloning & Authorization

    func fetchVoices() async throws -> [VoiceProfile] {
        try await request("/api/v1/voices")
    }

    func createVoice(role: String, displayName: String, speakerName: String) async throws -> VoiceProfile {
        try await request(
            "/api/v1/voices",
            method: "POST",
            body: [
                "role": role,
                "display_name": displayName,
                "speaker_name": speakerName,
                "avatar_key": role == "mom" ? "mom_avatar" : "dad_avatar"
            ],
            includeParentGate: true
        )
    }

    func uploadVoiceSample(voiceId: String, fileURL: URL) async throws -> VoiceUploadResponse {
        let url = try makeURL("/api/v1/voices/\(voiceId)/upload-sample")
        let boundary = "Boundary-\(UUID().uuidString)"
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        if let token = accessToken {
            req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        if let gate = parentGateToken {
            req.setValue(gate, forHTTPHeaderField: "X-Parent-Gate-Token")
        }

        let audioData = try Data(contentsOf: fileURL)
        var body = Data()
        body.append("--\(boundary)\r\n".data(using: .utf8)!)
        body.append("Content-Disposition: form-data; name=\"file\"; filename=\"\(fileURL.lastPathComponent)\"\r\n".data(using: .utf8)!)
        body.append("Content-Type: audio/wav\r\n\r\n".data(using: .utf8)!)
        body.append(audioData)
        body.append("\r\n--\(boundary)--\r\n".data(using: .utf8)!)
        req.httpBody = body

        let (data, response) = try await URLSession.shared.data(for: req)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            let detail = (try? JSONDecoder().decode(ErrorEnvelope.self, from: data))?.detail ?? "上传录音失败"
            throw APIError.httpError(statusCode: (response as? HTTPURLResponse)?.statusCode ?? 0, message: detail)
        }
        return try JSONDecoder().decode(VoiceUploadResponse.self, from: data)
    }

    func authorizeVoice(voiceId: String) async throws -> VoiceProfile {
        try await request(
            "/api/v1/voices/\(voiceId)/authorize",
            method: "POST",
            body: [
                "speaker_confirmed_identity": true,
                "consent_granted": true,
                "consent_purpose": "仅限本家庭账户内为孩子合成适龄故事与晚安留言音频，不用于任何外部用途或公共模型训练"
            ],
            includeParentGate: true
        )
    }

    func pauseVoice(voiceId: String) async throws -> VoiceProfile {
        try await request("/api/v1/voices/\(voiceId)/pause", method: "POST", includeParentGate: true)
    }

    func resumeVoice(voiceId: String) async throws -> VoiceProfile {
        try await request("/api/v1/voices/\(voiceId)/resume", method: "POST", includeParentGate: true)
    }

    func revokeVoice(voiceId: String) async throws -> VoiceProfile {
        try await request("/api/v1/voices/\(voiceId)/revoke", method: "POST", includeParentGate: true)
    }

    // MARK: - Stories

    func fetchStories() async throws -> [Story] {
        try await request("/api/v1/stories")
    }

    func generateStory(childId: String?, voiceProfileId: String?, theme: String, customPrompt: String, ageGroup: String) async throws -> StoryJob {
        var payload: [String: Any] = [
            "theme": theme,
            "custom_prompt": customPrompt,
            "age_group": ageGroup
        ]
        if let childId { payload["child_id"] = childId }
        if let voiceProfileId { payload["voice_profile_id"] = voiceProfileId }
        return try await request("/api/v1/stories/generate", method: "POST", body: payload)
    }

    func fetchStoryJob(jobId: String) async throws -> StoryJob {
        try await request("/api/v1/stories/jobs/\(jobId)")
    }

    func toggleFavorite(storyId: String) async throws -> Story {
        try await request("/api/v1/stories/\(storyId)/favorite", method: "POST")
    }

    func updateStoryProgress(storyId: String, positionSec: Int, deltaSec: Int, completed: Bool) async throws -> Story {
        try await request(
            "/api/v1/stories/\(storyId)/progress",
            method: "POST",
            body: [
                "position_sec": positionSec,
                "listened_delta_sec": deltaSec,
                "completed": completed
            ]
        )
    }

    // MARK: - Sleep & Parental Controls

    func fetchSleepTracks() async throws -> [SleepTrack] {
        try await request("/api/v1/sleep/tracks")
    }

    func logSleepSession(childId: String?, trackId: String, durationSec: Int) async throws {
        var payload: [String: Any] = ["track_id": trackId, "duration_sec": durationSec]
        if let childId { payload["child_id"] = childId }
        let _: [String: String] = try await request("/api/v1/sleep/sessions", method: "POST", body: payload)
    }

    func fetchParentalControls() async throws -> ParentalControlSettings {
        try await request("/api/v1/parental/controls")
    }

    func updateParentalControls(_ settings: ParentalControlSettings) async throws -> ParentalControlSettings {
        try await request(
            "/api/v1/parental/controls",
            method: "PATCH",
            body: [
                "daily_limit_minutes": settings.dailyLimitMinutes,
                "allowed_start_time": settings.allowedStartTime,
                "allowed_end_time": settings.allowedEndTime,
                "allowed_themes": settings.allowedThemes,
                "blocked_keywords": settings.blockedKeywords,
                "require_parent_gate": settings.requireParentGate,
                "visual_theme": settings.visualTheme,
                "bedtime_fade_out_sec": settings.bedtimeFadeOutSec
            ],
            includeParentGate: true
        )
    }

    func fetchTodayUsage(localHHMM: String) async throws -> UsageStatus {
        try await request("/api/v1/parental/usage/today?local_time=\(localHHMM)")
    }

    func exportPrivacyDataJSON() async throws -> String {
        let data = try await requestRawData("/api/v1/parental/privacy/export", includeParentGate: true)
        return String(data: data, encoding: .utf8) ?? "{}"
    }

    func deleteAllData() async throws {
        _ = try await requestRawData("/api/v1/parental/privacy/delete-all", method: "DELETE", includeParentGate: true)
    }
}
