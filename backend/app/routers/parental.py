"""Parental Controls, Usage Limit Enforcement, Privacy Data Export & Complete Data Deletion."""

from __future__ import annotations

from datetime import datetime, timezone

from fastapi import APIRouter, Depends, Query, status
from sqlalchemy import func
from sqlalchemy.orm import Session

from app.config import settings
from app.database import get_db
from app.models import (
    ChildProfile,
    ConsentRecord,
    ContentReport,
    Guardian,
    ParentalControl,
    Story,
    UsageSession,
    VoiceProfile,
)
from app.providers.registry import get_tts_provider
from app.routers._deps import require_parent_gate
from app.schemas import ParentalControlResponse, ParentalControlUpdate, UsageStatusResponse
from app.security import get_current_guardian

router = APIRouter(prefix="/api/v1/parental", tags=["Parental Controls & Privacy"])


def _get_or_create_control(db: Session, guardian_id: str) -> ParentalControl:
    control = db.query(ParentalControl).filter(ParentalControl.guardian_id == guardian_id).first()
    if control is None:
        control = ParentalControl(guardian_id=guardian_id)
        db.add(control)
        db.commit()
        db.refresh(control)
    return control


def _control_to_response(control: ParentalControl) -> ParentalControlResponse:
    return ParentalControlResponse(
        daily_limit_minutes=control.daily_limit_minutes,
        allowed_start_time=control.allowed_start_time,
        allowed_end_time=control.allowed_end_time,
        allowed_themes=[t.strip() for t in control.allowed_themes_csv.split(",") if t.strip()],
        blocked_keywords=[k.strip() for k in control.blocked_keywords_csv.split(",") if k.strip()],
        require_parent_gate=control.require_parent_gate,
        visual_theme=control.visual_theme,
        bedtime_fade_out_sec=control.bedtime_fade_out_sec,
        updated_at=control.updated_at,
    )


def _hhmm_to_minutes(hhmm: str) -> int:
    try:
        h, m = hhmm.split(":", 1)
        return int(h) * 60 + int(m)
    except Exception:
        return 0


@router.get("/controls", response_model=ParentalControlResponse)
def get_parental_controls(
    guardian: Guardian = Depends(get_current_guardian),
    db: Session = Depends(get_db),
):
    control = _get_or_create_control(db, guardian.id)
    return _control_to_response(control)


@router.patch("/controls", response_model=ParentalControlResponse)
def update_parental_controls(
    req: ParentalControlUpdate,
    guardian: Guardian = Depends(require_parent_gate),
    db: Session = Depends(get_db),
):
    control = _get_or_create_control(db, guardian.id)
    if req.daily_limit_minutes is not None:
        control.daily_limit_minutes = req.daily_limit_minutes
    if req.allowed_start_time is not None:
        control.allowed_start_time = req.allowed_start_time
    if req.allowed_end_time is not None:
        control.allowed_end_time = req.allowed_end_time
    if req.allowed_themes is not None:
        control.allowed_themes_csv = ",".join(t.strip() for t in req.allowed_themes if t.strip())
    if req.blocked_keywords is not None:
        control.blocked_keywords_csv = ",".join(k.strip() for k in req.blocked_keywords if k.strip())
    if req.require_parent_gate is not None:
        control.require_parent_gate = req.require_parent_gate
    if req.visual_theme is not None:
        control.visual_theme = req.visual_theme
    if req.bedtime_fade_out_sec is not None:
        control.bedtime_fade_out_sec = req.bedtime_fade_out_sec

    db.add(control)
    db.commit()
    db.refresh(control)
    return _control_to_response(control)


@router.get("/usage/today", response_model=UsageStatusResponse)
def get_today_usage(
    local_time: str | None = Query(default=None, description="Optional client local HH:MM for window check"),
    guardian: Guardian = Depends(get_current_guardian),
    db: Session = Depends(get_db),
):
    control = _get_or_create_control(db, guardian.id)
    now = datetime.now(timezone.utc)
    today_str = now.strftime("%Y-%m-%d")

    total_sec = (
        db.query(func.coalesce(func.sum(UsageSession.duration_sec), 0))
        .filter(UsageSession.guardian_id == guardian.id, UsageSession.date_str == today_str)
        .scalar()
        or 0
    )
    used_minutes = round(total_sec / 60.0, 1)
    remaining = max(0.0, round(control.daily_limit_minutes - used_minutes, 1))
    is_limit_reached = used_minutes >= control.daily_limit_minutes

    check_hhmm = local_time if local_time and len(local_time) == 5 else now.strftime("%H:%M")
    cur_m = _hhmm_to_minutes(check_hhmm)
    start_m = _hhmm_to_minutes(control.allowed_start_time)
    end_m = _hhmm_to_minutes(control.allowed_end_time)
    if start_m <= end_m:
        within_hours = start_m <= cur_m <= end_m
    else:
        within_hours = cur_m >= start_m or cur_m <= end_m

    can_play = (not is_limit_reached) and within_hours
    block_reason = None
    if is_limit_reached:
        block_reason = f"今天已经收听了 {used_minutes:.0f} 分钟啦，让小耳朵休息一下吧。"
    elif not within_hours:
        block_reason = f"当前不在可用时段（{control.allowed_start_time} - {control.allowed_end_time}），小星星正在休息哦。"

    return UsageStatusResponse(
        date=today_str,
        used_minutes_today=used_minutes,
        daily_limit_minutes=control.daily_limit_minutes,
        remaining_minutes=remaining,
        is_limit_reached=is_limit_reached,
        is_within_allowed_hours=within_hours,
        allowed_window=f"{control.allowed_start_time}-{control.allowed_end_time}",
        can_play=can_play,
        block_reason=block_reason,
    )


