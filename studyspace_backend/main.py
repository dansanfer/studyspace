from contextlib import asynccontextmanager
import os
from typing import Optional
from fastapi import Depends, FastAPI, HTTPException, Request, status
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel, EmailStr, Field
from sqlmodel import Session, delete, select

from database import get_session, init_db
from models import FocusSession, Subject, Task, User
from security import (
    clear_login_attempts,
    create_access_token,
    enforce_login_rate_limit,
    get_current_user,
    hash_password,
    record_failed_login,
    verify_password,
)


@asynccontextmanager
async def lifespan(_: FastAPI):
    init_db()
    yield


_docs_enabled = os.getenv("ENABLE_DOCS", "false").lower() == "true"

app = FastAPI(
    title="StudySpace API",
    lifespan=lifespan,
    docs_url="/docs" if _docs_enabled else None,
    redoc_url=None,
    openapi_url="/openapi.json" if _docs_enabled else None,
)

allowed_origins_raw = os.getenv("ALLOWED_ORIGINS", "")
allowed_origins = [
    o.strip() for o in allowed_origins_raw.split(",") if o.strip()
]

if allowed_origins:
    app.add_middleware(
        CORSMiddleware,
        allow_origins=allowed_origins,
        allow_credentials=True,
        allow_methods=["GET", "POST", "PUT", "PATCH", "DELETE", "OPTIONS"],
        allow_headers=["Authorization", "Content-Type"],
    )
else:
    app.add_middleware(
        CORSMiddleware,
        allow_origins=["*"],
        allow_credentials=False,
        allow_methods=["*"],
        allow_headers=["*"],
    )


@app.middleware("http")
async def add_security_headers(request: Request, call_next):
    response = await call_next(request)
    response.headers["X-Content-Type-Options"] = "nosniff"
    response.headers["X-Frame-Options"] = "DENY"
    response.headers["Referrer-Policy"] = "no-referrer"
    return response


# ---------------- SCHEMAS ----------------
class RegisterRequest(BaseModel):
    name: str = Field(min_length=2, max_length=100)
    email: EmailStr
    password: str = Field(min_length=8, max_length=128)
    course: str = Field(default="Geral", min_length=1, max_length=100)
    daily_goal_minutes: int = Field(default=120, ge=15, le=720)


class LoginRequest(BaseModel):
    email: EmailStr
    password: str = Field(min_length=1, max_length=128)


class ProfileUpdateRequest(BaseModel):
    name: str = Field(min_length=2, max_length=100)
    course: str = Field(min_length=1, max_length=100)
    daily_goal_minutes: int = Field(ge=15, le=720)


class PasswordChangeRequest(BaseModel):
    current_password: str = Field(min_length=1, max_length=128)
    new_password: str = Field(min_length=8, max_length=128)


class SubjectCreateRequest(BaseModel):
    name: str = Field(min_length=1, max_length=100)
    color: str = Field(default="terracotta", pattern="^(terracotta|sage|lilac)$")
    goal_hours: int = Field(default=20, ge=1, le=1000)
    focus_minutes: int = Field(default=25, ge=5, le=180)
    break_minutes: int = Field(default=5, ge=1, le=60)


class SubjectUpdateRequest(BaseModel):
    name: str = Field(min_length=1, max_length=100)
    color: str = Field(pattern="^(terracotta|sage|lilac)$")
    goal_hours: int = Field(ge=1, le=1000)
    focus_minutes: int = Field(ge=5, le=180)
    break_minutes: int = Field(ge=1, le=60)
    archived: bool = False


class TaskCreateRequest(BaseModel):
    title: str = Field(min_length=1, max_length=160)
    description: str = Field(default="", max_length=500)
    subject_id: Optional[int] = None
    subject_name: str = Field(default="Geral", min_length=1, max_length=100)
    due_label: str = Field(default="Hoje, 18:00", min_length=1, max_length=60)


