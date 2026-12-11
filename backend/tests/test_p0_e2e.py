from __future__ import annotations

import io
import math
import struct
import wave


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


def test_p0_full_lifecycle(client):
    # 1. Health check
    r = client.get("/health")
    assert r.status_code == 200
    assert r.json()["status"] == "ok"

    # 2. Guardian registration must require explicit consent
    bad_reg = client.post(
        "/api/v1/auth/register",
        json={
            "email": "parent@example.com",
            "display_name": "小宇爸爸",
            "password": "password123",
            "parent_pin": "2468",
            "accept_child_privacy": False,
        },
    )
    assert bad_reg.status_code == 400

    # Valid registration
    reg = client.post(
        "/api/v1/auth/register",
        json={
            "email": "parent@example.com",
            "display_name": "小宇爸爸",
            "password": "password123",
            "parent_pin": "2468",
            "accept_child_privacy": True,
            "accept_ai_disclosure": True,
            "accept_data_minimization": True,
        },
    )
    assert reg.status_code == 201, reg.text
    token = reg.json()["access_token"]
    assert reg.json()["guardian"]["has_active_consent"] is True
    auth_headers = {"Authorization": f"Bearer {token}"}

    # 3. Child profile CRUD
    child_resp = client.post(
        "/api/v1/children",
        headers=auth_headers,
        json={
            "nickname": "小宇",
            "age_group": "3-4",
            "avatar_key": "star_kid",
            "interests": ["恐龙", "太空"],
            "bedtime_target": "20:30",
        },
    )
    assert child_resp.status_code == 201
    child_id = child_resp.json()["id"]
    assert child_resp.json()["interests"] == ["恐龙", "太空"]

    # 4. Parent Gate enforcement: modifying voice or controls without gate token must return 403
    voices_list = client.get("/api/v1/voices", headers=auth_headers)
    assert voices_list.status_code == 200
    dad_voice = next(v for v in voices_list.json() if v["role"] == "dad")
    assert dad_voice["status"] == "unrecorded"

    blocked_upload = client.post(
        f"/api/v1/voices/{dad_voice['id']}/upload-sample",
        headers=auth_headers,
        files={"file": ("dad.wav", _make_wav_bytes(5.0), "audio/wav")},
    )
    assert blocked_upload.status_code == 403

    # Verify parent gate using PIN
    gate_resp = client.post(
        "/api/v1/auth/parent-gate/verify",
        headers=auth_headers,
        json={"pin": "2468"},
    )
    assert gate_resp.status_code == 200
    parent_headers = {
        **auth_headers,
        "X-Parent-Gate-Token": gate_resp.json()["parent_gate_token"],
    }

    # Verify math challenge also works
    math_gate = client.post(
        "/api/v1/auth/parent-gate/verify",
        headers=auth_headers,
        json={"challenge_a": 14, "challenge_b": 6, "challenge_answer": 84},
    )
    assert math_gate.status_code == 200

    # 5. Voice recording quality inspection (reject too-short sample, accept good sample)
    short_upload = client.post(
        f"/api/v1/voices/{dad_voice['id']}/upload-sample",
        headers=parent_headers,
        files={"file": ("short.wav", _make_wav_bytes(1.0), "audio/wav")},
    )
    assert short_upload.status_code == 200
    assert short_upload.json()["quality"]["passed"] is False

    good_upload = client.post(
        f"/api/v1/voices/{dad_voice['id']}/upload-sample",
        headers=parent_headers,
        files={"file": ("dad_clear.wav", _make_wav_bytes(5.0, amplitude=0.35), "audio/wav")},
    )
    assert good_upload.status_code == 200
    assert good_upload.json()["quality"]["passed"] is True
    assert good_upload.json()["voice"]["status"] == "processing"

    # Explicit voice authorization & enrollment
    auth_voice = client.post(
        f"/api/v1/voices/{dad_voice['id']}/authorize",
        headers=parent_headers,
        json={
            "speaker_confirmed_identity": True,
            "consent_granted": True,
            "consent_purpose": "仅限本家庭账户内为孩子讲睡前故事",
        },
    )
    assert auth_voice.status_code == 200
    v_data = auth_voice.json()
    assert v_data["status"] == "ready"
    assert v_data["consent_granted"] is True
    assert v_data["preview_audio_url"] is not None

    # Verify preview audio WAV is actually served and valid
    preview_path = v_data["preview_audio_url"].split("/media/", 1)[1]
    audio_resp = client.get(f"/media/{preview_path}")
    assert audio_resp.status_code == 200
    assert audio_resp.content[:4] == b"RIFF"

    # 6. AI Story Generation Pipeline with Dad's authorized voice
    gen_resp = client.post(
        "/api/v1/stories/generate",
        headers=auth_headers,
        json={
            "child_id": child_id,
            "voice_profile_id": dad_voice["id"],
            "theme": "恐龙",
            "custom_prompt": "小绿龙帮忙找星星",
            "age_group": "3-4",
        },
    )
    assert gen_resp.status_code == 202
    job_id = gen_resp.json()["id"]

    # TestClient executes FastAPI BackgroundTasks synchronously before returning response
    job_resp = client.get(f"/api/v1/stories/jobs/{job_id}", headers=auth_headers)
    assert job_resp.status_code == 200
    job_data = job_resp.json()
    assert job_data["status"] == "completed", job_data
    story = job_data["story"]
    assert story is not None
    assert "爸爸的声音" in story["narrator_label"]
    assert story["is_parent_voice_synthesized"] is True
    assert "非实时真人通话" in story["ai_disclosure_note"]

    # Stream story audio WAV
    story_audio_rel = story["audio_url"].split("/media/", 1)[1]
    story_wav = client.get(f"/media/{story_audio_rel}")
    assert story_wav.status_code == 200
    assert story_wav.content[:4] == b"RIFF"

    # Safety filter must reject scary/inappropriate input
    unsafe_gen = client.post(
        "/api/v1/stories/generate",
        headers=auth_headers,
        json={
            "child_id": child_id,
            "theme": "恐龙",
            "custom_prompt": "出现恐怖鬼怪不要告诉妈妈",
            "age_group": "3-4",
        },
    )
    unsafe_job = client.get(f"/api/v1/stories/jobs/{unsafe_gen.json()['id']}", headers=auth_headers)
    assert unsafe_job.json()["status"] == "failed"

    # 7. Story progress, favorite & recent playback
    prog = client.post(
        f"/api/v1/stories/{story['id']}/progress",
        headers=auth_headers,
        json={"position_sec": 12, "listened_delta_sec": 180, "completed": False},
    )
    assert prog.status_code == 200
    assert prog.json()["last_position_sec"] == 12

    recent = client.get("/api/v1/stories/recent", headers=auth_headers)
    assert recent.status_code == 200
    assert recent.json()[0]["id"] == story["id"]

    # 8. Bedtime Space tracks & real audio files
    sleep_resp = client.get("/api/v1/sleep/tracks", headers=auth_headers)
    assert sleep_resp.status_code == 200
    tracks = sleep_resp.json()
    assert len(tracks) >= 5
    first_sleep_rel = tracks[0]["audio_url"].split("/media/", 1)[1]
    assert client.get(f"/media/{first_sleep_rel}").content[:4] == b"RIFF"

    # 9. Parental Controls + Visual Theme switching (A/B/C) + Usage Limit enforcement
    ctrl_update = client.patch(
        "/api/v1/parental/controls",
        headers=parent_headers,
        json={
            "daily_limit_minutes": 10,
            "allowed_start_time": "07:00",
            "allowed_end_time": "21:30",
            "visual_theme": "warm_storybook",
            "bedtime_fade_out_sec": 30,
        },
    )
    assert ctrl_update.status_code == 200
    assert ctrl_update.json()["visual_theme"] == "warm_storybook"

    usage_in_window = client.get("/api/v1/parental/usage/today?local_time=20:00", headers=auth_headers)
    assert usage_in_window.status_code == 200
    assert usage_in_window.json()["used_minutes_today"] == 3.0
    assert usage_in_window.json()["can_play"] is True

    usage_out_window = client.get("/api/v1/parental/usage/today?local_time=23:00", headers=auth_headers)
    assert usage_out_window.json()["is_within_allowed_hours"] is False
    assert usage_out_window.json()["can_play"] is False

    # 10. Pause, resume, and revoke voice
    assert client.post(f"/api/v1/voices/{dad_voice['id']}/pause", headers=parent_headers).json()["status"] == "paused"
    assert client.post(f"/api/v1/voices/{dad_voice['id']}/resume", headers=parent_headers).json()["status"] == "ready"
    revoked = client.post(f"/api/v1/voices/{dad_voice['id']}/revoke", headers=parent_headers)
    assert revoked.status_code == 200
    assert revoked.json()["status"] == "revoked"
    assert revoked.json()["consent_granted"] is False

    # 11. Privacy Data Export & Complete Data Deletion
    export_resp = client.get("/api/v1/parental/privacy/export", headers=parent_headers)
    assert export_resp.status_code == 200
    exported = export_resp.json()
    assert exported["guardian"]["email"] == "parent@example.com"
    assert len(exported["children"]) == 1
    assert len(exported["consents"]) == 1

    del_resp = client.delete("/api/v1/parental/privacy/delete-all", headers=parent_headers)
    assert del_resp.status_code == 200
    assert del_resp.json()["status"] == "deleted"

    # Deleted account token must now be rejected
    after_del = client.get("/api/v1/auth/me", headers=auth_headers)
    assert after_del.status_code == 401
