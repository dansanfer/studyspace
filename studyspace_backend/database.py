import os
from pathlib import Path
from sqlmodel import SQLModel, Session, create_engine


def _resolve_database_url() -> str:
    env_url = os.getenv("DATABASE_URL", "").strip()
    if env_url:
        if env_url.startswith("postgres://"):
            return env_url.replace("postgres://", "postgresql://", 1)
        return env_url

    # No Railway, monte um Volume em /data e defina SQLITE_PATH=/data/studyspace.db
    sqlite_path_raw = os.getenv("SQLITE_PATH", "./studyspace.db").strip()
    sqlite_path = Path(sqlite_path_raw)
    if sqlite_path.parent and str(sqlite_path.parent) not in ("", "."):
        sqlite_path.parent.mkdir(parents=True, exist_ok=True)

    return f"sqlite:///{sqlite_path.as_posix()}"


DATABASE_URL = _resolve_database_url()

connect_args = (
    {"check_same_thread": False} if DATABASE_URL.startswith("sqlite") else {}
)

engine = create_engine(
    DATABASE_URL,
    connect_args=connect_args,
    pool_pre_ping=True,
)


def init_db() -> None:
    SQLModel.metadata.create_all(engine)


def get_session():
    with Session(engine) as session:
        yield session