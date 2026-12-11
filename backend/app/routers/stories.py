from __future__ import annotations

from datetime import datetime, timezone

from fastapi import APIRouter, BackgroundTasks, Depends, HTTPException, Query, status
from sqlalchemy import or_
from sqlalchemy.orm import Session

from app.database import get_db
from app.models import ContentReport, Guardian, Story, StoryGenerationJob, UsageSession
from app.routers._deps import media_url
from app.schemas import (
    StoryGenerateRequest,
    StoryJobResponse,
    StoryProgressUpdate,
    StoryReportRequest,
    StoryResponse,
)
from app.security import get_current_guardian
from app.services.pipeline import run_story_pipeline

router = APIRouter(prefix="/api/v1/stories", tags=["Stories & AI Generation"])


def _story_to_response(story: Story) -> StoryResponse:
    return StoryResponse(
        id=story.id,
        title=story.title,
        subtitle=story.subtitle,
        category=story.category,
        age_group=story.age_group,
        cover_key=story.cover_key,
        content_text=story.content_text,
        narrator_label=story.narrator_label,
        is_parent_voice_synthesized=story.is_parent_voice_synthesized,
        ai_disclosure_note=story.ai_disclosure_note,
        voice_profile_id=story.voice_profile_id,
        audio_url=media_url(story.audio_path) or "",
        duration_sec=story.duration_sec,
        is_favorite=story.is_favorite,
        last_position_sec=story.last_position_sec,
        play_count=story.play_count,
        last_played_at=story.last_played_at,
        created_at=story.created_at,
    )


@router.get("", response_model=list[StoryResponse])
def list_stories(
    category: str | None = Query(default=None),
    favorites_only: bool = Query(default=False),
    parent_voice_only: bool = Query(default=False),
    guardian: Guardian = Depends(get_current_guardian),
    db: Session = Depends(get_db),
):
    query = db.query(Story).filter(
        or_(Story.guardian_id == guardian.id, Story.guardian_id.is_(None)),
        Story.is_blocked.is_(False),
    )
    if category and category != "推荐":
        query = query.filter(Story.category == category)
    if favorites_only:
        query = query.filter(Story.is_favorite.is_(True))
    if parent_voice_only:
        query = query.filter(Story.is_parent_voice_synthesized.is_(True))

    rows = query.order_by(Story.created_at.desc()).all()
    return [_story_to_response(s) for s in rows]


@router.get("/recent", response_model=list[StoryResponse])
def list_recent_stories(
    limit: int = Query(default=5, ge=1, le=20),
    guardian: Guardian = Depends(get_current_guardian),
    db: Session = Depends(get_db),
):
    rows = (
        db.query(Story)
        .filter(
            or_(Story.guardian_id == guardian.id, Story.guardian_id.is_(None)),
            Story.is_blocked.is_(False),
            Story.last_played_at.is_not(None),
        )
        .order_by(Story.last_played_at.desc())
        .limit(limit)
        .all()
    )
    return [_story_to_response(s) for s in rows]


@router.post("/generate", response_model=StoryJobResponse, status_code=status.HTTP_202_ACCEPTED)
def generate_story(
    req: StoryGenerateRequest,
    background_tasks: BackgroundTasks,
    guardian: Guardian = Depends(get_current_guardian),
    db: Session = Depends(get_db),
):
    job = StoryGenerationJob(
        guardian_id=guardian.id,
        child_id=req.child_id,
        voice_profile_id=req.voice_profile_id,
        theme=req.theme.strip(),
        custom_prompt=req.custom_prompt.strip(),
        age_group=req.age_group,
        status="validating",
        progress_percent=10,
        stage_message="正在校验输入与适龄主题约束...",
    )
    db.add(job)
    db.commit()
    db.refresh(job)

    background_tasks.add_task(run_story_pipeline, job.id)
    return StoryJobResponse(
        id=job.id,
        status=job.status,
        progress_percent=job.progress_percent,
        stage_message=job.stage_message,
        story_id=job.story_id,
        story=None,
        error_message=job.error_message,
        created_at=job.created_at,
        updated_at=job.updated_at,
    )