class TaskUpdateRequest(BaseModel):
    title: str = Field(min_length=1, max_length=160)
    description: str = Field(default="", max_length=500)
    subject_id: Optional[int] = None
    subject_name: str = Field(default="Geral", min_length=1, max_length=100)
    due_label: str = Field(default="Hoje, 18:00", min_length=1, max_length=60)
    completed: bool = False


class TaskToggleRequest(BaseModel):
    completed: bool


class FocusSessionCreateRequest(BaseModel):
    subject_id: Optional[int] = None
    minutes: int = Field(ge=1, le=240)


def _user_dict(user: User) -> dict:
    return {
        "id": user.id,
        "name": user.name,
        "email": user.email,
        "course": user.course,
        "daily_goal_minutes": user.daily_goal_minutes,
    }


def _subject_dict(sub: Subject) -> dict:
    return {
        "id": sub.id,
        "name": sub.name,
        "color": sub.color,
        "goal_minutes": sub.goal_minutes,
        "studied_minutes": sub.studied_minutes,
        "focus_minutes": sub.focus_minutes,
        "break_minutes": sub.break_minutes,
        "archived": sub.archived,
    }


def _task_dict(task: Task) -> dict:
    return {
        "id": task.id,
        "subject_id": task.subject_id,
        "subject_name": task.subject_name,
        "title": task.title,
        "description": getattr(task, "description", "") or "",
        "due_label": task.due_label,
        "completed": task.completed,
    }


# ---------------- AUTH & PROFILE ----------------
@app.post("/auth/register", status_code=status.HTTP_201_CREATED)
def register(payload: RegisterRequest, session: Session = Depends(get_session)):
    email = payload.email.strip().lower()
    existing = session.exec(select(User).where(User.email == email)).first()
    if existing:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="Não foi possível concluir o cadastro com este e-mail.",
        )

    user = User(
        name=payload.name.strip(),
        email=email,
        password_hash=hash_password(payload.password),
        course=payload.course.strip(),
        daily_goal_minutes=payload.daily_goal_minutes,
    )
    session.add(user)
    session.commit()
    session.refresh(user)

    token = create_access_token(user.id)
    return {"access_token": token, "token_type": "bearer", "user": _user_dict(user)}


@app.post("/auth/login")
def login(
    payload: LoginRequest,
    request: Request,
    session: Session = Depends(get_session),
):
    email = payload.email.strip().lower()
    enforce_login_rate_limit(request, email)

    user = session.exec(select(User).where(User.email == email)).first()
    if not user or not verify_password(payload.password, user.password_hash):
        record_failed_login(request, email)
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="E-mail ou senha inválidos.",
        )

    if not user.is_active:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Conta desativada.",
        )

    clear_login_attempts(request, email)
    token = create_access_token(user.id)
    return {"access_token": token, "token_type": "bearer", "user": _user_dict(user)}


@app.get("/profile")
def read_profile(current_user: User = Depends(get_current_user)):
    return _user_dict(current_user)


@app.put("/profile")
def update_profile(
    payload: ProfileUpdateRequest,
    current_user: User = Depends(get_current_user),
    session: Session = Depends(get_session),
):
    current_user.name = payload.name.strip()
    current_user.course = payload.course.strip()
    current_user.daily_goal_minutes = payload.daily_goal_minutes
    session.add(current_user)
    session.commit()
    session.refresh(current_user)
    return _user_dict(current_user)


@app.put("/profile/password")
def change_password(
    payload: PasswordChangeRequest,
    current_user: User = Depends(get_current_user),
    session: Session = Depends(get_session),
):
    if not verify_password(payload.current_password, current_user.password_hash):
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Senha atual incorreta.",
        )

    current_user.password_hash = hash_password(payload.new_password)
    session.add(current_user)
    session.commit()
    return {"message": "Senha atualizada com sucesso."}


