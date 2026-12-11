"""Story generation pipeline:
输入校验 -> 年龄与主题约束 -> 故事生成 (LLM) -> 安全审核 -> TTS 合成 -> 音频质检 -> 存储与缓存 -> 可播放
"""

from __future__ import annotations

from datetime import datetime, timezone

from sqlalchemy.orm import Session

from app.config import settings
from app.database import SessionLocal
from app.models import ChildProfile, ParentalControl, Story, StoryGenerationJob, VoiceProfile
from app.providers.registry import get_llm_provider, get_tts_provider
from app.services.safety import check_story_input, check_story_output


def _update_job(
    db: Session,
    job: StoryGenerationJob,
    *,
    status: str,
    progress: int,
    message: str,
    story_id: str | None = None,
    error: str | None = None,
) -> None:
    job.status = status
    job.progress_percent = progress
    job.stage_message = message
    if story_id is not None:
        job.story_id = story_id
    if error is not None:
        job.error_message = error
    job.updated_at = datetime.now(timezone.utc)
    db.add(job)
    db.commit()


async def run_story_pipeline(job_id: str) -> None:
    """Executes the full P0 content pipeline asynchronously in a fresh DB session."""
    db = SessionLocal()
    try:
        job = db.get(StoryGenerationJob, job_id)
        if job is None:
            return

        # 1. Input & Parental Policy Validation
        control = (
            db.query(ParentalControl)
            .filter(ParentalControl.guardian_id == job.guardian_id)
            .first()
        )
        allowed_themes = (
            [t.strip() for t in control.allowed_themes_csv.split(",") if t.strip()]
            if control
            else []
        )
        blocked_keywords = (
            [k.strip() for k in control.blocked_keywords_csv.split(",") if k.strip()]
            if control
            else []
        )

        input_check = check_story_input(
            theme=job.theme,
            custom_prompt=job.custom_prompt,
            allowed_themes=allowed_themes,
            blocked_keywords=blocked_keywords,
        )
        if not input_check.safe:
            _update_job(
                db,
                job,
                status="failed",
                progress=100,
                message="未通过安全与主题校验",
                error=input_check.reason,
            )
            return

        # Resolve child & voice profile
        child = db.get(ChildProfile, job.child_id) if job.child_id else None
        child_name = child.nickname if child else "宝贝"
        age_group = child.age_group if child else job.age_group

        voice: VoiceProfile | None = None
        if job.voice_profile_id:
            candidate = db.get(VoiceProfile, job.voice_profile_id)
            if (
                candidate
                and candidate.guardian_id == job.guardian_id
                and candidate.status == "ready"
                and candidate.consent_granted
            ):
                voice = candidate

        if voice:
            narrator_label = f"{voice.display_name}故事（AI 合成）"
            is_parent_synth = True
            disclosure_note = f"本故事由已授权的「{voice.display_name}」声音模型合成，非实时真人通话"
            role = voice.role
            provider_voice_id = voice.provider_voice_id
        else:
            narrator_label = "Momo 故事屋（AI 讲述）"
            is_parent_synth = False
            disclosure_note = "本故事由 Momo AI 语音讲述，适合 2～5 岁儿童安心收听"
            role = "default"
            provider_voice_id = None

        # 2. LLM Story Generation
        _update_job(db, job, status="generating_story", progress=35, message="正在为宝贝创作专属适龄故事...")
        llm = get_llm_provider()
        draft = await llm.generate_story(
            child_name=child_name,
            age_group=age_group,
            theme=job.theme,
            custom_prompt=job.custom_prompt,
            narrator_role=voice.display_name if voice else "Momo 故事屋",
        )

        # 3. Output Safety Moderation
        _update_job(db, job, status="safety_check", progress=55, message="正在进行儿童内容安全审核...")
        output_check = check_story_output(
            title=draft.title,
            content_text=draft.content_text,
            blocked_keywords=blocked_keywords,
        )
        if not output_check.safe:
            _update_job(
                db,
                job,
                status="failed",
                progress=100,
                message="内容安全审核未通过",
                error=output_check.reason,
            )
            return

        # 4. TTS Audio Synthesis
        _update_job(db, job, status="synthesizing_audio", progress=75, message="正在合成温暖的声音故事音频...")
        story = Story(
            guardian_id=job.guardian_id,
            child_id=child.id if child else None,
            voice_profile_id=voice.id if voice else None,
            title=draft.title,
            subtitle=draft.subtitle,
            category=draft.category,
            age_group=age_group,
            cover_key=draft.cover_key,
            content_text=draft.content_text,
            narrator_label=narrator_label,
            is_parent_voice_synthesized=is_parent_synth,
            ai_disclosure_note=disclosure_note,
            audio_path="",
            duration_sec=20,
        )
        db.add(story)
        db.flush()

        tts = get_tts_provider()
        artifact = await tts.synthesize_story(
            story_id=story.id,
            text=draft.content_text,
            provider_voice_id=provider_voice_id,
            role=role,
            output_dir=settings.storage_path,
        )

        # 5. Audio Quality Check & Cache Persistence
        _update_job(db, job, status="quality_check", progress=92, message="正在进行音频质检与缓存...")
        audio_abs = settings.storage_path / artifact.audio_relpath
        if not audio_abs.exists() or audio_abs.stat().st_size < 512:
            db.rollback()
            _update_job(
                db,
                job,
                status="failed",
                progress=100,
                message="音频质检失败",
                error="合成的音频文件异常，请稍后重试。",
            )
            return

        story.audio_path = artifact.audio_relpath
        story.duration_sec = artifact.duration_sec
        db.add(story)
        db.commit()

        _update_job(
            db,
            job,
            status="completed",
            progress=100,
            message="专属故事已准备就绪！",
            story_id=story.id,
        )
    except Exception as exc:
        db.rollback()
        job = db.get(StoryGenerationJob, job_id)
        if job is not None:
            _update_job(
                db,
                job,
                status="failed",
                progress=100,
                message="故事生成遇到异常",
                error=str(exc)[:380],
            )
    finally:
        db.close()