@router.get("/privacy/export")
def export_family_data(
    guardian: Guardian = Depends(require_parent_gate),
    db: Session = Depends(get_db),
):
    """Exports all family records in portable JSON format for guardian privacy transparency."""
    consents = db.query(ConsentRecord).filter(ConsentRecord.guardian_id == guardian.id).all()
    children = db.query(ChildProfile).filter(ChildProfile.guardian_id == guardian.id).all()
    voices = db.query(VoiceProfile).filter(VoiceProfile.guardian_id == guardian.id).all()
    stories = db.query(Story).filter(Story.guardian_id == guardian.id).all()
    reports = db.query(ContentReport).filter(ContentReport.guardian_id == guardian.id).all()
    control = _get_or_create_control(db, guardian.id)

    return {
        "exported_at": datetime.now(timezone.utc).isoformat(),
        "guardian": {
            "id": guardian.id,
            "email": guardian.email,
            "display_name": guardian.display_name,
            "created_at": guardian.created_at.isoformat(),
        },
        "consents": [
            {
                "policy_version": c.policy_version,
                "child_privacy_accepted": c.child_privacy_accepted,
                "ai_disclosure_accepted": c.ai_disclosure_accepted,
                "data_minimization_accepted": c.data_minimization_accepted,
                "accepted_at": c.accepted_at.isoformat(),
            }
            for c in consents
        ],
        "children": [
            {
                "id": ch.id,
                "nickname": ch.nickname,
                "age_group": ch.age_group,
                "interests": ch.interests_csv.split(",") if ch.interests_csv else [],
                "bedtime_target": ch.bedtime_target,
            }
            for ch in children
        ],
        "voices": [
            {
                "id": v.id,
                "role": v.role,
                "display_name": v.display_name,
                "speaker_name": v.speaker_name,
                "status": v.status,
                "consent_granted": v.consent_granted,
                "consent_purpose": v.consent_purpose,
                "authorized_at": v.authorized_at.isoformat() if v.authorized_at else None,
                "revoked_at": v.revoked_at.isoformat() if v.revoked_at else None,
            }
            for v in voices
        ],
        "stories": [
            {
                "id": s.id,
                "title": s.title,
                "category": s.category,
                "narrator_label": s.narrator_label,
                "created_at": s.created_at.isoformat(),
            }
            for s in stories
        ],
        "parental_control": _control_to_response(control).model_dump(mode="json"),
        "content_reports": [
            {"id": r.id, "story_id": r.story_id, "reason": r.reason, "action_taken": r.action_taken}
            for r in reports
        ],
    }


@router.delete("/privacy/delete-all", status_code=status.HTTP_200_OK)
async def delete_all_family_data(
    guardian: Guardian = Depends(require_parent_gate),
    db: Session = Depends(get_db),
):
    """Permanently wipes all guardian/child/voice/story records and physical audio files."""
    tts = get_tts_provider()
    voices = db.query(VoiceProfile).filter(VoiceProfile.guardian_id == guardian.id).all()
    for v in voices:
        if v.provider_voice_id:
            await tts.delete_voice(provider_voice_id=v.provider_voice_id)
        for rel in (v.sample_audio_path, v.preview_audio_path):
            if rel:
                (settings.storage_path / rel).unlink(missing_ok=True)

    stories = db.query(Story).filter(Story.guardian_id == guardian.id).all()
    for s in stories:
        if s.audio_path:
            (settings.storage_path / s.audio_path).unlink(missing_ok=True)

    guardian_id = guardian.id
    db.delete(guardian)
    db.commit()
    return {
        "status": "deleted",
        "guardian_id": guardian_id,
        "message": "已彻底删除监护人账号、孩子档案、声音样本/模型及所有专属故事数据。",
    }
