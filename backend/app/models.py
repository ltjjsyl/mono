from __future__ import annotations

import uuid
from datetime import datetime, timezone

from sqlalchemy import Boolean, DateTime, Float, ForeignKey, Integer, String, Text
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.database import Base


def _uuid() -> str:
    return str(uuid.uuid4())


def _utcnow() -> datetime:
    return datetime.now(timezone.utc)


class Guardian(Base):
    __tablename__ = "guardians"

    id: Mapped[str] = mapped_column(String(36), primary_key=True, default=_uuid)
    email: Mapped[str] = mapped_column(String(255), unique=True, index=True, nullable=False)
    display_name: Mapped[str] = mapped_column(String(100), nullable=False)
    password_hash: Mapped[str] = mapped_column(String(255), nullable=False)
    parent_pin_hash: Mapped[str] = mapped_column(String(255), nullable=False)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=_utcnow)

    consents: Mapped[list[ConsentRecord]] = relationship(
        back_populates="guardian", cascade="all, delete-orphan"
    )
    children: Mapped[list[ChildProfile]] = relationship(
        back_populates="guardian", cascade="all, delete-orphan"
    )
    voices: Mapped[list[VoiceProfile]] = relationship(
        back_populates="guardian", cascade="all, delete-orphan"
    )
    stories: Mapped[list[Story]] = relationship(
        back_populates="guardian", cascade="all, delete-orphan"
    )
    parental_control: Mapped[ParentalControl | None] = relationship(
        back_populates="guardian", uselist=False, cascade="all, delete-orphan"
    )
    usage_sessions: Mapped[list[UsageSession]] = relationship(
        back_populates="guardian", cascade="all, delete-orphan"
    )
    content_reports: Mapped[list[ContentReport]] = relationship(
        back_populates="guardian", cascade="all, delete-orphan"
    )


class ConsentRecord(Base):
    """Records explicit guardian consent for child data & privacy policy."""
    __tablename__ = "consent_records"

    id: Mapped[str] = mapped_column(String(36), primary_key=True, default=_uuid)
    guardian_id: Mapped[str] = mapped_column(String(36), ForeignKey("guardians.id", ondelete="CASCADE"), index=True)
    policy_version: Mapped[str] = mapped_column(String(50), nullable=False)
    child_privacy_accepted: Mapped[bool] = mapped_column(Boolean, default=True)
    ai_disclosure_accepted: Mapped[bool] = mapped_column(Boolean, default=True)
    data_minimization_accepted: Mapped[bool] = mapped_column(Boolean, default=True)
    accepted_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=_utcnow)

    guardian: Mapped[Guardian] = relationship(back_populates="consents")


class ChildProfile(Base):
    __tablename__ = "child_profiles"

    id: Mapped[str] = mapped_column(String(36), primary_key=True, default=_uuid)
    guardian_id: Mapped[str] = mapped_column(String(36), ForeignKey("guardians.id", ondelete="CASCADE"), index=True)
    nickname: Mapped[str] = mapped_column(String(60), nullable=False)
    age_group: Mapped[str] = mapped_column(String(20), nullable=False, default="3-4")  # "2-3", "3-4", "4-5"
    avatar_key: Mapped[str] = mapped_column(String(50), nullable=False, default="star_kid")
    interests_csv: Mapped[str] = mapped_column(String(500), nullable=False, default="恐龙,太空,森林")
    bedtime_target: Mapped[str] = mapped_column(String(10), nullable=False, default="20:30")
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=_utcnow)
    updated_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=_utcnow, onupdate=_utcnow)

    guardian: Mapped[Guardian] = relationship(back_populates="children")


