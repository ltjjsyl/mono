"""Production-ready Cloud Voice Clone TTS Adapter (ElevenLabs / compatible REST API).

Activate by setting:
  MOMO_TTS_PROVIDER=elevenlabs
  MOMO_ELEVENLABS_API_KEY=<your-key>
"""

from __future__ import annotations

import httpx

from app.config import settings
from app.providers.base import (
    StorySynthesisRequest,
    SynthesizedAudioArtifact,
    VoiceCloneTTSProvider,
    VoiceDeleteRequest,
    VoiceEnrollRequest,
    VoiceModelArtifact,
    VoiceReference,
)
from app.providers.registry import register_tts_provider


@register_tts_provider("elevenlabs")
class ElevenLabsVoiceCloneProvider(VoiceCloneTTSProvider):
    provider_name = "elevenlabs"
    supports_async_enrollment = False

    def is_available(self) -> bool:
        return bool(settings.elevenlabs_api_key.strip())

    def _headers(self) -> dict[str, str]:
        if not settings.elevenlabs_api_key:
            raise RuntimeError("MOMO_ELEVENLABS_API_KEY is not configured")
        return {"xi-api-key": settings.elevenlabs_api_key}

    async def enroll_voice(self, req: VoiceEnrollRequest) -> VoiceModelArtifact:
        url = f"{settings.elevenlabs_base_url.rstrip('/')}/voices/add"
        async with httpx.AsyncClient(timeout=60.0) as client:
            with req.sample_audio_file.open("rb") as f:
                resp = await client.post(
                    url,
                    headers=self._headers(),
                    data={
                        "name": f"momo-{req.display_name}-{req.voice_id[:8]}",
                        "description": "Family-authorized private voice clone for Momo bedtime stories",
                    },
                    files={"files": (req.sample_audio_file.name, f, "audio/wav")},
                )
            resp.raise_for_status()
            remote_voice_id = resp.json()["voice_id"]

        preview_artifact = await self.synthesize_story(
            StorySynthesisRequest(
                story_id=f"preview_{req.voice_id}",
                text=f"宝贝你好呀，这是{req.display_name}的声音试听。今晚我会陪着你听一个温柔的好故事。",
                voice=VoiceReference(
                    voice_id=req.voice_id,
                    provider_name=self.provider_name,
                    provider_voice_id=remote_voice_id,
                    role=req.role,
                    display_name=req.display_name,
                ),
                output_dir=req.output_dir,
            )
        )
        return VoiceModelArtifact(
            provider_name=self.provider_name,
            provider_voice_id=remote_voice_id,
            preview_audio_relpath=preview_artifact.audio_relpath,
            status="ready",
            metadata={"model_id": "eleven_multilingual_v2"},
        )

    async def synthesize_story(self, req: StorySynthesisRequest) -> SynthesizedAudioArtifact:
        target_voice = req.voice.provider_voice_id or "21m00Tcm4TlvDq8ikWAM"
        url = f"{settings.elevenlabs_base_url.rstrip('/')}/text-to-speech/{target_voice}"
        async with httpx.AsyncClient(timeout=90.0) as client:
            resp = await client.post(
                url,
                headers={**self._headers(), "Accept": "audio/mpeg", "Content-Type": "application/json"},
                json={
                    "text": req.text,
                    "model_id": "eleven_multilingual_v2",
                    "voice_settings": {
                        "stability": 0.68,
                        "similarity_boost": 0.80,
                        "speed": req.speed,
                    },
                },
            )
            resp.raise_for_status()
            audio_bytes = resp.content

        sub_dir = "voice_previews" if req.story_id.startswith("preview_") else "stories"
        target_dir = req.output_dir / sub_dir
        target_dir.mkdir(parents=True, exist_ok=True)
        filename = f"{req.story_id}.mp3" if req.story_id.startswith("preview_") else f"story_{req.story_id}.mp3"
        (target_dir / filename).write_bytes(audio_bytes)
        est_duration = max(15, int(len(req.text) / 4.2))
        return SynthesizedAudioArtifact(
            audio_relpath=f"{sub_dir}/{filename}",
            duration_sec=est_duration,
            metadata={"provider": self.provider_name},
        )

    async def delete_voice(self, req: VoiceDeleteRequest) -> None:
        if not req.provider_voice_id:
            return
        url = f"{settings.elevenlabs_base_url.rstrip('/')}/voices/{req.provider_voice_id}"
        async with httpx.AsyncClient(timeout=30.0) as client:
            resp = await client.delete(url, headers=self._headers())
            if resp.status_code not in (200, 204, 404):
                resp.raise_for_status()
