"""Local / Self-Hosted Voice Cloning HTTP Adapter (`local_http`).

Designed to connect directly to locally deployed open-source voice cloning engines
with zero cloud audio uploads (100% private on-premise / LAN inference):
- CosyVoice2 FastAPI server (`/inference_zero_shot`)
- Fish Speech / F5-TTS / GPT-SoVITS / IndexTTS local HTTP services

Supports two modes via `MOMO_LOCAL_TTS_MODE`:
1. `zero_shot` (default): caches the authorized reference audio + transcript locally under
   `local_voices/<voice_id>/` during `enroll_voice`, and passes `prompt_wav` + `prompt_text`
   + `tts_text` + `speed` to the local inference endpoint during `synthesize_story`.
2. `enrolled`: uploads the sample once to `MOMO_LOCAL_TTS_ENROLL_PATH` to build a local
   speaker embedding (`voice_id`), and synthesizes by `voice_id` thereafter.
"""

from __future__ import annotations

import shutil
import wave
from pathlib import Path

import httpx

from app.config import settings
from app.providers.base import (
    StorySynthesisRequest,
    SynthesizedAudioArtifact,
    VoiceCloneTTSProvider,
    VoiceDeleteRequest,
    VoiceEnrollRequest,
    VoiceModelArtifact,
)
from app.providers.registry import register_tts_provider


def _detect_audio_duration_sec(audio_path: Path, fallback_text: str) -> int:
    try:
        with wave.open(str(audio_path), "rb") as wf:
            frames = wf.getnframes()
            rate = max(1, wf.getframerate())
            return max(1, int(round(frames / float(rate))))
    except Exception:
        return max(5, int(len(fallback_text) / 4.0))


