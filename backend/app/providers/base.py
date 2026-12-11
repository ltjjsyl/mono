from __future__ import annotations

from abc import ABC, abstractmethod
from dataclasses import dataclass
from pathlib import Path


@dataclass
class GeneratedStoryDraft:
    title: str
    subtitle: str
    category: str
    cover_key: str
    content_text: str


@dataclass
class VoiceModelArtifact:
    provider_name: str
    provider_voice_id: str
    preview_audio_relpath: str


@dataclass
class SynthesizedAudioArtifact:
    audio_relpath: str
    duration_sec: int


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
    """Abstract interface for authorized parent voice cloning and story speech synthesis."""

    provider_name: str = "base"

    @abstractmethod
    async def enroll_voice(
        self,
        *,
        voice_id: str,
        display_name: str,
        sample_audio_file: Path,
        output_dir: Path,
    ) -> VoiceModelArtifact:
        """Create a family-scoped voice model from a verified & authorized recording."""
        raise NotImplementedError

    @abstractmethod
    async def synthesize_story(
        self,
        *,
        story_id: str,
        text: str,
        provider_voice_id: str | None,
        role: str,
        output_dir: Path,
    ) -> SynthesizedAudioArtifact:
        """Synthesize gentle storytelling audio and persist it to output_dir."""
        raise NotImplementedError

    @abstractmethod
    async def delete_voice(self, *, provider_voice_id: str) -> None:
        """Revoke and permanently delete the remote voice model if applicable."""
        raise NotImplementedError
