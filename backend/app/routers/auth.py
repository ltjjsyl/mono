from __future__ import annotations

from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy.orm import Session

from app.config import settings
from app.database import get_db
from app.models import ConsentRecord, Guardian, ParentalControl, VoiceProfile
from app.schemas import (
    AuthTokenResponse,
    ConsentResponse,
    ConsentSubmitRequest,
    GuardianLoginRequest,
    GuardianRegisterRequest,
    GuardianResponse,
    ParentGateVerifyRequest,
    ParentGateVerifyResponse,
)
from app.security import (
    create_access_token,
    create_parent_gate_token,
    get_current_guardian,
    hash_secret,
    verify_secret,
)

router = APIRouter(prefix="/api/v1/auth", tags=["Auth & Guardian Consent"])


def _guardian_to_response(guardian: Guardian, db: Session) -> GuardianResponse:
    latest_consent = (
        db.query(ConsentRecord)
        .filter(ConsentRecord.guardian_id == guardian.id)
        .order_by(ConsentRecord.accepted_at.desc())
        .first()
    )
    return GuardianResponse(
        id=guardian.id,
        email=guardian.email,
        display_name=guardian.display_name,
        has_active_consent=bool(
            latest_consent
            and latest_consent.child_privacy_accepted
            and latest_consent.ai_disclosure_accepted
        ),
        consent_version=latest_consent.policy_version if latest_consent else None,
        created_at=guardian.created_at,
    )


@router.post("/register", response_model=AuthTokenResponse, status_code=status.HTTP_201_CREATED)
def register_guardian(req: GuardianRegisterRequest, db: Session = Depends(get_db)):
    normalized_email = req.email.strip().lower()
    if db.query(Guardian).filter(Guardian.email == normalized_email).first():
        raise HTTPException(status_code=status.HTTP_409_CONFLICT, detail="该邮箱已注册，请直接登录")

    if not (req.accept_child_privacy and req.accept_ai_disclosure and req.accept_data_minimization):
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="必须由法定监护人明确同意儿童隐私保护、AI 身份透明说明与数据最小化原则后方可注册",
        )

    guardian = Guardian(
        email=normalized_email,
        display_name=req.display_name.strip(),
        password_hash=hash_secret(req.password),
        parent_pin_hash=hash_secret(req.parent_pin),
    )
    db.add(guardian)
    db.flush()

    # Record initial guardian consent
    consent = ConsentRecord(
        guardian_id=guardian.id,
        policy_version=settings.consent_version,
        child_privacy_accepted=req.accept_child_privacy,
        ai_disclosure_accepted=req.accept_ai_disclosure,
        data_minimization_accepted=req.accept_data_minimization,
    )
    db.add(consent)

    # Create default parental control settings
    db.add(ParentalControl(guardian_id=guardian.id))

    # Pre-create unrecorded Dad & Mom voice slots for guided onboarding
    db.add(
        VoiceProfile(
            guardian_id=guardian.id,
            role="dad",
            display_name="爸爸的声音",
            speaker_name="爸爸",
            avatar_key="dad_avatar",
            status="unrecorded",
        )
    )
    db.add(
        VoiceProfile(
            guardian_id=guardian.id,
            role="mom",
            display_name="妈妈的声音",
            speaker_name="妈妈",
            avatar_key="mom_avatar",
            status="unrecorded",
        )
    )
    db.commit()
    db.refresh(guardian)

    return AuthTokenResponse(
        access_token=create_access_token(guardian.id),
        guardian=_guardian_to_response(guardian, db),
    )


@router.post("/login", response_model=AuthTokenResponse)
def login_guardian(req: GuardianLoginRequest, db: Session = Depends(get_db)):
    guardian = db.query(Guardian).filter(Guardian.email == req.email.strip().lower()).first()
    if guardian is None or not verify_secret(req.password, guardian.password_hash):
        raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="邮箱或密码不正确")
    return AuthTokenResponse(
        access_token=create_access_token(guardian.id),
        guardian=_guardian_to_response(guardian, db),
    )


@router.get("/me", response_model=GuardianResponse)
def get_me(guardian: Guardian = Depends(get_current_guardian), db: Session = Depends(get_db)):
    return _guardian_to_response(guardian, db)


@router.post("/consent", response_model=ConsentResponse, status_code=status.HTTP_201_CREATED)
def submit_consent(
    req: ConsentSubmitRequest,
    guardian: Guardian = Depends(get_current_guardian),
    db: Session = Depends(get_db),
):
    if not (req.child_privacy_accepted and req.ai_disclosure_accepted and req.data_minimization_accepted):
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="需完整勾选监护人隐私与合规同意项")
    record = ConsentRecord(
        guardian_id=guardian.id,
        policy_version=settings.consent_version,
        child_privacy_accepted=req.child_privacy_accepted,
        ai_disclosure_accepted=req.ai_disclosure_accepted,
        data_minimization_accepted=req.data_minimization_accepted,
    )
    db.add(record)
    db.commit()
    db.refresh(record)
    return ConsentResponse(
        id=record.id,
        policy_version=record.policy_version,
        child_privacy_accepted=record.child_privacy_accepted,
        ai_disclosure_accepted=record.ai_disclosure_accepted,
        data_minimization_accepted=record.data_minimization_accepted,
        accepted_at=record.accepted_at,
    )


@router.post("/parent-gate/verify", response_model=ParentGateVerifyResponse)
def verify_parent_gate(
    req: ParentGateVerifyRequest,
    guardian: Guardian = Depends(get_current_guardian),
):
    verified = False
    if req.pin is not None:
        verified = verify_secret(req.pin, guardian.parent_pin_hash)
    elif (
        req.challenge_a is not None
        and req.challenge_b is not None
        and req.challenge_answer is not None
        and 10 <= req.challenge_a <= 99
        and 2 <= req.challenge_b <= 9
    ):
        # Multiplication / two-digit adult check (unsuitable for ages 2-5)
        verified = (req.challenge_a * req.challenge_b) == req.challenge_answer

    if not verified:
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="家长验证未通过，请重新输入")

    return ParentGateVerifyResponse(
        verified=True,
        parent_gate_token=create_parent_gate_token(guardian.id),
        expires_in_sec=900,
    )
