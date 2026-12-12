"""Parent & Family Voice Cloning Management Endpoints.

All mutation endpoints require `require_parent_gate` so children cannot create,
modify, authorize, or revoke adult voice models.
"""

from __future__ import annotations

from datetime import datetime, timezone
from pathlib import Path

from fastapi import APIRouter, Depends, File, Form, HTTPException, UploadFile, status
from sqlalchemy.orm import Session

from app.config import settings
from app.database import get_db
from app.models import Guardian, VoiceAuditLog, VoiceProfile
from app.routers._deps import media_url, require_parent_gate
from app.schemas import (
    VoiceAuditLogResponse,
    VoiceAuthorizationRequest,
    VoiceProfileCreate,
    VoiceProfileResponse,
    VoiceQualityResult,
)
from app.security import get_current_guardian
from app.services.audio_generator import inspect_voice_recording_quality
from app.services.voice_clone_service import (
    DEFAULT_GUIDED_TRANSCRIPT,
    dump_provider_metadata,
    voice_clone_service,
)

router = APIRouter(prefix="/api/v1/voices", tags=["Voice Cloning & Authorization"])

RECORDING_PROMPTS = [
    DEFAULT_GUIDED_TRANSCRIPT,
    "在安静的森林里，风轻轻吹过树叶，小动物们都打起了哈欠，准备一起进入甜甜的梦乡。",
    "不管我在不在身边，只要你想听故事的时候，熟悉的声音都会温柔地陪伴着你。晚安，宝贝。",
]


def _log(db: Session, voice_id: str, action: str, actor: str, detail: str) -> None:
    db.add(VoiceAuditLog(voice_id=voice_id, action=action, actor=actor, detail=detail))


def _to_response(voice: VoiceProfile, db: Session) -> VoiceProfileResponse:
    logs = (
        db.query(VoiceAuditLog)
        .filter(VoiceAuditLog.voice_id == voice.id)
        .order_by(VoiceAuditLog.created_at.desc())
        .limit(10)
        .all()
    )
    return VoiceProfileResponse(
        id=voice.id,
        role=voice.role,
        display_name=voice.display_name,
        speaker_name=voice.speaker_name,
        avatar_key=voice.avatar_key,
        status=voice.status,
        sample_duration_sec=voice.sample_duration_sec,
        quality_score=voice.quality_score,
        quality_feedback=voice.quality_feedback,
        preview_audio_url=media_url(voice.preview_audio_path),
        provider_name=voice.provider_name,
        consent_granted=voice.consent_granted,
        consent_purpose=voice.consent_purpose,
        authorized_at=voice.authorized_at,
        revoked_at=voice.revoked_at,
        created_at=voice.created_at,
        audit_logs=[
            VoiceAuditLogResponse(
                id=lg.id, action=lg.action, actor=lg.actor, detail=lg.detail, created_at=lg.created_at
            )
            for lg in logs
        ],
    )


def _get_voice_or_404(db: Session, guardian_id: str, voice_id: str) -> VoiceProfile:
    voice = (
        db.query(VoiceProfile)
        .filter(VoiceProfile.id == voice_id, VoiceProfile.guardian_id == guardian_id)
        .first()
    )
    if voice is None:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="声音档案不存在")
    return voice


@router.get("/recording-prompts")
def get_recording_prompts():
    return {
        "recommended_duration_sec": "10-30",
        "tips": [
            "请在安静的室内环境录制，远离电视或空调噪音",
            "使用平时给孩子讲故事的温柔语速自然朗读",
            "需由声音本人完成录制与授权确认",
        ],
        "prompts": RECORDING_PROMPTS,
    }


@router.get("", response_model=list[VoiceProfileResponse])
def list_voices(guardian: Guardian = Depends(get_current_guardian), db: Session = Depends(get_db)):
    rows = (
        db.query(VoiceProfile)
        .filter(VoiceProfile.guardian_id == guardian.id)
        .order_by(VoiceProfile.created_at.asc())
        .all()
    )
    return [_to_response(v, db) for v in rows]