class VoiceProfile(Base):
    """Parent / family member authorized voice clone profile.

    Lifecycle states:
    unrecorded -> recording -> processing -> ready <-> paused -> revoked
    """
    __tablename__ = "voice_profiles"

    id: Mapped[str] = mapped_column(String(36), primary_key=True, default=_uuid)
    guardian_id: Mapped[str] = mapped_column(String(36), ForeignKey("guardians.id", ondelete="CASCADE"), index=True)
    role: Mapped[str] = mapped_column(String(30), nullable=False)  # "dad", "mom", "family"
    display_name: Mapped[str] = mapped_column(String(80), nullable=False)  # e.g. "爸爸的声音"
    speaker_name: Mapped[str] = mapped_column(String(80), nullable=False)  # Actual voice owner name
    avatar_key: Mapped[str] = mapped_column(String(50), nullable=False, default="dad_avatar")
    status: Mapped[str] = mapped_column(String(30), nullable=False, default="unrecorded")

    # Recording & Quality metrics
    sample_audio_path: Mapped[str | None] = mapped_column(String(500), nullable=True)
    sample_transcript: Mapped[str | None] = mapped_column(Text, nullable=True)
    preview_audio_path: Mapped[str | None] = mapped_column(String(500), nullable=True)
    sample_duration_sec: Mapped[float | None] = mapped_column(Float, nullable=True)
    quality_score: Mapped[float | None] = mapped_column(Float, nullable=True)
    quality_feedback: Mapped[str | None] = mapped_column(String(300), nullable=True)

    # External or local provider voice model reference & extensible metadata JSON
    provider_name: Mapped[str] = mapped_column(String(50), nullable=False, default="mock")
    provider_voice_id: Mapped[str | None] = mapped_column(String(200), nullable=True)
    provider_metadata_json: Mapped[str] = mapped_column(Text, nullable=False, default="{}")

    # Compliance & Explicit Authorization
    consent_granted: Mapped[bool] = mapped_column(Boolean, default=False)
    consent_purpose: Mapped[str] = mapped_column(
        String(300),
        default="仅限本家庭账户内为孩子合成适龄故事与晚安留言音频，不用于任何外部用途或公共模型训练",
    )
    authorized_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True), nullable=True)
    revoked_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True), nullable=True)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=_utcnow)
    updated_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=_utcnow, onupdate=_utcnow)

    guardian: Mapped[Guardian] = relationship(back_populates="voices")
    audit_logs: Mapped[list[VoiceAuditLog]] = relationship(
        back_populates="voice", cascade="all, delete-orphan"
    )


class VoiceAuditLog(Base):
    """Immutable audit log of voice recording, authorization, pause, and revocation."""
    __tablename__ = "voice_audit_logs"

    id: Mapped[str] = mapped_column(String(36), primary_key=True, default=_uuid)
    voice_id: Mapped[str] = mapped_column(String(36), ForeignKey("voice_profiles.id", ondelete="CASCADE"), index=True)
    action: Mapped[str] = mapped_column(String(50), nullable=False)  # created, uploaded, authorized, paused, resumed, revoked
    actor: Mapped[str] = mapped_column(String(100), nullable=False)
    detail: Mapped[str] = mapped_column(String(500), nullable=False, default="")
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=_utcnow)

    voice: Mapped[VoiceProfile] = relationship(back_populates="audit_logs")


class Story(Base):
    __tablename__ = "stories"

    id: Mapped[str] = mapped_column(String(36), primary_key=True, default=_uuid)
    # Null guardian_id means built-in curated catalog story available to all families
    guardian_id: Mapped[str | None] = mapped_column(
        String(36), ForeignKey("guardians.id", ondelete="CASCADE"), nullable=True, index=True
    )
    child_id: Mapped[str | None] = mapped_column(
        String(36), ForeignKey("child_profiles.id", ondelete="SET NULL"), nullable=True
    )
    voice_profile_id: Mapped[str | None] = mapped_column(
        String(36), ForeignKey("voice_profiles.id", ondelete="SET NULL"), nullable=True
    )

    title: Mapped[str] = mapped_column(String(150), nullable=False)
    subtitle: Mapped[str] = mapped_column(String(250), nullable=False, default="")
    category: Mapped[str] = mapped_column(String(40), nullable=False, index=True)  # 推荐,冒险,睡前,成长,认知,恐龙,太空,森林,海洋
    age_group: Mapped[str] = mapped_column(String(20), nullable=False, default="3-4")
    cover_key: Mapped[str] = mapped_column(String(60), nullable=False, default="dino_adventure")
    content_text: Mapped[str] = mapped_column(Text, nullable=False)

    # Clear AI / synthesized voice attribution (compliance requirement)
    narrator_label: Mapped[str] = mapped_column(String(100), nullable=False, default="Momo 故事屋（AI 讲述）")
    is_parent_voice_synthesized: Mapped[bool] = mapped_column(Boolean, default=False)
    ai_disclosure_note: Mapped[str] = mapped_column(
        String(250),
        default="本故事音频由家长授权声音模型合成，非实时真人通话",
    )

    audio_path: Mapped[str] = mapped_column(String(500), nullable=False)
    duration_sec: Mapped[int] = mapped_column(Integer, nullable=False, default=300)
    is_favorite: Mapped[bool] = mapped_column(Boolean, default=False)
    is_blocked: Mapped[bool] = mapped_column(Boolean, default=False)
    last_position_sec: Mapped[int] = mapped_column(Integer, nullable=False, default=0)
    play_count: Mapped[int] = mapped_column(Integer, nullable=False, default=0)
    last_played_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True), nullable=True)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=_utcnow)

    guardian: Mapped[Guardian | None] = relationship(back_populates="stories")


