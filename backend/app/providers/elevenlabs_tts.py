"""Production-ready Voice Clone TTS Provider adapter (ElevenLabs / compatible REST API).

Activate by setting:
  MOMO_TTS_PROVIDER=elevenlabs
  MOMO_ELEVENLABS_API_KEY=<your-key>
  MOMO_ELEVENLABS_BASE_URL=https://api.elevenlabs.io/v1

Note: Can be trivially subclassed or adapted for Volcengine (豆包语音复刻), MiniMax Audio,
or self-hosted CosyVoice2 by overriding `enroll_voice`, `synthesize_story`, and `delete_voice`.
"""

from __future__ import annotations

from pathlib import Path

import httpx

from app.config import settings
from app.providers.base import SynthesizedAudioArtifact, VoiceCloneTTSProvider, VoiceModelArtifact


class ElevenLabsVoiceCloneProvider(VoiceCloneTTSProvider):
    provider_name = "elevenlabs"

    def _headers(self) -> dict[str, str]:
        if not settings.elevenlabs_api_key:
            raise RuntimeError("MOMO_ELEVENLABS_API_KEY is not configured")
        return {"xi-api-key": settings.elevenlabs_api_key}

    async def enroll_voice(
        self,
        *,
        voice_id: str,
        display_name: str,
        sample_audio_file: Path,
        output_dir: Path,
    ) -> VoiceModelArtifact:
        url = f"{settings.elevenlabs_base_url.rstrip('/')}/voices/add"
        async with httpx.AsyncClient(timeout=60.0) as client:
            with sample_audio_file.open("rb") as f:
                resp = await client.post(
                    url,
                    headers=self._headers(),
                    data={
                        "name": f"momo-{display_name}-{voice_id[:8]}",
                        "description": "Family-authorized private voice clone for Momo bedtime stories",
                    },
                    files={"files": (sample_audio_file.name, f, "audio/wav")},
                )
            resp.raise_for_status()
            remote_voice_id = resp.json()["voice_id"]

        preview_artifact = await self.synthesize_story(
            story_id=f"preview_{voice_id}",
            text=f"宝贝你好呀，这是{display_name}的声音试听。今晚我会陪着你听一个温柔的好故事。",
            provider_voice_id=remote_voice_id,
            role="family",
            output_dir=output_dir,
        )
        return VoiceModelArtifact(
            provider_name=self.provider_name,
            provider_voice_id=remote_voice_id,
            preview_audio_relpath=preview_artifact.audio_relpath,
        )

    async def synthesize_story(
        self,
        *,
        story_id: str,
        text: str,
        provider_voice_id: str | None,
        role: str,
        output_dir: Path,
    ) -> SynthesizedAudioArtifact:
        target_voice = provider_voice_id or "21m00Tcm4TlvDq8ikWAM"  # fallback default voice
        url = f"{settings.elevenlabs_base_url.rstrip('/')}/text-to-speech/{target_voice}"
        async with httpx.AsyncClient(timeout=90.0) as client:
            resp = await client.post(
                url,
                headers={**self._headers(), "Accept": "audio/mpeg", "Content-Type": "application/json"},
                json={
                    "text": text,
                    "model_id": "eleven_multilingual_v2",
                    "voice_settings": {"stability": 0.65, "similarity_boost": 0.8},
                },
            )
            resp.raise_for_status()
            audio_bytes = resp.content

        stories_dir = output_dir / "stories"
        stories_dir.mkdir(parents=True, exist_ok=True)
        filename = f"story_{story_id}.mp3"
        (stories_dir / filename).write_bytes(audio_bytes)
        # Approximate Chinese narration duration (~4.2 chars/sec)
        est_duration = max(15, int(len(text) / 4.2))
        return SynthesizedAudioArtifact(
            audio_relpath=f"stories/{filename}",
            duration_sec=est_duration,
        )

    async def delete_voice(self, *, provider_voice_id: str) -> None:
        url = f"{settings.elevenlabs_base_url.rstrip('/')}/voices/{provider_voice_id}"
        async with httpx.AsyncClient(timeout=30.0) as client:
            resp = await client.delete(url, headers=self._headers())
            if resp.status_code not in (200, 204, 404):
                resp.raise_for_status()
