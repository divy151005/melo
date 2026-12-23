"""Lightweight, privacy-preserving account authentication for MELO.

MELO conversations remain anonymous: users never share email addresses with
chat partners. Accounts exist strictly for subscription ownership, billing
receipts, and cross-device entitlement restoration.
"""

from __future__ import annotations

import base64
import hashlib
import hmac
import logging
import os
import re
import secrets
import uuid
from datetime import timedelta
from typing import Any

import jwt
from fastapi import APIRouter, Depends, HTTPException, Request, status
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from pydantic import BaseModel, Field, field_validator

from db import db_connection, db_transaction, utc_now, utc_now_iso
from rate_limit import client_ip, rate_limiter

logger = logging.getLogger("melo.auth")

_EMAIL_RE = re.compile(r"^[^@\s]+@[^@\s]+\.[^@\s]+$")
_EPHEMERAL_SECRET = secrets.token_urlsafe(48)
_WARNED_EPHEMERAL = False
_bearer = HTTPBearer(auto_error=False)

router = APIRouter(prefix="/api/auth", tags=["auth"])


def _jwt_secret() -> str:
    global _WARNED_EPHEMERAL
    secret = os.getenv("MELO_JWT_SECRET", "").strip()
    if secret:
        return secret
    if not _WARNED_EPHEMERAL:
        _WARNED_EPHEMERAL = True
        logger.warning(
            "MELO_JWT_SECRET is not set; using an ephemeral secret. "
            "Set MELO_JWT_SECRET in production so login tokens survive restarts."
        )
    return _EPHEMERAL_SECRET


def _jwt_ttl_days() -> int:
    try:
        return max(1, int(os.getenv("MELO_JWT_TTL_DAYS", "30")))
    except ValueError:
        return 30


def hash_password(password: str) -> str:
    salt = secrets.token_bytes(16)
    derived = hashlib.scrypt(password.encode("utf-8"), salt=salt, n=2**14, r=8, p=1)
    return f"scrypt${base64.b64encode(salt).decode()}${base64.b64encode(derived).decode()}"


def verify_password(password: str, stored_hash: str) -> bool:
    try:
        algo, salt_b64, hash_b64 = stored_hash.split("$", 2)
        if algo != "scrypt":
            return False
        salt = base64.b64decode(salt_b64)
        expected = base64.b64decode(hash_b64)
        candidate = hashlib.scrypt(password.encode("utf-8"), salt=salt, n=2**14, r=8, p=1)
        return hmac.compare_digest(candidate, expected)
    except Exception:
        return False


def create_access_token(user_id: str, email: str) -> str:
    now = utc_now()
    payload = {
        "sub": user_id,
        "email": email,
        "iat": int(now.timestamp()),
        "exp": int((now + timedelta(days=_jwt_ttl_days())).timestamp()),
    }
    return jwt.encode(payload, _jwt_secret(), algorithm="HS256")


def decode_access_token(token: str) -> dict[str, Any]:
    try:
        return jwt.decode(token, _jwt_secret(), algorithms=["HS256"])
    except jwt.ExpiredSignatureError as exc:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Session expired. Please sign in again.",
        ) from exc
    except jwt.PyJWTError as exc:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid authentication token.",
        ) from exc


class AuthUser(BaseModel):
    id: str
    email: str
    created_at: str


class RegisterRequest(BaseModel):
    email: str = Field(..., min_length=5, max_length=254)
    password: str = Field(..., min_length=8, max_length=128)

    @field_validator("email")
    @classmethod
    def validate_email(cls, v: str) -> str:
        email = v.strip().lower()
        if not _EMAIL_RE.match(email):
            raise ValueError("Please enter a valid email address.")
        return email


class LoginRequest(BaseModel):
    email: str = Field(..., min_length=5, max_length=254)
    password: str = Field(..., min_length=1, max_length=128)

    @field_validator("email")
    @classmethod
    def normalize_email(cls, v: str) -> str:
        return v.strip().lower()


class AuthResponse(BaseModel):
    access_token: str
    token_type: str = "bearer"
    user: AuthUser


def get_current_user(
    credentials: HTTPAuthorizationCredentials | None = Depends(_bearer),
) -> AuthUser:
    if credentials is None or credentials.scheme.lower() != "bearer":
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Please sign in to manage your MELO Plus subscription.",
        )
    payload = decode_access_token(credentials.credentials)
    user_id = str(payload.get("sub") or "")
    if not user_id:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid authentication token.",
        )
    with db_connection() as conn:
        row = conn.execute(
            "SELECT id, email, created_at FROM users WHERE id = ?",
            (user_id,),
        ).fetchone()
    if row is None:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Account not found. Please sign in again.",
        )
    return AuthUser(id=row["id"], email=row["email"], created_at=row["created_at"])


@router.post("/register", response_model=AuthResponse, status_code=status.HTTP_201_CREATED)
async def register(req: RegisterRequest, request: Request) -> AuthResponse:
    rate_limiter.check(f"auth:register:{client_ip(request)}", max_requests=10, window_seconds=60)
    now = utc_now_iso()
    user_id = uuid.uuid4().hex
    pw_hash = hash_password(req.password)
    with db_connection() as conn:
        existing = conn.execute("SELECT id FROM users WHERE email = ?", (req.email,)).fetchone()
        if existing is not None:
            raise HTTPException(
                status_code=status.HTTP_409_CONFLICT,
                detail="An account with this email already exists. Try signing in instead.",
            )
        with db_transaction(conn):
            conn.execute(
                "INSERT INTO users (id, email, password_hash, created_at, updated_at) VALUES (?, ?, ?, ?, ?)",
                (user_id, req.email, pw_hash, now, now),
            )
    token = create_access_token(user_id, req.email)
    return AuthResponse(
        access_token=token,
        user=AuthUser(id=user_id, email=req.email, created_at=now),
    )


@router.post("/login", response_model=AuthResponse)
async def login(req: LoginRequest, request: Request) -> AuthResponse:
    rate_limiter.check(f"auth:login:{client_ip(request)}", max_requests=20, window_seconds=60)
    with db_connection() as conn:
        row = conn.execute(
            "SELECT id, email, password_hash, created_at FROM users WHERE email = ?",
            (req.email,),
        ).fetchone()
    if row is None or not verify_password(req.password, row["password_hash"]):
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Email or password didn't match. Please try again.",
        )
    token = create_access_token(row["id"], row["email"])
    return AuthResponse(
        access_token=token,
        user=AuthUser(id=row["id"], email=row["email"], created_at=row["created_at"]),
    )


@router.get("/me", response_model=AuthUser)
async def me(user: AuthUser = Depends(get_current_user)) -> AuthUser:
    return user
