# Momo · AI 家庭语音陪伴 App（P0 MVP）

面向 2～5 岁儿童及家长的 AI 家庭语音陪伴产品（iOS SwiftUI 客户端 + Python FastAPI 后端）。严格按照《Momo 需求方案》**P0 范围**落地，完整实现：

- **监护人注册与明确同意**（儿童隐私最小化、AI 身份透明、Keychain 凭据存储）
- **孩子档案管理**（昵称、2～5 岁年龄段、兴趣主题、入睡目标时间）
- **父母声音录制、音质检测、本人授权与撤销删除**（家长门禁保护 + 完整状态机 + 审计日志）
- **AI 专属故事生成与安全流水线**（输入校验 → 年龄/主题约束 → LLM 生成 → 安全审核 → TTS 合成 → 音频质检 → 缓存播放）
- **故事播放与哄睡空间**（AVFoundation 后台播放、父母声音 AI 合成明确标注、15/30/45 分钟睡眠定时与音量平滑渐弱）
- **家长控制与隐私数据管理**（家长门禁 PIN/算术验证、每日时长与可用时段守卫、屏蔽词、JSON 数据导出、一键彻底删除）
- **内置 A / B / C 三套视觉主题实时切换**（A 梦幻星空 / B 温暖绘本 / C 3D 萌宠 + 并排对比预览页）

---

## 目录结构

```text
mono/
├── backend/                  # Python FastAPI 后端服务（支持 SQLite 零配置 & PostgreSQL）
│   ├── app/
│   │   ├── main.py           # FastAPI 入口、种子故事/白噪音初始化、静态音频流
│   │   ├── models.py         # SQLAlchemy ORM 实体模型
│   │   ├── security.py       # PBKDF2-SHA256 哈希、JWT 与家长门禁短期令牌
│   │   ├── providers/        # 可插拔 AI Provider（Mock / OpenAI 兼容 LLM / ElevenLabs TTS）
│   │   ├── services/         # 纯 Python 音频合成/音质检测、儿童安全审核、故事流水线
│   │   └── routers/          # auth / children / voices / stories / sleep / parental
│   ├── tests/test_p0_e2e.py  # P0 全链路自动化测试
│   └── docker-compose.yml    # PostgreSQL + FastAPI 一键部署配置
├── ios/                      # 原生 iOS SwiftUI 客户端（iOS 17+，零第三方 SPM 依赖）
│   ├── Momo.xcodeproj/       # macOS Xcode 直接双击打开编译
│   ├── project.yml           # XcodeGen 工程描述文件
│   └── Momo/                 # App / Theme(A,B,C) / Models / Services / Views
└── docs/
    └── architecture.md       # 需求拆解、技术架构、API 契约与合规设计说明
```

---

## 快速启动

### 1. 启动 Python FastAPI 后端（开箱即用，无需 API Key）

```bash
cd backend
pip install -r requirements.txt
uvicorn app.main:app --reload --host 0.0.0.0 --port 8000
```

启动后自动：
1. 初始化本地 SQLite 数据库（`backend/data/momo.db`）。
2. 生成内置 6 个适龄示例故事与 5 个真实可播放的哄睡 WAV 音频（摇篮曲、海浪白噪音、细雨白噪音、星空轻音乐）。
3. 暴露 OpenAPI 交互文档：`http://127.0.0.1:8000/docs`。

运行 P0 全链路自动化测试：

```bash
cd backend
python3 -m pytest -v
```

### 2. 在 macOS Xcode 中编译运行 iOS 客户端

1. 用 Xcode 15+ 打开 `ios/Momo.xcodeproj`（或运行 `cd ios && xcodegen generate`）。
2. 选择任意 iPhone 模拟器（iOS 17+），按 `Cmd + R` 运行。
3. **联调模式**：默认连接 `http://127.0.0.1:8000`（真机调试可在登录页底部点击修改为局域网 IP）。
4. **离线演示模式**：如暂未启动后端，可直接点击欢迎页的「**暂不连后端 · 立即离线演示体验**」按钮，立刻体验全部 P0 界面及 A/B/C 三套主题切换。

---

## 切换云端或本地语音克隆 / 大模型（零业务改动）

复制 `backend/.env.example` 为 `backend/.env`，即可通过统一中间层（`VoiceCloneService` + 插件式注册表）无缝切换：

```env
# 1) 切换真实 LLM（兼容 OpenAI / DeepSeek / 通义千问等）
MOMO_LLM_PROVIDER=openai
MOMO_OPENAI_API_KEY=sk-xxxx
MOMO_OPENAI_BASE_URL=https://api.openai.com/v1
MOMO_OPENAI_MODEL=gpt-4o-mini

# 2A) 切换云端声音克隆（如 ElevenLabs）
MOMO_TTS_PROVIDER=elevenlabs
MOMO_ELEVENLABS_API_KEY=your-key

# 2B) 或切换为本地自部署零样本模型（CosyVoice2 / Fish Speech / F5-TTS / GPT-SoVITS）
MOMO_TTS_PROVIDER=local_http
MOMO_LOCAL_TTS_BASE_URL=http://127.0.0.1:9880
MOMO_LOCAL_TTS_MODE=zero_shot
MOMO_LOCAL_TTS_SYNTH_PATH=/inference_zero_shot

# 2C) 或加载自定义第三方适配器（无需修改项目核心代码）
MOMO_CUSTOM_PROVIDER_MODULES=my_adapters.doubao_tts
MOMO_TTS_PROVIDER=doubao
```

> 说明：每个已录制的声音都会记录自身的 `provider_name` 与扩展元数据 `provider_metadata_json`，切换全局 `MOMO_TTS_PROVIDER` 后，旧声音的合成、异步状态轮询与撤销删除仍会自动路由到原适配器，不互相冲突。
