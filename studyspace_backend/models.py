from datetime import datetime, timezone
from typing import Optional
from sqlmodel import SQLModel, Field


def utc_now() -> datetime:
    return datetime.now(timezone.utc)


class User(SQLModel, table=True):
    __tablename__ = "users"

    id: Optional[int] = Field(default=None, primary_key=True)
    name: str = Field(max_length=100)
    email: str = Field(unique=True, index=True, max_length=160)
    password_hash: str = Field(max_length=255)
    course: str = Field(default="Geral", max_length=100)
    daily_goal_minutes: int = Field(default=120, ge=15, le=720)
    is_active: bool = Field(default=True)
    created_at: datetime = Field(default_factory=utc_now)


class Subject(SQLModel, table=True):
    __tablename__ = "subjects"

    id: Optional[int] = Field(default=None, primary_key=True)
    user_id: int = Field(foreign_key="users.id", index=True)
    name: str = Field(max_length=100)
    color: str = Field(default="terracotta", max_length=24)
    goal_minutes: int = Field(default=1200, ge=30, le=60000)
    studied_minutes: int = Field(default=0, ge=0)
    focus_minutes: int = Field(default=25, ge=5, le=180)
    break_minutes: int = Field(default=5, ge=1, le=60)
    archived: bool = Field(default=False)
    created_at: datetime = Field(default_factory=utc_now)


class Task(SQLModel, table=True):
    __tablename__ = "tasks"

    id: Optional[int] = Field(default=None, primary_key=True)
    user_id: int = Field(foreign_key="users.id", index=True)
    subject_id: Optional[int] = Field(default=None, foreign_key="subjects.id")
    subject_name: str = Field(default="Geral", max_length=100)
    title: str = Field(max_length=160)
    due_label: str = Field(default="Hoje, 18:00", max_length=60)
    completed: bool = Field(default=False)
    created_at: datetime = Field(default_factory=utc_now)


class FocusSession(SQLModel, table=True):
    __tablename__ = "focus_sessions"

    id: Optional[int] = Field(default=None, primary_key=True)
    user_id: int = Field(foreign_key="users.id", index=True)
    subject_id: Optional[int] = Field(default=None, foreign_key="subjects.id")
    minutes: int = Field(ge=1, le=240)
    completed_at: datetime = Field(default_factory=utc_now)