# ---------------- SUBJECTS ----------------
@app.get("/subjects")
def list_subjects(
    include_archived: bool = False,
    current_user: User = Depends(get_current_user),
    session: Session = Depends(get_session),
):
    stmt = select(Subject).where(Subject.user_id == current_user.id)
    if not include_archived:
        stmt = stmt.where(Subject.archived == False)  # noqa: E712
    stmt = stmt.order_by(Subject.id.desc())
    rows = session.exec(stmt).all()
    return [_subject_dict(r) for r in rows]


@app.post("/subjects", status_code=status.HTTP_201_CREATED)
def create_subject(
    payload: SubjectCreateRequest,
    current_user: User = Depends(get_current_user),
    session: Session = Depends(get_session),
):
    sub = Subject(
        user_id=current_user.id,
        name=payload.name.strip(),
        color=payload.color,
        goal_minutes=payload.goal_hours * 60,
        studied_minutes=0,
        focus_minutes=payload.focus_minutes,
        break_minutes=payload.break_minutes,
        archived=False,
    )
    session.add(sub)
    session.commit()
    session.refresh(sub)
    return _subject_dict(sub)


@app.put("/subjects/{subject_id}")
def update_subject(
    subject_id: int,
    payload: SubjectUpdateRequest,
    current_user: User = Depends(get_current_user),
    session: Session = Depends(get_session),
):
    sub = session.get(Subject, subject_id)
    if not sub or sub.user_id != current_user.id:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Disciplina não encontrada.",
        )

    sub.name = payload.name.strip()
    sub.color = payload.color
    sub.goal_minutes = payload.goal_hours * 60
    sub.focus_minutes = payload.focus_minutes
    sub.break_minutes = payload.break_minutes
    sub.archived = payload.archived
    session.add(sub)
    session.commit()
    session.refresh(sub)
    return _subject_dict(sub)


@app.delete("/subjects/{subject_id}", status_code=status.HTTP_204_NO_CONTENT)
def delete_subject(
    subject_id: int,
    current_user: User = Depends(get_current_user),
    session: Session = Depends(get_session),
):
    sub = session.get(Subject, subject_id)
    if not sub or sub.user_id != current_user.id:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Disciplina não encontrada.",
        )

    tasks = session.exec(
        select(Task).where(
            Task.user_id == current_user.id, Task.subject_id == subject_id
        )
    ).all()
    for t in tasks:
        t.subject_id = None
        session.add(t)

    sessions = session.exec(
        select(FocusSession).where(
            FocusSession.user_id == current_user.id,
            FocusSession.subject_id == subject_id,
        )
    ).all()
    for s in sessions:
        s.subject_id = None
        session.add(s)

    session.delete(sub)
    session.commit()


# ---------------- TASKS ----------------
@app.get("/tasks")
def list_tasks(
    current_user: User = Depends(get_current_user),
    session: Session = Depends(get_session),
):
    stmt = (
        select(Task)
        .where(Task.user_id == current_user.id)
        .order_by(Task.completed.asc(), Task.id.desc())
    )
    rows = session.exec(stmt).all()
    return [_task_dict(r) for r in rows]


@app.post("/tasks", status_code=status.HTTP_201_CREATED)
def create_task(
    payload: TaskCreateRequest,
    current_user: User = Depends(get_current_user),
    session: Session = Depends(get_session),
):
    resolved_subject_id: Optional[int] = None
    resolved_subject_name = payload.subject_name.strip()

    if payload.subject_id is not None:
        sub = session.get(Subject, payload.subject_id)
        if not sub or sub.user_id != current_user.id:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="Disciplina informada não encontrada.",
            )
        resolved_subject_id = sub.id
        resolved_subject_name = sub.name

    task = Task(
        user_id=current_user.id,
        subject_id=resolved_subject_id,
        subject_name=resolved_subject_name,
        title=payload.title.strip(),
        description=payload.description.strip(),
        due_label=payload.due_label.strip(),
        completed=False,
    )
    session.add(task)
    session.commit()
    session.refresh(task)
    return _task_dict(task)


