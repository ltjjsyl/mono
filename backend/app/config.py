from pathlib import Path
from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    model_config = SettingsConfigDict(
        env_prefix="MOMO_",
        env_file=".env",
        env_file_encoding="utf-8",
        extra="ignore",
    )

    env: str = "development"
    secret_key: str = "momo-dev-secret-key-please-override-in-production-2026"
    access_token_expire_minutes: int = 60 * 24 * 7  # 7 days

    database_url: str = "sqlite:///./data/momo.db"
    storage_dir: str = "./data/media"
    base_url: str = "http://127.0.0.1:8000"

    # AI Provider selection: "mock" | "openai" | custom registered name
    llm_provider: str = "mock"
    openai_api_key: str = ""
    openai_base_url: str = "https://api.openai.com/v1"
    openai_model: str = "gpt-4o-mini"

    # Voice Clone / TTS Provider selection: "mock" | "elevenlabs" | "local_http" | custom registered name
    tts_provider: str = "mock"
    elevenlabs_api_key: str = ""
    elevenlabs_base_url: str = "https://api.elevenlabs.io/v1"

    # Local self-hosted zero-shot / enrolled TTS HTTP server (CosyVoice2 / Fish Speech / F5-TTS / GPT-SoVITS)
    local_tts_base_url: str = "http://127.0.0.1:9880"
    local_tts_mode: str = "zero_shot"  # "zero_shot" | "enrolled"
    local_tts_synth_path: str = "/inference_zero_shot"
    local_tts_enroll_path: str = "/voices/enroll"
    local_tts_delete_path: str = "/voices/{voice_id}"
    local_tts_api_key: str = ""
    local_tts_timeout_sec: float = 120.0

    # Optional comma-separated Python modules containing third-party/custom provider adapters
    # e.g. "custom_adapters.doubao_tts,custom_adapters.cosyvoice_local"
    custom_provider_modules: str = ""

    consent_version: str = "2026.1-P0"

    @property
    def storage_path(self) -> Path:
        path = Path(self.storage_dir).resolve()
        path.mkdir(parents=True, exist_ok=True)
        return path


settings = Settings()
