from __future__ import annotations

from datetime import datetime, timezone

from fastapi import APIRouter, Depends, status
from sqlalchemy.orm import Session

from app.database import get_db
from app.models import Guardian, SleepTrack, UsageSession
from app.routers._deps import media_url
from app.schemas import SleepSessionLogRequest, SleepTrackResponse
from app.security import get_current_guardian

router = APIRouter(prefix="/api/v1/sleep", tags=["Bedtime Space"])


@router.get("/tracks", response_model=list[SleepTrackResponse])
def list_sleep_tracks(
    guardian: Guardian = Depends(get_current_guardian),
    db: Session = Depends(get_db),
):
    tracks = db.query(SleepTrack).order_by(SleepTrack.sort_order.asc()).all()
    return [
        SleepTrackResponse(
            id=t.id,
            title=t.title,
            subtitle=t.subtitle,
            track_type=t.track_type,
            icon_key=t.icon_key,
            audio_url=media_url(t.audio_path) or "",
            duration_sec=t.duration_sec,
        )
        for t in tracks
    ]


@router.post("/sessions", status_code=status.HTTP_201_CREATED)
def log_sleep_session(
    req: SleepSessionLogRequest,
    guardian: Guardian = Depends(get_current_guardian),
    db: Session = Depends(get_db),
):
    now = datetime.now(timezone.utc)
    session = UsageSession(
        guardian_id=guardian.id,
        child_id=req.child_id,
        content_type="sleep",
        content_id=req.track_id,
        duration_sec=req.duration_sec,
        date_str=now.strftime("%Y-%m-%d"),
    )
    db.add(session)
    db.commit()
    return {"status": "ok", "session_id": session.id}
