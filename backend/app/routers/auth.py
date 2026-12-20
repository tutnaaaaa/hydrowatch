import base64
import hashlib
import hmac
import json
import os
import secrets
from typing import Optional

from fastapi import APIRouter, Header, HTTPException
from app.database import get_db
from app.schemas import AuthResponse, LoginIn, RegisterIn, UserOut

router = APIRouter(prefix="/api/v1/auth", tags=["auth"])

AUTH_SECRET = os.getenv("AUTH_SECRET", "hydrowatch-dev-secret-change-in-prod")


def _hash_password(password: str) -> str:
    salt = secrets.token_hex(16)
    dk = hashlib.pbkdf2_hmac("sha256", password.encode("utf-8"), salt.encode("utf-8"), 100_000)
    return f"{salt}${dk.hex()}"


def _verify_password(password: str, stored_hash: str) -> bool:
    try:
        salt, hex_dk = stored_hash.split("$", 1)
    except ValueError:
        return False
    dk = hashlib.pbkdf2_hmac("sha256", password.encode("utf-8"), salt.encode("utf-8"), 100_000)
    return hmac.compare_digest(dk.hex(), hex_dk)


def _create_token(user_id: str) -> str:
    payload = json.dumps({"sub": user_id, "nonce": secrets.token_hex(6)}).encode("utf-8")
    b64_payload = base64.urlsafe_b64encode(payload).decode("utf-8").rstrip("=")
    sig = hmac.new(AUTH_SECRET.encode("utf-8"), b64_payload.encode("utf-8"), hashlib.sha256).hexdigest()
    return f"{b64_payload}.{sig}"


def parse_token(token: str) -> Optional[str]:
    try:
        b64_payload, sig = token.split(".", 1)
        expected_sig = hmac.new(
            AUTH_SECRET.encode("utf-8"), b64_payload.encode("utf-8"), hashlib.sha256
        ).hexdigest()
        if not hmac.compare_digest(sig, expected_sig):
            return None
        padded = b64_payload + "=" * (-len(b64_payload) % 4)
        data = json.loads(base64.urlsafe_b64decode(padded).decode("utf-8"))
        return str(data.get("sub")) if data.get("sub") else None
    except Exception:
        return None


def get_current_user_id(
    authorization: Optional[str] = Header(default=None),
    x_user_id: Optional[str] = Header(default=None),
) -> str:
    if authorization and authorization.lower().startswith("bearer "):
        token = authorization.split(" ", 1)[1].strip()
        user_id = parse_token(token)
        if user_id:
            return user_id
        raise HTTPException(status_code=401, detail="Sesi login tidak valid atau kedaluwarsa.")

    if x_user_id and x_user_id.strip():
        return x_user_id.strip()

    raise HTTPException(status_code=401, detail="Silakan masuk terlebih dahulu.")


@router.post("/register", response_model=AuthResponse)
def register(payload: RegisterIn):
    nama = payload.nama.strip()
    email = payload.email.strip().lower()
    no_hp = payload.no_hp.strip() if payload.no_hp else None
    password = payload.password

    if len(nama) < 2:
        raise HTTPException(status_code=422, detail="Nama minimal 2 karakter.")
    if "@" not in email or "." not in email.split("@")[-1]:
        raise HTTPException(status_code=422, detail="Format email tidak valid.")
    if len(password) < 4:
        raise HTTPException(status_code=422, detail="Password minimal 4 karakter.")

    with get_db() as conn:
        with conn.cursor() as cur:
            cur.execute("select id from public.users where lower(email) = %s", (email,))
            if cur.fetchone():
                raise HTTPException(status_code=409, detail="Email sudah terdaftar.")

            pw_hash = _hash_password(password)
            cur.execute(
                """
                insert into public.users (nama, email, no_hp, password_hash)
                values (%s, %s, %s, %s)
                returning id, nama, email, no_hp
                """,
                (nama, email, no_hp, pw_hash),
            )
            user = cur.fetchone()
            user_id = str(user["id"])
            return AuthResponse(
                user=UserOut(
                    id=user_id,
                    nama=user["nama"],
                    email=user["email"],
                    no_hp=user["no_hp"],
                ),
                token=_create_token(user_id),
            )


@router.post("/login", response_model=AuthResponse)
def login(payload: LoginIn):
    identifier = payload.identifier.strip()
    password = payload.password

    if not identifier:
        raise HTTPException(status_code=422, detail="Nama atau Email wajib diisi.")
    if not password:
        raise HTTPException(status_code=422, detail="Password wajib diisi.")

    with get_db() as conn:
        with conn.cursor() as cur:
            cur.execute(
                """
                select id, nama, email, no_hp, password_hash
                from public.users
                where lower(email) = lower(%s) or lower(nama) = lower(%s)
                limit 1
                """,
                (identifier, identifier),
            )
            user = cur.fetchone()
            if not user or not _verify_password(password, user["password_hash"]):
                raise HTTPException(
                    status_code=401,
                    detail="Nama/Email atau Password salah.",
                )

            user_id = str(user["id"])
            return AuthResponse(
                user=UserOut(
                    id=user_id,
                    nama=user["nama"],
                    email=user["email"],
                    no_hp=user["no_hp"],
                ),
                token=_create_token(user_id),
            )