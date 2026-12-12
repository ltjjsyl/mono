from __future__ import annotations

from contextlib import asynccontextmanager

from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware
from fastapi.staticfiles import StaticFiles

from app.config import settings
from app.database import Base, SessionLocal, engine
from app.routers import auth, children, parental, sleep, stories, voices
from app.services.seed import ensure_seed_data


@asynccontextmanager
async def lifespan(_app: FastAPI):
    Base.metadata.create_all(bind=engine)
    db = SessionLocal()
    try:
        ensure_seed_data(db)
    finally:
        db.close()
    yield


app = FastAPI(
    title="Momo AI Family Voice Companion API",
    description="P0 MVP Backend for Momo (iOS SwiftUI + FastAPI): Guardian Consent, Child Profiles, Authorized Parent Voice Cloning, Safe AI Story Generation, Bedtime Space, and Parental Controls.",
    version="0.1.0-p0",
    lifespan=lifespan,
)

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

# Mount generated/uploaded audio files for iOS AVPlayer streaming
app.mount("/media", StaticFiles(directory=str(settings.storage_path)), name="media")

app.include_router(auth.router)
app.include_router(children.router)
app.include_router(voices.router)
app.include_router(stories.router)
app.include_router(sleep.router)
app.include_router(parental.router)


from app.providers.registry import list_registered_llm_providers, list_registered_tts_providers


@app.get("/health", tags=["System"])
def health():
    return {
        "status": "ok",
        "service": "momo-backend",
        "version": "0.1.0-p0",
        "llm_provider": settings.llm_provider,
        "tts_provider": settings.tts_provider,
        "registered_llm_providers": list_registered_llm_providers(),
        "registered_tts_providers": list_registered_tts_providers(),
    }
