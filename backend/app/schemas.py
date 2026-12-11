from __future__ import annotations

from datetime import datetime
from typing import Literal

from pydantic import BaseModel, Field


# ---------- Auth & Guardian Consent ----------

class GuardianRegisterRequest(BaseModel):
    email: str = Field(..., min_length=5, max_length=255)
    display_name: str = Field(..., min_length=1, max_length=100)
    password: str = Field(..., min_length=6, max_length=128)
    parent_pin: str = Field(default="1234", min_length=4, max_length=8, pattern=r"^\d{4,8}$")
    accept_child_privacy: bool = True
    accept_ai_disclosure: bool = True
    accept_data_minimization: bool = True


class GuardianLoginRequest(BaseModel):
    email: str
    password: str


class GuardianResponse(BaseModel):
    id: str
    email: str
    display_name: str
    has_active_consent: bool
    consent_version: str | None = None
    created_at: datetime


class AuthTokenResponse(BaseModel):
    access_token: str
    token_type: str = "bearer"
    guardian: GuardianResponse


class ConsentSubmitRequest(BaseModel):
    child_privacy_accepted: bool = True
    ai_disclosure_accepted: bool = True
    data_minimization_accepted: bool = True


class ConsentResponse(BaseModel):
    id: str
    policy_version: str
    child_privacy_accepted: bool
    ai_disclosure_accepted: bool
    data_minimization_accepted: bool
    accepted_at: datetime


class ParentGateVerifyRequest(BaseModel):
    pin: str | None = None
    # Alternatively verify simple adult arithmetic challenge
    challenge_a: int | None = None
    challenge_b: int | None = None
    challenge_answer: int | None = None


class ParentGateVerifyResponse(BaseModel):
    verified: bool
    parent_gate_token: str
    expires_in_sec: int = 900


# ---------- Child Profile ----------

class ChildProfileCreate(BaseModel):
    nickname: str = Field(..., min_length=1, max_length=60)
    age_group: Literal["2-3", "3-4", "4-5"] = "3-4"
    avatar_key: str = "star_kid"
    interests: list[str] = Field(default_factory=lambda: ["恐龙", "太空", "森林"])
    bedtime_target: str = Field(default="20:30", pattern=r"^\d{2}:\d{2}$")


class ChildProfileUpdate(BaseModel):
    nickname: str | None = Field(default=None, min_length=1, max_length=60)
    age_group: Literal["2-3", "3-4", "4-5"] | None = None
    avatar_key: str | None = None
    interests: list[str] | None = None
    bedtime_target: str | None = Field(default=None, pattern=r"^\d{2}:\d{2}$")


class ChildProfileResponse(BaseModel):
    id: str
    nickname: str
    age_group: str
    avatar_key: str
    interests: list[str]
    bedtime_target: str
    created_at: datetime
    updated_at: datetime


# ---------- Voice Cloning & Authorization ----------

class VoiceProfileCreate(BaseModel):
    role: Literal["dad", "mom", "family"] = "dad"
    display_name: str = Field(..., min_length=1, max_length=80)
    speaker_name: str = Field(..., min_length=1, max_length=80)
    avatar_key: str = "dad_avatar"


class VoiceAuthorizationRequest(BaseModel):
    speaker_confirmed_identity: bool = True
    consent_granted: bool = True
    consent_purpose: str = (
        "仅限本家庭账户内为孩子合成适龄故事与晚安留言音频，不用于任何外部用途或公共模型训练"
    )


class VoiceQualityResult(BaseModel):
    passed: bool
    duration_sec: float
    rms_db: float
    silence_ratio: float
    score: float
    feedback: str


class VoiceAuditLogResponse(BaseModel):
    id: str
    action: str
    actor: str
    detail: str
    created_at: datetime


class VoiceProfileResponse(BaseModel):
    id: str
    role: str
    display_name: str
    speaker_name: str
    avatar_key: str
    status: str  # unrecorded, recording, processing, ready, paused, revoked
    sample_duration_sec: float | None = None
    quality_score: float | None = None
    quality_feedback: str | None = None
    preview_audio_url: str | None = None
    provider_name: str
    consent_granted: bool
    consent_purpose: str
    authorized_at: datetime | None = None
    revoked_at: datetime | None = None
    created_at: datetime
    audit_logs: list[VoiceAuditLogResponse] = Field(default_factory=list)


# ---------- Stories & Generation Pipeline ----------

class StoryGenerateRequest(BaseModel):
    child_id: str | None = None
    voice_profile_id: str | None = None
    theme: str = Field(..., min_length=1, max_length=60)
    custom_prompt: str = Field(default="", max_length=300)
    age_group: Literal["2-3", "3-4", "4-5"] = "3-4"


class StoryResponse(BaseModel):
    id: str
    title: str
    subtitle: str
    category: str
    age_group: str
    cover_key: str
    content_text: str
    narrator_label: str
    is_parent_voice_synthesized: bool
    ai_disclosure_note: str
    voice_profile_id: str | None = None
    audio_url: str
    duration_sec: int
    is_favorite: bool
    last_position_sec: int
    play_count: int
    last_played_at: datetime | None = None
    created_at: datetime


class StoryJobResponse(BaseModel):
    id: str
    status: str  # validating, generating_story, safety_check, synthesizing_audio, quality_check, completed, failed
    progress_percent: int
    stage_message: str
    story_id: str | None = None
    story: StoryResponse | None = None
    error_message: str | None = None
    created_at: datetime
    updated_at: datetime


class StoryProgressUpdate(BaseModel):
    position_sec: int = Field(..., ge=0)
    listened_delta_sec: int = Field(default=0, ge=0, le=3600)
    completed: bool = False


class StoryReportRequest(BaseModel):
    reason: str = Field(..., min_length=2, max_length=300)
    block_story: bool = True


# ---------- Sleep / Bedtime Space ----------

class SleepTrackResponse(BaseModel):
    id: str
    title: str
    subtitle: str
    track_type: str  # bedtime_story, lullaby, white_noise, ambient_music
    icon_key: str
    audio_url: str
    duration_sec: int


class SleepSessionLogRequest(BaseModel):
    child_id: str | None = None
    track_id: str
    duration_sec: int = Field(..., ge=0, le=7200)


# ---------- Parental Controls & Compliance ----------

class ParentalControlUpdate(BaseModel):
    daily_limit_minutes: int | None = Field(default=None, ge=10, le=240)
    allowed_start_time: str | None = Field(default=None, pattern=r"^\d{2}:\d{2}$")
    allowed_end_time: str | None = Field(default=None, pattern=r"^\d{2}:\d{2}$")
    allowed_themes: list[str] | None = None
    blocked_keywords: list[str] | None = None
    require_parent_gate: bool | None = None
    visual_theme: Literal["starry_night", "warm_storybook", "cute_3d_pet"] | None = None
    bedtime_fade_out_sec: int | None = Field(default=None, ge=5, le=120)


class ParentalControlResponse(BaseModel):
    daily_limit_minutes: int
    allowed_start_time: str
    allowed_end_time: str
    allowed_themes: list[str]
    blocked_keywords: list[str]
    require_parent_gate: bool
    visual_theme: str
    bedtime_fade_out_sec: int
    updated_at: datetime


class UsageStatusResponse(BaseModel):
    date: str
    used_minutes_today: float
    daily_limit_minutes: int
    remaining_minutes: float
    is_limit_reached: bool
    is_within_allowed_hours: bool
    allowed_window: str
    can_play: bool
    block_reason: str | None = None
