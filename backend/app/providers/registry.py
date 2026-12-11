from __future__ import annotations

from app.config import settings
from app.providers.base import LLMProvider, VoiceCloneTTSProvider
from app.providers.elevenlabs_tts import ElevenLabsVoiceCloneProvider
from app.providers.mock_providers import MockLLMProvider, MockVoiceCloneTTSProvider
from app.providers.openai_llm import OpenAILLMProvider


def get_llm_provider() -> LLMProvider:
    if settings.llm_provider.lower() == "openai" and settings.openai_api_key:
        return OpenAILLMProvider()
    return MockLLMProvider()


def get_tts_provider() -> VoiceCloneTTSProvider:
    if settings.tts_provider.lower() == "elevenlabs" and settings.elevenlabs_api_key:
        return ElevenLabsVoiceCloneProvider()
    return MockVoiceCloneTTSProvider()