@router.post("", response_model=VoiceProfileResponse, status_code=status.HTTP_201_CREATED)
def create_voice_profile(
    req: VoiceProfileCreate,
    guardian: Guardian = Depends(require_parent_gate),
    db: Session = Depends(get_db),
):
    voice = VoiceProfile(
        guardian_id=guardian.id,
        role=req.role,
        display_name=req.display_name.strip(),
        speaker_name=req.speaker_name.strip(),
        avatar_key=req.avatar_key,
        status="unrecorded",
    )
    db.add(voice)
    db.flush()
    _log(db, voice.id, "created", guardian.display_name, f"创建家人声音槽位：{voice.display_name}")
    db.commit()
    db.refresh(voice)
    return _to_response(voice, db)


@router.post("/{voice_id}/upload-sample", response_model=dict)
async def upload_voice_sample(
    voice_id: str,
    file: UploadFile = File(...),
    sample_transcript: str | None = Form(default=None),
    guardian: Guardian = Depends(require_parent_gate),
    db: Session = Depends(get_db),
):
    voice = _get_voice_or_404(db, guardian.id, voice_id)
    if voice.status == "revoked":
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="该声音已撤销，请新建声音档案")

    ext = Path(file.filename or "sample.wav").suffix.lower()
    if ext not in {".wav", ".m4a", ".mp3", ".caf"}:
        ext = ".wav"

    samples_dir = settings.storage_path / "voice_samples"
    samples_dir.mkdir(parents=True, exist_ok=True)
    relpath = f"voice_samples/{voice.id}{ext}"
    dest = settings.storage_path / relpath

    content = await file.read()
    dest.write_bytes(content)

    quality: VoiceQualityResult = inspect_voice_recording_quality(dest)
    voice.sample_audio_path = relpath
    voice.sample_transcript = (sample_transcript or "").strip() or DEFAULT_GUIDED_TRANSCRIPT
    voice.sample_duration_sec = quality.duration_sec
    voice.quality_score = quality.score
    voice.quality_feedback = quality.feedback
    voice.status = "recording" if not quality.passed else "processing"

    _log(
        db,
        voice.id,
        "uploaded",
        guardian.display_name,
        f"上传录音样本({quality.duration_sec}s)，音质评分 {quality.score}，通过={quality.passed}",
    )
    db.add(voice)
    db.commit()
    db.refresh(voice)

    return {
        "quality": quality.model_dump(),
        "voice": _to_response(voice, db).model_dump(),
    }


@router.post("/{voice_id}/authorize", response_model=VoiceProfileResponse)
async def authorize_and_enroll_voice(
    voice_id: str,
    req: VoiceAuthorizationRequest,
    guardian: Guardian = Depends(require_parent_gate),
    db: Session = Depends(get_db),
):
    voice = _get_voice_or_404(db, guardian.id, voice_id)
    if not (req.speaker_confirmed_identity and req.consent_granted):
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="必须由声音本人确认身份并明确勾选声音授权后才能生成声音模型",
        )
    if not voice.sample_audio_path:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="请先录制并上传清晰的声音样本")
    if (voice.quality_score or 0) < 50:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="当前录音样本未通过音质检测，请重新录制")

    sample_abs = settings.storage_path / voice.sample_audio_path
    artifact = await voice_clone_service.enroll(voice=voice, sample_abs=sample_abs)

    voice.provider_name = artifact.provider_name
    voice.provider_voice_id = artifact.provider_voice_id
    voice.preview_audio_path = artifact.preview_audio_relpath
    voice.provider_metadata_json = dump_provider_metadata(artifact.metadata)
    voice.consent_granted = True
    voice.consent_purpose = req.consent_purpose
    voice.authorized_at = datetime.now(timezone.utc)
    voice.revoked_at = None
    voice.status = artifact.status  # "ready" for sync/local, "processing" for async cloud training

    _log(
        db,
        voice.id,
        "authorized",
        voice.speaker_name,
        f"完成声音本人明确授权（Provider={artifact.provider_name}，状态={artifact.status}）",
    )
    db.add(voice)
    db.commit()
    db.refresh(voice)
    return _to_response(voice, db)


