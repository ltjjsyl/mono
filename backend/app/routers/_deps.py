from __future__ import annotations

from fastapi import Depends, Header, HTTPException, status

from app.config import settings
from app.models import Guardian
from app.security import decode_access_token, get_current_guardian


def media_url(relpath: str | None) -> str | None:
    if not relpath:
        return None
    clean = relpath.lstrip("/")
    return f"{settings.base_url.rstrip('/')}/media/{clean}"


def require_parent_gate(
    guardian: Guardian = Depends(get_current_guardian),
    x_parent_gate_token: str | None = Header(default=None, alias="X-Parent-Gate-Token"),
) -> Guardian:
    """Ensures sensitive actions (voice cloning, privacy/data deletion, parental controls)
    can only be invoked after passing adult parental gate verification.
    """
    if not x_parent_gate_token:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="此操作需要家长验证，请先完成家长门禁校验",
        )
    payload = decode_access_token(x_parent_gate_token)
    if not payload.get("parent_gate") or payload.get("sub") != guardian.id:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="家长验证令牌无效或不属于当前账号",
        )
    return guardian
