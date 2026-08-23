from __future__ import annotations

import sys
from pathlib import Path

import pytest


ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "kiosk" / "service"))
sys.path.insert(0, str(ROOT / "biometric-core" / "src"))
sys.path.insert(0, str(ROOT / "SFG_Registration_Core_v1" / "src"))

from app.biometric_adapter import CaptureMatchResult
from app.contracts import CaptureStatus, LivenessStatus, MatchStatus
from app.repositories import MemoryAuditWriter, MemoryPinVerifier, MemoryRepository
from app.settings import Settings
from app.template_crypto import TemplateCipher


class FakeBiometricGateway:
    def __init__(self, result: CaptureMatchResult | None = None):
        self.result = result or CaptureMatchResult(
            CaptureStatus.READY, LivenessStatus.LIVE, MatchStatus.CONFIRMED, "citizen-test-1"
        )

    async def capture_and_match(self, image: bytes, content_type: str | None) -> CaptureMatchResult:
        assert image
        assert content_type == "image/jpeg"
        return self.result


@pytest.fixture
def settings() -> Settings:
    return Settings(pin_max_attempts=3, session_timeout_seconds=90)


@pytest.fixture
def memory_repository() -> MemoryRepository:
    return MemoryRepository()


@pytest.fixture
def template_cipher() -> TemplateCipher:
    return TemplateCipher("MDEyMzQ1Njc4OWFiY2RlZjAxMjM0NTY3ODlhYmNkZWY=")


@pytest.fixture
def jpeg_bytes() -> bytes:
    import cv2
    import numpy as np

    ok, encoded = cv2.imencode(".jpg", np.zeros((32, 32, 3), dtype=np.uint8))
    assert ok
    return encoded.tobytes()


@pytest.fixture
def service_dependencies(settings, memory_repository):
    from app.main import create_app

    audit = MemoryAuditWriter()
    app = create_app(
        settings,
        sessions=memory_repository,
        biometric=FakeBiometricGateway(),
        pin_verifier=MemoryPinVerifier({"citizen-test-1": "test-pin"}),
        audit_writer=audit,
    )
    return app, memory_repository, audit