@app.put("/tasks/{task_id}")
def update_task(
    task_id: int,
    payload: TaskUpdateRequest,
    current_user: User = Depends(get_current_user),
    session: Session = Depends(get_session),
):
    task = session.get(Task, task_id)
    if not task or task.user_id != current_user.id:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Entrega não encontrada.",
        )

    resolved_subject_id: Optional[int] = None
    resolved_subject_name = payload.subject_name.strip()

    if payload.subject_id is not None:
        sub = session.get(Subject, payload.subject_id)
        if not sub or sub.user_id != current_user.id:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="Disciplina informada não encontrada.",
            )
        resolved_subject_id = sub.id
        resolved_subject_name = sub.name

    task.title = payload.title.strip()
    if hasattr(task, "description"):
        task.description = payload.description.strip()
    task.subject_id = resolved_subject_id
    task.subject_name = resolved_subject_name
    task.due_label = payload.due_label.strip()
    task.completed = payload.completed
    session.add(task)
    session.commit()
    session.refresh(task)
    return _task_dict(task)


@app.patch("/tasks/{task_id}")
def toggle_task(
    task_id: int,
    payload: TaskToggleRequest,
    current_user: User = Depends(get_current_user),
    session: Session = Depends(get_session),
):
    task = session.get(Task, task_id)
    if not task or task.user_id != current_user.id:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Entrega não encontrada.",
        )

    task.completed = payload.completed
    session.add(task)
    session.commit()
    session.refresh(task)
    return _task_dict(task)


@app.delete("/tasks/{task_id}", status_code=status.HTTP_204_NO_CONTENT)
def delete_task(
    task_id: int,
    current_user: User = Depends(get_current_user),
    session: Session = Depends(get_session),
):
    task = session.get(Task, task_id)
    if not task or task.user_id != current_user.id:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Entrega não encontrada.",
        )

    session.delete(task)
    session.commit()


# ---------------- FOCUS SESSIONS & ACCOUNT RESET ----------------
@app.post("/focus-sessions", status_code=status.HTTP_201_CREATED)
def record_focus_session(
    payload: FocusSessionCreateRequest,
    current_user: User = Depends(get_current_user),
    session: Session = Depends(get_session),
):
    resolved_subject_id: Optional[int] = None
    if payload.subject_id is not None:
        sub = session.get(Subject, payload.subject_id)
        if not sub or sub.user_id != current_user.id:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="Disciplina não encontrada.",
            )
        sub.studied_minutes += payload.minutes
        session.add(sub)
        resolved_subject_id = sub.id

    focus_log = FocusSession(
        user_id=current_user.id,
        subject_id=resolved_subject_id,
        minutes=payload.minutes,
    )
    session.add(focus_log)
    session.commit()
    session.refresh(focus_log)

    all_sessions = session.exec(
        select(FocusSession).where(FocusSession.user_id == current_user.id)
    ).all()
    total_minutes = sum(s.minutes for s in all_sessions)

    return {
        "id": focus_log.id,
        "minutes": focus_log.minutes,
        "total_studied_minutes": total_minutes,
    }


@app.get("/metrics/summary")
def metrics_summary(
    current_user: User = Depends(get_current_user),
    session: Session = Depends(get_session),
):
    sessions = session.exec(
        select(FocusSession).where(FocusSession.user_id == current_user.id)
    ).all()
    total_minutes = sum(s.minutes for s in sessions)
    return {
        "total_studied_minutes": total_minutes,
        "total_sessions": len(sessions),
        "daily_goal_minutes": current_user.daily_goal_minutes,
    }


@app.delete("/account/data", status_code=status.HTTP_204_NO_CONTENT)
def delete_account_data(
    current_user: User = Depends(get_current_user),
    session: Session = Depends(get_session),
):
    session.exec(
        delete(FocusSession).where(FocusSession.user_id == current_user.id)
    )
    session.exec(delete(Task).where(Task.user_id == current_user.id))
    session.exec(delete(Subject).where(Subject.user_id == current_user.id))
    session.commit()