"""Unified Voice Cloning Middleware (`VoiceCloneService`).

Sits between business routers/pipelines (`voices.py`, `pipeline.py`, `parental.py`) and
pluggable `VoiceCloneTTSProvider` adapters so that:
1. Business logic NEVER imports or branches on specific cloud vendors or local models.
2. Each `VoiceProfile` remembers its `provider_name` and extensible `provider_metadata_json`,
   so switching global `MOMO_TTS_PROVIDER` does not break historical voices during synthesis,
   status polling, or privacy revocation.
3. Local zero-shot models automatically receive `sample_audio_file` + `sample_transcript`,
   while cloud stateful APIs receive `provider_voice_id`, through the same `VoiceReference`.
"""

from __future__ import annotations

import json
import logging
from pathlib import Path
from typing import Any

from app.config import settings
from app.models import VoiceProfile
from app.providers.base import (
    StorySynthesisRequest,
    SynthesizedAudioArtifact,
    VoiceDeleteRequest,
    VoiceEnrollmentStatus,
    VoiceEnrollRequest,
    VoiceModelArtifact,
    VoiceReference,
)
from app.providers.registry import get_tts_provider

logger = logging.getLogger(__name__)

DEFAULT_GUIDED_TRANSCRIPT = (
    "宝贝，晚上好呀。今天小星星亮起来啦，盖好软软的小被子，听我给你讲一个温暖的故事吧。"
)


def parse_provider_metadata(raw_json: str | None) -> dict[str, Any]:
    if not raw_json:
        return {}
    try:
        parsed = json.loads(raw_json)
        return parsed if isinstance(parsed, dict) else {}
    except Exception:
        return {}


def dump_provider_metadata(data: dict[str, Any] | None) -> str:
    return json.dumps(data or {}, ensure_ascii=False)


class VoiceCloneService:
    """Facade isolating all voice cloning operations behind the unified adapter layer."""

    async def enroll(
        self,
        *,
        voice: VoiceProfile,
        sample_abs: Path,
        provider_override: str | None = None,
    ) -> VoiceModelArtifact:
        provider = get_tts_provider(provider_override)
        req = VoiceEnrollRequest(
            voice_id=voice.id,
            display_name=voice.display_name,
            role=voice.role,
            sample_audio_file=sample_abs,
            sample_transcript=voice.sample_transcript or DEFAULT_GUIDED_TRANSCRIPT,
            output_dir=settings.storage_path,
        )
        return await provider.enroll_voice(req)

    async def refresh_enrollment_status(self, *, voice: VoiceProfile) -> VoiceEnrollmentStatus:
        """Polls async-training cloud providers; sync/local providers immediately return ready."""
        if not voice.provider_voice_id:
            return VoiceEnrollmentStatus(status="processing", detail="尚未完成声音提交")

        provider = get_tts_provider(voice.provider_name)
        meta = parse_provider_metadata(voice.provider_metadata_json)
        return await provider.check_enrollment_status(
            provider_voice_id=voice.provider_voice_id,
            metadata=meta,
        )

    async def synthesize_for_story(
        self,
        *,
        story_id: str,
        text: str,
        voice: VoiceProfile | None,
        speed: float = 0.92,
        style: str = "gentle_bedtime",
    ) -> SynthesizedAudioArtifact:
        """Synthesizes story narration routing automatically to the voice's own provider."""
        if voice is not None:
            provider = get_tts_provider(voice.provider_name)
            meta = parse_provider_metadata(voice.provider_metadata_json)
            sample_abs = (
                settings.storage_path / voice.sample_audio_path
                if voice.sample_audio_path
                else None
            )
            voice_ref = VoiceReference(
                voice_id=voice.id,
                provider_name=voice.provider_name,
                provider_voice_id=voice.provider_voice_id,
                role=voice.role,
                display_name=voice.display_name,
                sample_audio_file=sample_abs,
                sample_transcript=voice.sample_transcript or DEFAULT_GUIDED_TRANSCRIPT,
                metadata=meta,
            )
        else:
            provider = get_tts_provider(None)
            voice_ref = VoiceReference(
                voice_id=None,
                provider_name=provider.provider_name,
                provider_voice_id=None,
                role="default",
                display_name="Momo 故事屋",
            )

        req = StorySynthesisRequest(
            story_id=story_id,
            text=text,
            voice=voice_ref,
            output_dir=settings.storage_path,
            speed=speed,
            style=style,
        )
        return await provider.synthesize_story(req)

    async def cleanup_voice_artifacts(self, *, voice: VoiceProfile) -> None:
        """Routes deletion to the voice's originating provider and removes local audio files."""
        meta = parse_provider_metadata(voice.provider_metadata_json)
        try:
            provider = get_tts_provider(voice.provider_name)
            await provider.delete_voice(
                VoiceDeleteRequest(
                    voice_id=voice.id,
                    provider_voice_id=voice.provider_voice_id,
                    metadata=meta,
                )
            )
        except Exception as exc:
            # Never block privacy revocation if a legacy remote vendor is unreachable; log & continue local wipe
            logger.warning(
                "Remote/provider voice cleanup failed for voice=%s provider=%s: %s",
                voice.id,
                voice.provider_name,
                exc,
            )

        for rel in (voice.sample_audio_path, voice.preview_audio_path):
            if rel:
                target = settings.storage_path / rel
                if target.exists() and target.is_file():
                    target.unlink(missing_ok=True)


voice_clone_service = VoiceCloneService()
