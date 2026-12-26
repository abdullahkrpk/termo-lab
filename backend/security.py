"""Sifre, token, challenge token ve OTP yardimcilari.

- Sifre: Argon2id.
- OTP/kod/token: yalniz SHA-256 hex ozeti DB'ye yazilir.
- E-posta: Unicode-aware `.strip().casefold()`.
- Challenge/reset token: HMAC imzali, kisa omurlu, DB'de ham tutulmaz.
"""

from __future__ import annotations

import base64
import hashlib
import hmac
import json
import math
import os
import secrets
import time
from collections import deque

from argon2 import PasswordHasher
from argon2.exceptions import VerifyMismatchError

SESSION_COOKIE = "ik_session"
SESSION_TTL_SECONDS = 7 * 24 * 3600
OTP_TTL_SECONDS = 600
OTP_MAX_ATTEMPTS = 5
RESEND_COOLDOWN_SECONDS = 60
CHALLENGE_TTL_SECONDS = 600
NON_PRODUCTION_ENVS = {"development", "dev", "test", "local"}
PLACEHOLDER_SECRET = "dev-only-change-me"
MIN_SECRET_LENGTH = 32

ACTIVE_TERMS_VERSION = os.environ.get("ACTIVE_TERMS_VERSION", "v1.0-2026-12")

# Fail-closed: ENV tanimsizsa uretim kabul edilir. Yalniz acikca development/
# test gibi ortamlarda dev kisa yollari acilir.
ENV_NAME = os.environ.get("ENV", "production").strip().lower()
IS_PRODUCTION = ENV_NAME not in NON_PRODUCTION_ENVS
ALLOW_DEV_OTP = (not IS_PRODUCTION) and os.environ.get("IK_DEV_OTP", "1") == "1"


def _resolve_token_secret() -> bytes:
    """Uretimde zayif/eksik anahtari acilista reddet; dev'de rastgele uret.

    Dev modda sabit 'dev-only-change-me' ASLA kullanilmaz; surec-ici rastgele
    anahtar sayesinde bilinen anahtarla token sahtelenemez.
    """
    if IS_PRODUCTION:
        secret = os.environ.get("IK_TOKEN_SECRET", "")
        if not secret or secret == PLACEHOLDER_SECRET or len(secret) < MIN_SECRET_LENGTH:
            raise RuntimeError(
                "IK_TOKEN_SECRET eksik veya zayif. Uretimde en az 32 karakterlik "
                "gizli bir anahtar tanimlayin (ENV=" + ENV_NAME + ")."
            )
        return secret.encode("utf-8")
    secret = os.environ.get("IK_TOKEN_SECRET")
    if secret and len(secret) >= MIN_SECRET_LENGTH:
        return secret.encode("utf-8")
    return secrets.token_bytes(32)


TOKEN_SECRET = _resolve_token_secret()

_hasher = PasswordHasher()
# Bilinmeyen e-postada da Argon2 maliyeti odetilerek zamanlama farki kapatilir.
DUMMY_PASSWORD_HASH = _hasher.hash(secrets.token_urlsafe(24))


def hash_password(password: str) -> str:
    return _hasher.hash(password)


def verify_password(password_hash: str | None, password: str) -> bool:
    if not password_hash:
        return False
    try:
        return _hasher.verify(password_hash, password)
    except VerifyMismatchError:
        return False
    except Exception:
        return False


def normalize_email(email: str) -> str:
    return email.strip().casefold()


def sha256_hex(value: str) -> str:
    return hashlib.sha256(value.encode("utf-8")).hexdigest()


def new_otp() -> str:
    return f"{secrets.randbelow(1_000_000):06d}"


def new_session_token() -> str:
    return secrets.token_urlsafe(32)


def constant_time_equal(left: str, right: str) -> bool:
    return secrets.compare_digest(left, right)


def normalize_confirm_phrase(value: str) -> str:
    """Turkce i/I katlamasi ile 'HESABIMI SIL' karsilastirmasi."""
    text = value.strip().upper().replace("İ", "I")
    return text