@register_tts_provider("local_http")
class LocalHTTPVoiceCloneProvider(VoiceCloneTTSProvider):
    provider_name = "local_http"
    supports_async_enrollment = False

    def __init__(self, *, transport: httpx.AsyncBaseTransport | None = None) -> None:
        # Optional httpx transport allows deterministic unit tests without starting a socket server
        self._transport = transport

    def is_available(self) -> bool:
        return bool(settings.local_tts_base_url.strip())

    def _headers(self) -> dict[str, str]:
        if settings.local_tts_api_key:
            return {"Authorization": f"Bearer {settings.local_tts_api_key}"}
        return {}

    def _client(self) -> httpx.AsyncClient:
        return httpx.AsyncClient(
            base_url=settings.local_tts_base_url.rstrip("/"),
            headers=self._headers(),
            timeout=settings.local_tts_timeout_sec,
            transport=self._transport,
        )

    async def enroll_voice(self, req: VoiceEnrollRequest) -> VoiceModelArtifact:
        mode = settings.local_tts_mode.strip().lower()
        local_voice_dir = req.output_dir / "local_voices" / req.voice_id
        local_voice_dir.mkdir(parents=True, exist_ok=True)

        # Keep an isolated reference copy for local zero-shot inference
        ref_ext = req.sample_audio_file.suffix or ".wav"
        cached_ref = local_voice_dir / f"reference{ref_ext}"
        shutil.copy2(req.sample_audio_file, cached_ref)
        ref_relpath = str(cached_ref.relative_to(req.output_dir))

        metadata: dict = {
            "mode": mode,
            "local_dir_relpath": f"local_voices/{req.voice_id}",
            "reference_audio_relpath": ref_relpath,
            "reference_transcript": req.sample_transcript,
        }

        if mode == "enrolled":
            async with self._client() as client:
                with cached_ref.open("rb") as f:
                    resp = await client.post(
                        settings.local_tts_enroll_path,
                        data={
                            "voice_id": req.voice_id,
                            "display_name": req.display_name,
                            "prompt_text": req.sample_transcript,
                        },
                        files={"prompt_wav": (cached_ref.name, f, "audio/wav")},
                    )
                resp.raise_for_status()
                body = resp.json() if resp.headers.get("content-type", "").startswith("application/json") else {}
                provider_voice_id = str(body.get("voice_id") or f"local-{req.voice_id[:8]}")
        else:
            provider_voice_id = f"local-zeroshot-{req.voice_id[:8]}"

        # Generate a warm preview sample immediately through the same unified synthesis path
        preview_text = f"宝贝你好呀，这是{req.display_name}的声音试听。今晚我会陪着你听一个温暖的好故事。"
        from app.providers.base import VoiceReference

        preview_artifact = await self.synthesize_story(
            StorySynthesisRequest(
                story_id=f"preview_{req.voice_id}",
                text=preview_text,
                voice=VoiceReference(
                    voice_id=req.voice_id,
                    provider_name=self.provider_name,
                    provider_voice_id=provider_voice_id,
                    role=req.role,
                    display_name=req.display_name,
                    sample_audio_file=cached_ref,
                    sample_transcript=req.sample_transcript,
                    metadata=metadata,
                ),
                output_dir=req.output_dir,
                speed=0.95,
                style="warm_preview",
            )
        )

        return VoiceModelArtifact(
            provider_name=self.provider_name,
            provider_voice_id=provider_voice_id,
            preview_audio_relpath=preview_artifact.audio_relpath,
            status="ready",
            metadata=metadata,
        )

    async def synthesize_story(self, req: StorySynthesisRequest) -> SynthesizedAudioArtifact:
        mode = str(req.voice.metadata.get("mode") or settings.local_tts_mode).strip().lower()
        ref_file = req.voice.sample_audio_file
        if ref_file is None and req.voice.metadata.get("reference_audio_relpath"):
            ref_file = req.output_dir / req.voice.metadata["reference_audio_relpath"]

        transcript = req.voice.sample_transcript or str(req.voice.metadata.get("reference_transcript") or "")

        async with self._client() as client:
            if mode == "zero_shot" and ref_file is not None and ref_file.exists():
                with ref_file.open("rb") as f:
                    resp = await client.post(
                        settings.local_tts_synth_path,
                        data={
                            "tts_text": req.text,
                            "prompt_text": transcript,
                            "speed": str(req.speed),
                            "style": req.style,
                            "voice_id": req.voice.provider_voice_id or "",
                        },
                        files={"prompt_wav": (ref_file.name, f, "audio/wav")},
                    )
            else:
                resp = await client.post(
                    settings.local_tts_synth_path,
                    json={
                        "tts_text": req.text,
                        "voice_id": req.voice.provider_voice_id or "default",
                        "speed": req.speed,
                        "style": req.style,
                        "output_format": req.output_format,
                    },
                )
            resp.raise_for_status()
            audio_bytes = resp.content
            content_type = resp.headers.get("content-type", "audio/wav").lower()

        ext = ".mp3" if "mpeg" in content_type or "mp3" in content_type else ".wav"
        sub_dir = "voice_previews" if req.story_id.startswith("preview_") else "stories"
        target_dir = req.output_dir / sub_dir
        target_dir.mkdir(parents=True, exist_ok=True)
        filename = f"{req.story_id}{ext}" if req.story_id.startswith("preview_") else f"story_{req.story_id}{ext}"
        dest = target_dir / filename
        dest.write_bytes(audio_bytes)

        duration = _detect_audio_duration_sec(dest, req.text)
        return SynthesizedAudioArtifact(
            audio_relpath=f"{sub_dir}/{filename}",
            duration_sec=duration,
            metadata={"provider": self.provider_name, "mode": mode},
        )

    async def delete_voice(self, req: VoiceDeleteRequest) -> None:
        # Remove local cached reference audio / embeddings directory
        local_dir_rel = req.metadata.get("local_dir_relpath")
        if local_dir_rel:
            target = settings.storage_path / str(local_dir_rel)
            if target.exists() and target.is_dir():
                shutil.rmtree(target, ignore_errors=True)

        # Notify local enrolled server if running in enrolled mode
        mode = str(req.metadata.get("mode") or settings.local_tts_mode).strip().lower()
        if mode == "enrolled" and req.provider_voice_id:
            delete_path = settings.local_tts_delete_path.format(voice_id=req.provider_voice_id)
            async with self._client() as client:
                resp = await client.delete(delete_path)
                if resp.status_code not in (200, 204, 404):
                    resp.raise_for_status()
