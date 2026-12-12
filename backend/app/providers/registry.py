"""Plugin-style provider registry supporting:
- Decorator registration (`@register_tts_provider("name")`)
- Per-voice provider routing (`get_tts_provider("elevenlabs")` vs `get_tts_provider("local_http")`)
- Zero-edit external adapter loading via `MOMO_CUSTOM_PROVIDER_MODULES`
"""

from __future__ import annotations

import importlib
import logging
from collections.abc import Callable

from app.config import settings
from app.providers.base import LLMProvider, VoiceCloneTTSProvider

logger = logging.getLogger(__name__)

_LLM_FACTORIES: dict[str, Callable[[], LLMProvider]] = {}
_TTS_FACTORIES: dict[str, Callable[[], VoiceCloneTTSProvider]] = {}
_BUILTIN_LOADED = False


def register_llm_provider(name: str):
    key = name.strip().lower()

    def decorator(factory: Callable[[], LLMProvider]):
        _LLM_FACTORIES[key] = factory
        return factory

    return decorator


def register_tts_provider(name: str):
    key = name.strip().lower()

    def decorator(factory: Callable[[], VoiceCloneTTSProvider]):
        _TTS_FACTORIES[key] = factory
        return factory

    return decorator


def ensure_providers_loaded() -> None:
    global _BUILTIN_LOADED
    if not _BUILTIN_LOADED:
        # Import built-in adapters so their decorators register cleanly
        from app.providers import elevenlabs_tts, local_http_tts, mock_providers, openai_llm  # noqa: F401

        _BUILTIN_LOADED = True

    # Load any user-supplied adapter modules without modifying core codebase
    if settings.custom_provider_modules.strip():
        for mod_name in settings.custom_provider_modules.split(","):
            mod_name = mod_name.strip()
            if mod_name:
                try:
                    importlib.import_module(mod_name)
                except Exception as exc:
                    logger.warning("Failed to import custom provider module %s: %s", mod_name, exc)


def list_registered_llm_providers() -> list[str]:
    ensure_providers_loaded()
    return sorted(_LLM_FACTORIES.keys())


def list_registered_tts_providers() -> list[str]:
    ensure_providers_loaded()
    return sorted(_TTS_FACTORIES.keys())


def get_llm_provider(provider_name: str | None = None) -> LLMProvider:
    ensure_providers_loaded()
    requested = (provider_name or settings.llm_provider).strip().lower()
    factory = _LLM_FACTORIES.get(requested)
    if factory is not None:
        instance = factory()
        if requested != "openai" or bool(settings.openai_api_key):
            return instance
    return _LLM_FACTORIES["mock"]()


def get_tts_provider(
    provider_name: str | None = None,
    *,
    allow_fallback_to_mock: bool = True,
) -> VoiceCloneTTSProvider:
    """Resolve a VoiceCloneTTSProvider by explicit name (e.g. `voice.provider_name`) or active config."""
    ensure_providers_loaded()
    requested = (provider_name or settings.tts_provider).strip().lower()
    factory = _TTS_FACTORIES.get(requested)
    if factory is not None:
        instance = factory()
        if instance.is_available():
            return instance
        if not allow_fallback_to_mock:
            raise RuntimeError(f"语音克隆适配器 '{requested}' 尚未完成运行配置（缺少密钥或服务地址）")
        logger.warning("TTS provider '%s' is not available; falling back to mock.", requested)
    elif not allow_fallback_to_mock:
        raise ValueError(f"未注册的语音克隆适配器: '{requested}'，已注册列表: {list_registered_tts_providers()}")

    return _TTS_FACTORIES["mock"]()