def sign_payload(payload: dict, ttl_seconds: int) -> str:
    body = dict(payload)
    body["exp"] = int(time.time()) + ttl_seconds
    raw = json.dumps(body, separators=(",", ":")).encode("utf-8")
    encoded = base64.urlsafe_b64encode(raw).decode().rstrip("=")
    signature = hmac.new(TOKEN_SECRET, encoded.encode(), hashlib.sha256).hexdigest()
    return f"{encoded}.{signature}"


def verify_payload(token: str) -> dict | None:
    if not token or "." not in token:
        return None
    encoded, signature = token.rsplit(".", 1)
    expected = hmac.new(TOKEN_SECRET, encoded.encode(), hashlib.sha256).hexdigest()
    if not constant_time_equal(expected, signature):
        return None
    try:
        padded = encoded + "=" * (-len(encoded) % 4)
        data = json.loads(base64.urlsafe_b64decode(padded.encode()))
    except Exception:
        return None
    if int(data.get("exp", 0)) < int(time.time()):
        return None
    return data


class RateLimiter:
    """Tek surec icin kayan pencere sinirlayici.

    Bellek buyumesini onlemek icin bos/eski anahtarlar periyodik olarak
    supurulur ve anahtar sayisi ust sinirla korunur.
    """

    MAX_KEYS = 4096
    SWEEP_THRESHOLD = 512

    def __init__(self, limit: int, window_seconds: int) -> None:
        self.limit = limit
        self.window = window_seconds
        self._events: dict[str, deque[float]] = {}

    def _sweep(self, now: float) -> None:
        stale = [key for key, bucket in self._events.items()
                 if not bucket or now - bucket[-1] > self.window]
        for key in stale:
            del self._events[key]
        if len(self._events) > self.MAX_KEYS:
            # En eski son olaya sahip anahtarlardan baslayarak kirp.
            ordered = sorted(self._events.items(), key=lambda item: item[1][-1])
            for key, _ in ordered[: len(self._events) - self.MAX_KEYS]:
                del self._events[key]

    def hit(self, key: str) -> bool:
        now = time.monotonic()
        if len(self._events) >= self.SWEEP_THRESHOLD:
            self._sweep(now)
        bucket = self._events.setdefault(key, deque())
        while bucket and now - bucket[0] > self.window:
            bucket.popleft()
        bucket.append(now)
        return len(bucket) > self.limit

    def reset(self, key: str) -> None:
        self._events.pop(key, None)

    def clear(self) -> None:
        self._events.clear()


class CooldownTracker:
    """Per-(amac, e-posta) gonderim sogumasi; DB'de hesap olmasa da calisir."""

    MAX_KEYS = 4096

    def __init__(self, seconds: int) -> None:
        self.seconds = seconds
        self._marks: dict[str, float] = {}

    def _key(self, purpose: str, email: str) -> str:
        return f"{purpose}|{normalize_email(email)}"

    def remaining(self, purpose: str, email: str) -> int:
        stamp = self._marks.get(self._key(purpose, email))
        if stamp is None:
            return 0
        elapsed = time.monotonic() - stamp
        if elapsed >= self.seconds:
            self._marks.pop(self._key(purpose, email), None)
            return 0
        return max(1, math.ceil(self.seconds - elapsed))

    def mark(self, purpose: str, email: str) -> None:
        if len(self._marks) > self.MAX_KEYS:
            now = time.monotonic()
            for key in [k for k, v in self._marks.items() if now - v >= self.seconds]:
                self._marks.pop(key, None)
        self._marks[self._key(purpose, email)] = time.monotonic()

    def clear(self) -> None:
        self._marks.clear()


login_limiter = RateLimiter(limit=8, window_seconds=300)
register_limiter = RateLimiter(limit=20, window_seconds=3600)
otp_limiter = RateLimiter(limit=20, window_seconds=600)
resend_cooldown = CooldownTracker(RESEND_COOLDOWN_SECONDS)
# Geriye uyumlu takma ad.
resend_limiter = resend_cooldown


def resend_remaining(purpose: str, email: str) -> int:
    return resend_cooldown.remaining(purpose, email)


def mark_resend(purpose: str, email: str) -> None:
    resend_cooldown.mark(purpose, email)
