from __future__ import annotations

import io
import math
import struct
import wave
from pathlib import Path

import httpx
import pytest

from app.config import settings
from app.providers.base import (
    StorySynthesisRequest,
    SynthesizedAudioArtifact,
    VoiceCloneTTSProvider,
    VoiceDeleteRequest,
    VoiceEnrollmentStatus,
    VoiceEnrollRequest,
    VoiceModelArtifact,
)
from app.providers.local_http_tts import LocalHTTPVoiceCloneProvider
from app.providers.registry import register_tts_provider
from app.services.audio_generator import generate_story_bedtime_audio, generate_voice_preview_audio


def _make_wav_bytes(duration_sec: float = 5.0, amplitude: float = 0.3, sample_rate: int = 16000) -> bytes:
    buf = io.BytesIO()
    n = int(duration_sec * sample_rate)
    pcm = bytearray()
    for i in range(n):
        val = amplitude * math.sin(2 * math.pi * 220.0 * (i / sample_rate))
        pcm.extend(struct.pack("<h", int(val * 32767)))
    with wave.open(buf, "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(sample_rate)
        wf.writeframes(bytes(pcm))
    return buf.getvalue()


def test_health_exposes_registered_providers(client):
    r = client.get("/health")
    assert r.status_code == 200
    body = r.json()
    assert "mock" in body["registered_tts_providers"]
    assert "elevenlabs" in body["registered_tts_providers"]
    assert "local_http" in body["registered_tts_providers"]


@pytest.mark.anyio
async def test_local_http_zero_shot_adapter_roundtrip(tmp_path: Path):
    """Verifies LocalHTTPVoiceCloneProvider sends prompt_wav + prompt_text + speed in zero-shot mode
    and wipes cached local reference directory on delete_voice.
    """
    captured_requests: list[tuple[str, bytes]] = []
    fake_output_wav = _make_wav_bytes(duration_sec=2.0)

    def handler(request: httpx.Request) -> httpx.Response:
        captured_requests.append((str(request.url), request.content))
        return httpx.Response(200, content=fake_output_wav, headers={"content-type": "audio/wav"})

    old_storage = settings.storage_dir
    old_mode = settings.local_tts_mode
    settings.storage_dir = str(tmp_path)
    settings.local_tts_mode = "zero_shot"

    try:
        provider = LocalHTTPVoiceCloneProvider(transport=httpx.MockTransport(handler))
        sample_path = tmp_path / "dad_sample.wav"
        sample_path.write_bytes(_make_wav_bytes(5.0))

        transcript = "宝贝晚安，今天爸爸讲一个恐龙故事。"
        artifact = await provider.enroll_voice(
            VoiceEnrollRequest(
                voice_id="v-local-001",
                display_name="爸爸的声音",
                role="dad",
                sample_audio_file=sample_path,
                sample_transcript=transcript,
                output_dir=tmp_path,
            )
        )
        assert artifact.provider_name == "local_http"
        assert artifact.status == "ready"
        assert artifact.preview_audio_relpath is not None
        assert (tmp_path / artifact.preview_audio_relpath).exists()
        assert (tmp_path / artifact.metadata["reference_audio_relpath"]).exists()

        # Verify preview synthesis request included both reference audio and transcript
        assert len(captured_requests) == 1
        assert transcript.encode("utf-8") in captured_requests[0][1]
        assert b"RIFF" in captured_requests[0][1]

        # Delete voice must remove local cached reference directory
        await provider.delete_voice(
            VoiceDeleteRequest(
                voice_id="v-local-001",
                provider_voice_id=artifact.provider_voice_id,
                metadata=artifact.metadata,
            )
        )
        assert not (tmp_path / artifact.metadata["local_dir_relpath"]).exists()
    finally:
        settings.storage_dir = old_storage
        settings.local_tts_mode = old_mode


def test_plugin_async_cloud_and_per_voice_routing(client):
    """Verifies:
    1. A custom async-training adapter can be registered dynamically without touching router/pipeline code.
    2. Switching global `settings.tts_provider` later STILL routes historical voice synthesis & deletion
       to the voice's originating provider.
    """
    events: list[str] = []

    @register_tts_provider("fake_async_cloud")
    class FakeAsyncCloudProvider(VoiceCloneTTSProvider):
        provider_name = "fake_async_cloud"
        supports_async_enrollment = True

        async def enroll_voice(self, req: VoiceEnrollRequest) -> VoiceModelArtifact:
            events.append(f"enroll:{req.sample_transcript}")
            return VoiceModelArtifact(
                provider_name=self.provider_name,
                provider_voice_id=f"cloud-{req.voice_id[:6]}",
                preview_audio_relpath=None,
                status="processing",
                metadata={"remote_job": "job-999", "transcript": req.sample_transcript},
            )

        async def check_enrollment_status(self, *, provider_voice_id: str, metadata: dict) -> VoiceEnrollmentStatus:
            events.append(f"status:{provider_voice_id}:{metadata.get('remote_job')}")
            preview_dir = settings.storage_path / "voice_previews"
            preview_dir.mkdir(parents=True, exist_ok=True)
            rel = f"voice_previews/async_{provider_voice_id}.wav"
            generate_voice_preview_audio(settings.storage_path / rel, role="mom")
            return VoiceEnrollmentStatus(
                status="ready",
                preview_audio_relpath=rel,
                detail="云端异步声音模型训练完成",
                metadata={**metadata, "trained": True},
            )

        async def synthesize_story(self, req: StorySynthesisRequest) -> SynthesizedAudioArtifact:
            events.append(
                f"synth:{req.voice.provider_voice_id}:{req.voice.sample_transcript}:{req.speed}"
            )
            stories_dir = req.output_dir / "stories"
            stories_dir.mkdir(parents=True, exist_ok=True)
            rel = f"stories/cloud_{req.story_id}.wav"
            dur = generate_story_bedtime_audio(req.output_dir / rel, role=req.voice.role, seed_text=req.text)
            return SynthesizedAudioArtifact(audio_relpath=rel, duration_sec=dur)

        async def delete_voice(self, req: VoiceDeleteRequest) -> None:
            events.append(f"delete:{req.provider_voice_id}:{req.metadata.get('trained')}")

    # Register fresh guardian for this test
    reg = client.post(
        "/api/v1/auth/register",
        json={
            "email": "middleware_test@example.com",
            "display_name": "测试家长",
            "password": "password123",
            "parent_pin": "5678",
            "accept_child_privacy": True,
            "accept_ai_disclosure": True,
            "accept_data_minimization": True,
        },
    )
    assert reg.status_code == 201
    token = reg.json()["access_token"]
    auth_headers = {"Authorization": f"Bearer {token}"}

    gate = client.post("/api/v1/auth/parent-gate/verify", headers=auth_headers, json={"pin": "5678"})
    parent_headers = {**auth_headers, "X-Parent-Gate-Token": gate.json()["parent_gate_token"]}

    voices = client.get("/api/v1/voices", headers=auth_headers).json()
    mom_voice = next(v for v in voices if v["role"] == "mom")

    old_tts = settings.tts_provider
    try:
        # 1. Switch active provider to our dynamically registered async cloud provider
        settings.tts_provider = "fake_async_cloud"

        custom_transcript = "妈妈给你讲一个温柔的晚安月亮故事。"
        up = client.post(
            f"/api/v1/voices/{mom_voice['id']}/upload-sample",
            headers=parent_headers,
            data={"sample_transcript": custom_transcript},
            files={"file": ("mom.wav", _make_wav_bytes(5.0), "audio/wav")},
        )
        assert up.status_code == 200
        assert up.json()["quality"]["passed"] is True

        # Authorize -> async provider starts in "processing"
        auth_v = client.post(
            f"/api/v1/voices/{mom_voice['id']}/authorize",
            headers=parent_headers,
            json={"speaker_confirmed_identity": True, "consent_granted": True},
        )
        assert auth_v.status_code == 200
        assert auth_v.json()["provider_name"] == "fake_async_cloud"
        assert auth_v.json()["status"] == "processing"

        # Poll /status -> transitions cleanly to "ready" with preview audio
        status_r = client.get(f"/api/v1/voices/{mom_voice['id']}/status", headers=auth_headers)
        assert status_r.status_code == 200
        assert status_r.json()["status"] == "ready"
        assert status_r.json()["preview_audio_url"] is not None

        # 2. Switch global provider back to "mock" (simulating future provider migration)
        settings.tts_provider = "mock"

        # Synthesize story with mom_voice -> MUST still route to "fake_async_cloud" (not mock!)
        gen = client.post(
            "/api/v1/stories/generate",
            headers=auth_headers,
            json={
                "voice_profile_id": mom_voice["id"],
                "theme": "睡前",
                "age_group": "3-4",
            },
        )
        assert gen.status_code == 202
        job = client.get(f"/api/v1/stories/jobs/{gen.json()['id']}", headers=auth_headers).json()
        assert job["status"] == "completed", job
        assert any(e.startswith("synth:cloud-") and custom_transcript in e for e in events), events

        # Revoke mom_voice -> MUST still route deletion to "fake_async_cloud"
        rev = client.post(f"/api/v1/voices/{mom_voice['id']}/revoke", headers=parent_headers)
        assert rev.status_code == 200
        assert rev.json()["status"] == "revoked"
        assert any(e.startswith("delete:cloud-") and ":True" in e for e in events), events
    finally:
        settings.tts_provider = old_tts
