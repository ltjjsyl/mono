from __future__ import annotations

import os
import tempfile
from pathlib import Path

import pytest
from fastapi.testclient import TestClient


@pytest.fixture(scope="session")
def client():
    tmp_dir = Path(tempfile.mkdtemp(prefix="momo_test_"))
    os.environ["MOMO_DATABASE_URL"] = f"sqlite:///{tmp_dir}/test_momo.db"
    os.environ["MOMO_STORAGE_DIR"] = str(tmp_dir / "media")
    os.environ["MOMO_LLM_PROVIDER"] = "mock"
    os.environ["MOMO_TTS_PROVIDER"] = "mock"

    # Import after env vars are set
    from app.main import app

    with TestClient(app) as test_client:
        yield test_client
