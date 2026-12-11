from __future__ import annotations

from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy.orm import Session

from app.database import get_db
from app.models import ChildProfile, Guardian
from app.schemas import ChildProfileCreate, ChildProfileResponse, ChildProfileUpdate
from app.security import get_current_guardian

router = APIRouter(prefix="/api/v1/children", tags=["Child Profiles"])


def _to_response(child: ChildProfile) -> ChildProfileResponse:
    interests = [item.strip() for item in child.interests_csv.split(",") if item.strip()]
    return ChildProfileResponse(
        id=child.id,
        nickname=child.nickname,
        age_group=child.age_group,
        avatar_key=child.avatar_key,
        interests=interests,
        bedtime_target=child.bedtime_target,
        created_at=child.created_at,
        updated_at=child.updated_at,
    )


@router.get("", response_model=list[ChildProfileResponse])
def list_children(guardian: Guardian = Depends(get_current_guardian), db: Session = Depends(get_db)):
    rows = (
        db.query(ChildProfile)
        .filter(ChildProfile.guardian_id == guardian.id)
        .order_by(ChildProfile.created_at.asc())
        .all()
    )
    return [_to_response(c) for c in rows]


@router.post("", response_model=ChildProfileResponse, status_code=status.HTTP_201_CREATED)
def create_child(
    req: ChildProfileCreate,
    guardian: Guardian = Depends(get_current_guardian),
    db: Session = Depends(get_db),
):
    child = ChildProfile(
        guardian_id=guardian.id,
        nickname=req.nickname.strip(),
        age_group=req.age_group,
        avatar_key=req.avatar_key,
        interests_csv=",".join(i.strip() for i in req.interests if i.strip()),
        bedtime_target=req.bedtime_target,
    )
    db.add(child)
    db.commit()
    db.refresh(child)
    return _to_response(child)


@router.patch("/{child_id}", response_model=ChildProfileResponse)
def update_child(
    child_id: str,
    req: ChildProfileUpdate,
    guardian: Guardian = Depends(get_current_guardian),
    db: Session = Depends(get_db),
):
    child = (
        db.query(ChildProfile)
        .filter(ChildProfile.id == child_id, ChildProfile.guardian_id == guardian.id)
        .first()
    )
    if child is None:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="孩子档案不存在")

    if req.nickname is not None:
        child.nickname = req.nickname.strip()
    if req.age_group is not None:
        child.age_group = req.age_group
    if req.avatar_key is not None:
        child.avatar_key = req.avatar_key
    if req.interests is not None:
        child.interests_csv = ",".join(i.strip() for i in req.interests if i.strip())
    if req.bedtime_target is not None:
        child.bedtime_target = req.bedtime_target

    db.add(child)
    db.commit()
    db.refresh(child)
    return _to_response(child)


@router.delete("/{child_id}", status_code=status.HTTP_204_NO_CONTENT)
def delete_child(
    child_id: str,
    guardian: Guardian = Depends(get_current_guardian),
    db: Session = Depends(get_db),
):
    child = (
        db.query(ChildProfile)
        .filter(ChildProfile.id == child_id, ChildProfile.guardian_id == guardian.id)
        .first()
    )
    if child is None:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="孩子档案不存在")
    db.delete(child)
    db.commit()