class StoryGenerationJob(Base):
    """Tracks the full content pipeline:
    validating -> generating_story -> safety_check -> synthesizing_audio -> quality_check -> completed / failed
    """
    __tablename__ = "story_generation_jobs"

    id: Mapped[str] = mapped_column(String(36), primary_key=True, default=_uuid)
    guardian_id: Mapped[str] = mapped_column(String(36), ForeignKey("guardians.id", ondelete="CASCADE"), index=True)
    child_id: Mapped[str | None] = mapped_column(String(36), nullable=True)
    voice_profile_id: Mapped[str | None] = mapped_column(String(36), nullable=True)
    theme: Mapped[str] = mapped_column(String(60), nullable=False)
    custom_prompt: Mapped[str] = mapped_column(String(300), nullable=False, default="")
    age_group: Mapped[str] = mapped_column(String(20), nullable=False, default="3-4")

    status: Mapped[str] = mapped_column(String(40), nullable=False, default="validating")
    progress_percent: Mapped[int] = mapped_column(Integer, nullable=False, default=10)
    stage_message: Mapped[str] = mapped_column(String(200), nullable=False, default="正在校验输入与年龄约束...")
    story_id: Mapped[str | None] = mapped_column(String(36), nullable=True)
    error_message: Mapped[str | None] = mapped_column(String(400), nullable=True)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=_utcnow)
    updated_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=_utcnow, onupdate=_utcnow)


class SleepTrack(Base):
    __tablename__ = "sleep_tracks"

    id: Mapped[str] = mapped_column(String(36), primary_key=True, default=_uuid)
    title: Mapped[str] = mapped_column(String(120), nullable=False)
    subtitle: Mapped[str] = mapped_column(String(200), nullable=False)
    track_type: Mapped[str] = mapped_column(String(40), nullable=False)  # bedtime_story, lullaby, white_noise, ambient_music
    icon_key: Mapped[str] = mapped_column(String(50), nullable=False, default="moon_stars")
    audio_path: Mapped[str] = mapped_column(String(500), nullable=False)
    duration_sec: Mapped[int] = mapped_column(Integer, nullable=False, default=600)
    sort_order: Mapped[int] = mapped_column(Integer, nullable=False, default=0)


class ParentalControl(Base):
    __tablename__ = "parental_controls"

    id: Mapped[str] = mapped_column(String(36), primary_key=True, default=_uuid)
    guardian_id: Mapped[str] = mapped_column(
        String(36), ForeignKey("guardians.id", ondelete="CASCADE"), unique=True, index=True
    )
    daily_limit_minutes: Mapped[int] = mapped_column(Integer, nullable=False, default=60)
    allowed_start_time: Mapped[str] = mapped_column(String(10), nullable=False, default="07:00")
    allowed_end_time: Mapped[str] = mapped_column(String(10), nullable=False, default="21:30")
    allowed_themes_csv: Mapped[str] = mapped_column(
        String(500), nullable=False, default="恐龙,太空,森林,海洋,睡前,成长,认知,冒险"
    )
    blocked_keywords_csv: Mapped[str] = mapped_column(String(500), nullable=False, default="")
    require_parent_gate: Mapped[bool] = mapped_column(Boolean, default=True)
    # Visual direction choice: "starry_night" (A), "warm_storybook" (B), "cute_3d_pet" (C)
    visual_theme: Mapped[str] = mapped_column(String(40), nullable=False, default="starry_night")
    bedtime_fade_out_sec: Mapped[int] = mapped_column(Integer, nullable=False, default=30)
    updated_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=_utcnow, onupdate=_utcnow)

    guardian: Mapped[Guardian] = relationship(back_populates="parental_control")


class UsageSession(Base):
    __tablename__ = "usage_sessions"

    id: Mapped[str] = mapped_column(String(36), primary_key=True, default=_uuid)
    guardian_id: Mapped[str] = mapped_column(String(36), ForeignKey("guardians.id", ondelete="CASCADE"), index=True)
    child_id: Mapped[str | None] = mapped_column(String(36), nullable=True)
    content_type: Mapped[str] = mapped_column(String(30), nullable=False)  # story, sleep
    content_id: Mapped[str] = mapped_column(String(60), nullable=False)
    duration_sec: Mapped[int] = mapped_column(Integer, nullable=False, default=0)
    date_str: Mapped[str] = mapped_column(String(10), nullable=False, index=True)  # YYYY-MM-DD
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=_utcnow)

    guardian: Mapped[Guardian] = relationship(back_populates="usage_sessions")


class ContentReport(Base):
    __tablename__ = "content_reports"

    id: Mapped[str] = mapped_column(String(36), primary_key=True, default=_uuid)
    guardian_id: Mapped[str] = mapped_column(String(36), ForeignKey("guardians.id", ondelete="CASCADE"), index=True)
    story_id: Mapped[str] = mapped_column(String(36), nullable=False)
    reason: Mapped[str] = mapped_column(String(300), nullable=False)
    action_taken: Mapped[str] = mapped_column(String(50), nullable=False, default="blocked")
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=_utcnow)

    guardian: Mapped[Guardian] = relationship(back_populates="content_reports")