@router.get("/{voice_id}/status", response_model=VoiceProfileResponse)
async def refresh_voice_enrollment_status(
    voice_id: str,
    guardian: Guardian = Depends(get_current_guardian),
    db: Session = Depends(get_db),
):
    """Refreshes status for async-training cloud voice clone providers transparently."""
    voice = _get_voice_or_404(db, guardian.id, voice_id)
    if voice.status == "processing" and voice.consent_granted and voice.provider_voice_id:
        snap = await voice_clone_service.refresh_enrollment_status(voice=voice)
        if snap.metadata:
            voice.provider_metadata_json = dump_provider_metadata(snap.metadata)
        if snap.preview_audio_relpath:
            voice.preview_audio_path = snap.preview_audio_relpath
        if snap.status == "ready":
            voice.status = "ready"
            _log(db, voice.id, "ready", "system", snap.detail or "异步声音模型训练完成并就绪")
        elif snap.status == "failed":
            voice.status = "recording"
            voice.quality_feedback = snap.detail or "声音模型训练失败，请重新录制样本"
            _log(db, voice.id, "failed", "system", voice.quality_feedback)
        db.add(voice)
        db.commit()
        db.refresh(voice)
    return _to_response(voice, db)


@router.post("/{voice_id}/pause", response_model=VoiceProfileResponse)
def pause_voice(
    voice_id: str,
    guardian: Guardian = Depends(require_parent_gate),
    db: Session = Depends(get_db),
):
    voice = _get_voice_or_404(db, guardian.id, voice_id)
    if voice.status != "ready":
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="仅可用状态的声音可以暂停")
    voice.status = "paused"
    _log(db, voice.id, "paused", guardian.display_name, "家长暂停该声音模型用于新故事合成")
    db.add(voice)
    db.commit()
    db.refresh(voice)
    return _to_response(voice, db)


@router.post("/{voice_id}/resume", response_model=VoiceProfileResponse)
def resume_voice(
    voice_id: str,
    guardian: Guardian = Depends(require_parent_gate),
    db: Session = Depends(get_db),
):
    voice = _get_voice_or_404(db, guardian.id, voice_id)
    if voice.status != "paused" or not voice.consent_granted:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="当前声音不在暂停状态或未授权")
    voice.status = "ready"
    _log(db, voice.id, "resumed", guardian.display_name, "家长恢复使用该声音模型")
    db.add(voice)
    db.commit()
    db.refresh(voice)
    return _to_response(voice, db)


@router.post("/{voice_id}/revoke", response_model=VoiceProfileResponse)
async def revoke_voice(
    voice_id: str,
    guardian: Guardian = Depends(require_parent_gate),
    db: Session = Depends(get_db),
):
    """Revokes consent, deletes provider model/local cache via middleware, and wipes local files."""
    voice = _get_voice_or_404(db, guardian.id, voice_id)
    await voice_clone_service.cleanup_voice_artifacts(voice=voice)

    voice.sample_audio_path = None
    voice.preview_audio_path = None
    voice.provider_voice_id = None
    voice.provider_metadata_json = "{}"
    voice.consent_granted = False
    voice.status = "revoked"
    voice.revoked_at = datetime.now(timezone.utc)

    _log(db, voice.id, "revoked", guardian.display_name, "已撤销声音授权并彻底删除录音样本与声音模型")
    db.add(voice)
    db.commit()
    db.refresh(voice)
    return _to_response(voice, db)


@router.delete("/{voice_id}", status_code=status.HTTP_204_NO_CONTENT)
async def delete_voice_profile(
    voice_id: str,
    guardian: Guardian = Depends(require_parent_gate),
    db: Session = Depends(get_db),
):
    voice = _get_voice_or_404(db, guardian.id, voice_id)
    await voice_clone_service.cleanup_voice_artifacts(voice=voice)
    db.delete(voice)
    db.commit()