@router.get("/jobs/{job_id}", response_model=StoryJobResponse)
def get_generation_job(
    job_id: str,
    guardian: Guardian = Depends(get_current_guardian),
    db: Session = Depends(get_db),
):
    job = (
        db.query(StoryGenerationJob)
        .filter(StoryGenerationJob.id == job_id, StoryGenerationJob.guardian_id == guardian.id)
        .first()
    )
    if job is None:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="故事生成任务不存在")

    story_resp = None
    if job.story_id:
        story = db.get(Story, job.story_id)
        if story:
            story_resp = _story_to_response(story)

    return StoryJobResponse(
        id=job.id,
        status=job.status,
        progress_percent=job.progress_percent,
        stage_message=job.stage_message,
        story_id=job.story_id,
        story=story_resp,
        error_message=job.error_message,
        created_at=job.created_at,
        updated_at=job.updated_at,
    )


@router.get("/{story_id}", response_model=StoryResponse)
def get_story(
    story_id: str,
    guardian: Guardian = Depends(get_current_guardian),
    db: Session = Depends(get_db),
):
    story = (
        db.query(Story)
        .filter(
            Story.id == story_id,
            or_(Story.guardian_id == guardian.id, Story.guardian_id.is_(None)),
        )
        .first()
    )
    if story is None or story.is_blocked:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="故事不存在或已被屏蔽")
    return _story_to_response(story)


@router.post("/{story_id}/favorite", response_model=StoryResponse)
def toggle_favorite(
    story_id: str,
    guardian: Guardian = Depends(get_current_guardian),
    db: Session = Depends(get_db),
):
    story = (
        db.query(Story)
        .filter(
            Story.id == story_id,
            or_(Story.guardian_id == guardian.id, Story.guardian_id.is_(None)),
        )
        .first()
    )
    if story is None:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="故事不存在")
    story.is_favorite = not story.is_favorite
    db.add(story)
    db.commit()
    db.refresh(story)
    return _story_to_response(story)


@router.post("/{story_id}/progress", response_model=StoryResponse)
def update_story_progress(
    story_id: str,
    req: StoryProgressUpdate,
    guardian: Guardian = Depends(get_current_guardian),
    db: Session = Depends(get_db),
):
    story = (
        db.query(Story)
        .filter(
            Story.id == story_id,
            or_(Story.guardian_id == guardian.id, Story.guardian_id.is_(None)),
        )
        .first()
    )
    if story is None:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="故事不存在")

    now = datetime.now(timezone.utc)
    story.last_position_sec = 0 if req.completed else req.position_sec
    story.last_played_at = now
    if req.listened_delta_sec > 0:
        story.play_count += 1
        db.add(
            UsageSession(
                guardian_id=guardian.id,
                child_id=story.child_id,
                content_type="story",
                content_id=story.id,
                duration_sec=req.listened_delta_sec,
                date_str=now.strftime("%Y-%m-%d"),
            )
        )
    db.add(story)
    db.commit()
    db.refresh(story)
    return _story_to_response(story)


@router.post("/{story_id}/report", status_code=status.HTTP_201_CREATED)
def report_story(
    story_id: str,
    req: StoryReportRequest,
    guardian: Guardian = Depends(get_current_guardian),
    db: Session = Depends(get_db),
):
    story = (
        db.query(Story)
        .filter(
            Story.id == story_id,
            or_(Story.guardian_id == guardian.id, Story.guardian_id.is_(None)),
        )
        .first()
    )
    if story is None:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="故事不存在")

    report = ContentReport(
        guardian_id=guardian.id,
        story_id=story.id,
        reason=req.reason.strip(),
        action_taken="blocked" if req.block_story else "reported",
    )
    db.add(report)
    if req.block_story and story.guardian_id == guardian.id:
        story.is_blocked = True
        db.add(story)
    db.commit()
    return {"status": "ok", "report_id": report.id, "blocked": req.block_story}
