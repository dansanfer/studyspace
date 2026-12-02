import os
import time
from collections import defaultdict, deque
from datetime import datetime, timedelta, timezone
import bcrypt
from fastapi import Depends, HTTPException, Request, status
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from jose import JWTError, jwt
from sqlmodel import Session, select

from database import get_session
from models import User

_DEV_FALLBACK_SECRET = "dev-only-change-in-production-min-32-chars"
SECRET_KEY = os.getenv("STUDYSPACE_JWT_SECRET", _DEV_FALLBACK_SECRET)
ENV = os.getenv("ENV", "development").lower()

if ENV == "production" and (
    SECRET_KEY == _DEV_FALLBACK_SECRET or len(SECRET_KEY) < 32
):
    raise RuntimeError(
        "Defina STUDYSPACE_JWT_SECRET com pelo menos 32 caracteres em produção."
    )

ALGORITHM = "HS256"
ACCESS_TOKEN_EXPIRE_MINUTES = int(os.getenv("ACCESS_TOKEN_EXPIRE_MINUTES", "720"))

bearer_scheme = HTTPBearer(auto_error=False)

# Rate limit simples em memória por chave (IP + e-mail) para login
_login_attempts: dict[str, deque[float]] = defaultdict(deque)
_MAX_ATTEMPTS = 8
_WINDOW_SECONDS = 300


def _extract_client_ip(request: Request) -> str:
    forwarded_for = request.headers.get("x-forwarded-for", "").strip()
    if forwarded_for:
        first_ip = forwarded_for.split(",")[0].strip()
        if first_ip:
            return first_ip[:64]
    return request.client.host if request.client else "unknown"


def hash_password(password: str) -> str:
    pw_bytes = password.encode("utf-8")[:72]
    return bcrypt.hashpw(pw_bytes, bcrypt.gensalt()).decode("utf-8")


def verify_password(plain_password: str, password_hash: str) -> bool:
    try:
        pw_bytes = plain_password.encode("utf-8")[:72]
        return bcrypt.checkpw(pw_bytes, password_hash.encode("utf-8"))
    except Exception:
        return False


def create_access_token(user_id: int) -> str:
    expire = datetime.now(timezone.utc) + timedelta(
        minutes=ACCESS_TOKEN_EXPIRE_MINUTES
    )
    payload = {
        "sub": str(user_id),
        "exp": expire,
        "iat": datetime.now(timezone.utc),
    }
    return jwt.encode(payload, SECRET_KEY, algorithm=ALGORITHM)


def enforce_login_rate_limit(request: Request, email: str) -> None:
    client_ip = _extract_client_ip(request)
    key = f"{client_ip}:{email.strip().lower()}"
    now = time.monotonic()
    q = _login_attempts[key]
    while q and (now - q[0]) > _WINDOW_SECONDS:
        q.popleft()
    if not q:
        _login_attempts.pop(key, None)
        return
    if len(q) >= _MAX_ATTEMPTS:
        raise HTTPException(
            status_code=status.HTTP_429_TOO_MANY_REQUESTS,
            detail="Muitas tentativas de login. Aguarde alguns minutos.",
        )


def record_failed_login(request: Request, email: str) -> None:
    client_ip = _extract_client_ip(request)
    key = f"{client_ip}:{email.strip().lower()}"
    _login_attempts[key].append(time.monotonic())


def clear_login_attempts(request: Request, email: str) -> None:
    client_ip = _extract_client_ip(request)
    key = f"{client_ip}:{email.strip().lower()}"
    _login_attempts.pop(key, None)


def get_current_user(
    credentials: HTTPAuthorizationCredentials | None = Depends(bearer_scheme),
    session: Session = Depends(get_session),
) -> User:
    if not credentials or credentials.scheme.lower() != "bearer":
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Autenticação necessária",
            headers={"WWW-Authenticate": "Bearer"},
        )
    try:
        payload = jwt.decode(
            credentials.credentials, SECRET_KEY, algorithms=[ALGORITHM]
        )
        sub = payload.get("sub")
        if sub is None:
            raise HTTPException(
                status_code=status.HTTP_401_UNAUTHORIZED,
                detail="Token inválido",
            )
        user_id = int(sub)
    except (JWTError, ValueError):
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Token expirado ou inválido",
        )

    user = session.exec(select(User).where(User.id == user_id)).first()
    if not user or not user.is_active:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Conta inativa ou inexistente",
        )
    return user