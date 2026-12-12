from __future__ import annotations

from abc import ABC, abstractmethod
from dataclasses import dataclass, field
from pathlib import Path
from typing import Any, Literal


@dataclass
class GeneratedStoryDraft:
    title: str
    subtitle: str
    category: str
    cover_key: str
    content_text: str


@dataclass
class VoiceEnrollRequest:
    """Unified enrollment input supporting both stateful cloud APIs and local zero-shot models."""

    voice_id: str
    display_name: str
    role: str
    sample_audio_file: Path
    sample_transcript: str
    output_dir: Path
    extra: dict[str, Any] = field(default_factory=dict)


@dataclass
class VoiceModelArtifact:
    """Unified result returned by enroll_voice.

    Supports both instant-ready models (`status="ready"`) and async cloud training (`status="processing"`).
    """

    provider_name: str
    provider_voice_id: str
    preview_audio_relpath: str | None = None
    status: Literal["ready", "processing"] = "ready"
    metadata: dict[str, Any] = field(default_factory=dict)


@dataclass
class VoiceEnrollmentStatus:
    """Status snapshot for asynchronous cloud voice training providers."""

    status: Literal["processing", "ready", "failed"]
    preview_audio_relpath: str | None = None
    detail: str = ""
    metadata: dict[str, Any] = field(default_factory=dict)


@dataclass
class VoiceReference:
    """Provider-agnostic voice descriptor passed at synthesis time.

    Carries BOTH cloud identifiers (`provider_voice_id`) AND local reference assets
    (`sample_audio_file`, `sample_transcript`) so swapping between cloud APIs and
    local zero-shot engines requires zero changes in business logic.
    """

    voice_id: str | None = None
    provider_name: str = "mock"
    provider_voice_id: str | None = None
    role: str = "default"
    display_name: str = "Momo 故事屋"
    sample_audio_file: Path | None = None
    sample_transcript: str = ""
    metadata: dict[str, Any] = field(default_factory=dict)


@dataclass
class StorySynthesisRequest:
    story_id: str
    text: str
    voice: VoiceReference
    output_dir: Path
    speed: float = 0.92  # Gentle bedtime storytelling pacing
    style: str = "gentle_bedtime"
    output_format: str = "wav"
    extra: dict[str, Any] = field(default_factory=dict)


@dataclass
class VoiceDeleteRequest:
    voice_id: str
    provider_voice_id: str | None
    metadata: dict[str, Any] = field(default_factory=dict)


@dataclass
class SynthesizedAudioArtifact:
    audio_relpath: str
    duration_sec: int
    metadata: dict[str, Any] = field(default_factory=dict)


class LLMProvider(ABC):
    """Abstract interface for age-appropriate children's story generation."""

    provider_name: str = "base"

    @abstractmethod
    async def generate_story(
        self,
        *,
        child_name: str,
        age_group: str,
        theme: str,
        custom_prompt: str = "",
        narrator_role: str = "Momo 故事屋",
    ) -> GeneratedStoryDraft:
        raise NotImplementedError


class VoiceCloneTTSProvider(ABC):
    """Unified Voice Cloning & TTS adapter protocol.

    To add a new cloud vendor (Volcengine/MiniMax/Aliyun/ElevenLabs) or local model
    (CosyVoice2/Fish Speech/F5-TTS/GPT-SoVITS), implement this class and register it
    via `@register_tts_provider("your_name")`.
    """

    provider_name: str = "base"
    supports_async_enrollment: bool = False

    @abstractmethod
    async def enroll_voice(self, req: VoiceEnrollRequest) -> VoiceModelArtifact:
        """Create or register a family-scoped voice representation from an authorized recording."""
        raise NotImplementedError

    @abstractmethod
    async def synthesize_story(self, req: StorySynthesisRequest) -> SynthesizedAudioArtifact:
        """Synthesize gentle storytelling audio and persist it inside `req.output_dir`."""
        raise NotImplementedError

    @abstractmethod
    async def delete_voice(self, req: VoiceDeleteRequest) -> None:
        """Revoke and permanently delete any remote model or local cached speaker artifacts."""
        raise NotImplementedError

    async def check_enrollment_status(
        self,
        *,
        provider_voice_id: str,
        metadata: dict[str, Any],
    ) -> VoiceEnrollmentStatus:
        """Optional hook for providers whose voice training finishes asynchronously."""
        return VoiceEnrollmentStatus(status="ready", detail="同步建模已就绪", metadata=metadata)

    def is_available(self) -> bool:
        """Return False if required API keys or runtime prerequisites are missing."""
        return True
