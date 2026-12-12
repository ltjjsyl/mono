# Momo P0 架构与实现设计说明

## 1. 需求范围与裁剪决策（严格 P0）

| 模块 | P0 状态 | 实现位置 |
|---|---|---|
| 监护人注册、登录与隐私/AI 透明同意 | 已实现 | `backend/app/routers/auth.py`, `ios/Momo/Views/Onboarding/OnboardingView.swift` |
| 孩子档案（昵称、2-5 岁年龄段、兴趣主题） | 已实现 | `backend/app/routers/children.py`, `ParentCenterView.swift` |
| 家长验证门禁（PIN 码 + 成人算术题 + 15 分钟短期令牌） | 已实现 | `POST /api/v1/auth/parent-gate/verify`, `ParentGateView.swift` |
| 父母声音录制、音质检测、本人授权、试听、暂停、撤销删除 | 已实现 | `backend/app/routers/voices.py`, `VoiceManagementView.swift`, `VoiceRecorderService.swift` |
| AI 故事生成与儿童安全审核流水线 | 已实现 | `backend/app/services/pipeline.py`, `safety.py`, `StoryLibraryView.swift` |
| 故事播放（清晰标注父母合成声音、后台播放、±15s、定时） | 已实现 | `StoryPlayerView.swift`, `AudioPlayerService.swift` |
| 哄睡空间（夜间护眼、摇篮曲/白噪音、15/30/45 分定时 + 30 秒渐弱） | 已实现 | `backend/app/routers/sleep.py`, `BedtimeSpaceView.swift` |
| 家长时长/时段控制、自定义屏蔽词、JSON 导出、一键彻底删除 | 已实现 | `backend/app/routers/parental.py`, `ParentCenterView.swift` |
| A/B/C 三套视觉主题实时切换与并排对比 | 已实现 | `AppTheme.swift`, `ThemeComponents.swift`, `ThemeShowcaseView.swift` |
| 受限 AI 语音互动聊天 / 家庭照片生故事 | P1 预留（本期未纳入） | — |

---

## 2. 声音克隆状态机与合规防线

```text
[unrecorded] --(家长门禁 + 上传录音)--> 音质检测
    ├── 未通过(时长<3s 或 静音/音量过低) --> [recording] (提示重录)
    └── 通过 --> [processing] --(声音本人明确授权勾选)--> [ready]
                                                          │   ▲
                                                (暂停) ───┘   └─── (恢复)
                                                          ▼
                                                      [paused]
                                                          │
                              (任意已录制状态撤销) ─────────┴──▶ [revoked] (物理删除音频 + 销毁远程模型)
```

安全与隐私防线：
1. **双令牌机制**：普通 `Authorization: Bearer <jwt>` 用于儿童日常收听；所有声音模型写入/授权/撤销、家长控制修改、数据导出及账号删除必须额外携带 15 分钟有效的 `X-Parent-Gate-Token`。
2. **AI 身份透明**：服务端为所有合成故事写入 `is_parent_voice_synthesized` 与 `ai_disclosure_note`（明确标注「非实时真人通话」），客户端在播放页与故事列表显著展示。
3. **音频与数据彻底清除**：`POST /api/v1/voices/{id}/revoke` 和 `DELETE /api/v1/parental/privacy/delete-all` 会同步调用外部 TTS Provider 的 `delete_voice` 并 `unlink` 本地音频文件。

---

## 3. 故事生成内容流水线

`POST /api/v1/stories/generate` → 返回 `202 Accepted` 及 `job_id` → 后台异步执行：
1. `validating`：校验主题是否在家长白名单内，拦截全局敏感词与家长自定义屏蔽词。
2. `generating_story`：调用 `LLMProvider.generate_story()`（Mock 或 OpenAI 兼容模型）。
3. `safety_check`：对生成标题和正文二次儿童安全复核（拦截恐怖、暴力、诱导保密、索取隐私等）。
4. `synthesizing_audio`：调用 `VoiceCloneTTSProvider.synthesize_story()` 按选定父母声音或默认声音合成音频。
5. `quality_check`：校验生成音频文件完整性并缓存，更新任务为 `completed`。

---

## 4. 语音克隆统一中间层与插件式适配架构

为了确保未来**替换云端厂商（火山引擎豆包 / MiniMax / 阿里云 / ElevenLabs）或切换为本地开源推理（CosyVoice2 / Fish Speech / F5-TTS / GPT-SoVITS）**时，上层业务路由、故事流水线和 iOS 客户端均无需修改，后端实现了两层解耦：

```text
[voices.py / pipeline.py / parental.py]  (业务层：不感知任何具体厂商或本地模型)
                  │
                  ▼
     [VoiceCloneService 中间层]          (app/services/voice_clone_service.py)
       • 统一组装 VoiceEnrollRequest / StorySynthesisRequest
       • 同时携带云端 provider_voice_id 与本地参考音频 sample_audio_file + sample_transcript
       • 按 VoiceProfile.provider_name 路由历史声音（切换全局配置不影响旧声音合成与撤销）
       • 统一封装 provider_metadata_json 与异步训练状态轮询 (GET /voices/{id}/status)
                  │
                  ▼
     [Plugin Provider Registry]          (app/providers/registry.py)
       • @register_tts_provider("name") 装饰器注册
       • 支持 MOMO_CUSTOM_PROVIDER_MODULES 动态加载外部适配模块（零改动接入）
                  │
       ┌──────────┼───────────────┬────────────────────┐
       ▼          ▼               ▼                    ▼
    [mock]   [elevenlabs]   [local_http]        [自定义适配器...]
  内置 WAV   云端 REST API   本地零样本/私有HTTP   如 doubao / minimax / cosyvoice
```

### 新增一个云端或本地适配器只需 2 步（零核心代码修改）
1. 新建任意 Python 模块，继承 `VoiceCloneTTSProvider` 并加上 `@register_tts_provider("doubao")`（实现 `enroll_voice`、`synthesize_story`、`delete_voice`，异步训练厂商额外覆写 `check_enrollment_status`）。
2. 在 `.env` 中配置：
   ```env
   MOMO_CUSTOM_PROVIDER_MODULES=my_adapters.doubao_tts
   MOMO_TTS_PROVIDER=doubao
   ```
   若使用本地部署的 CosyVoice2 / Fish Speech / F5-TTS / GPT-SoVITS HTTP 服务，无需写代码，直接设置 `MOMO_TTS_PROVIDER=local_http` 与 `MOMO_LOCAL_TTS_BASE_URL` 即可切换。

---

## 5. 三套视觉主题 Design Tokens

- **方向 A · 梦幻星空（默认推荐）**：深蓝/薰衣草紫夜空 (`#1B2057 -> #463F88`) + 暖星光金 (`#F9C74F`)，主视觉贴合原型图，睡前过渡自然。
- **方向 B · 温暖绘本**：奶油白/暖杏底色 (`#FDF6EC -> #EEF2E6`) + 鼠尾草绿 (`#7A9D7E`)，适合日常绘本阅读感。
- **方向 C · 3D 萌宠**：柔和薰衣草粉紫 (`#EEF2FF -> #FFF1F5`) + 圆润立体卡片阴影，低闪烁控制视觉刺激。
- **强制夜间护眼**：无论当前选择哪套主题，进入「哄睡空间」均自动锁定为低亮度深色夜空模式。
