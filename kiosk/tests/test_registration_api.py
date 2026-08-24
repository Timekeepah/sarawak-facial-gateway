from __future__ import annotations

import numpy as np
from fastapi.testclient import TestClient

from app.main import create_app
from app.registration import RegistrationService
from app.settings import Settings
from sfg_biometric_core import CAPTURE_READY, PAD_LIVE
from sfg_biometric_core.compatibility import DEFAULT_FINGERPRINT
from sfg_biometric_core.pipeline import PipelineResult
from sfg_biometric_core.sface import SFaceTemplate


class FakeAuthVerifier:
    async def require_citizen(self, access_token: str, publishable_key: str) -> str:
        if access_token != "valid-token" or publishable_key != "public-key":
            raise PermissionError("AUTH_INVALID")
        return "00000000-0000-0000-0000-000000000001"


class FakeRegistrationCore:
    class Biometric:
        def process_frame(self, frame):
            assert frame is not None
            template = SFaceTemplate.from_array(
                np.ones((1, 128), dtype=np.float32),
                fingerprint=DEFAULT_FINGERPRINT,
            )
            return PipelineResult(CAPTURE_READY, PAD_LIVE, template=template)

    biometric = Biometric()

    def scan_ic(self, image_bytes: bytes, media_type: str):
        assert image_bytes.startswith(b"\x89PNG")
        assert media_type == "image/png"
        return {"full_name": "ALICE TAN", "ic": "900101-01-1234", "requires_confirmation": True}


class FakeRegistrationRepository:
    def __init__(self):
        self.consented: list[str] = []
        self.templates: list[tuple[str, object, str]] = []
        self.pins: list[tuple[str, str]] = []
        self.details: list[tuple[str, str, str]] = []

    async def grant_consent(self, citizen_id: str) -> None:
        self.consented.append(citizen_id)

    async def confirm_identity_details(self, citizen_id: str, full_name: str, ic: str) -> None:
        self.details.append((citizen_id, full_name, ic))

    async def save_protected_template(self, citizen_id: str, encrypted, encryption_version: str) -> str:
        self.templates.append((citizen_id, encrypted, encryption_version))
        return "10000000-0000-0000-0000-000000000001"

    async def set_pin_and_complete(self, citizen_id: str, pin: str) -> None:
        self.pins.append((citizen_id, pin))


def _client(template_cipher) -> tuple[TestClient, FakeRegistrationRepository]:
    repository = FakeRegistrationRepository()
    registration = RegistrationService(
        core=FakeRegistrationCore(),
        auth=FakeAuthVerifier(),
        repository=repository,
        cipher=template_cipher,
        encryption_version="sfg-aesgcm-v1",
    )
    app = create_app(
        Settings(pin_max_attempts=3, session_timeout_seconds=90),
        registration=registration,
    )
    return TestClient(app, raise_server_exceptions=False), repository


def _auth_headers(content_type: str = "application/json") -> dict[str, str]:
    return {"Authorization": "Bearer valid-token", "apikey": "public-key", "Content-Type": content_type}


def test_registration_requires_verified_supabase_identity(template_cipher):
    client, repository = _client(template_cipher)

    response = client.post("/api/registration/consent")

    assert response.status_code == 401
    assert repository.consented == []


def test_ocr_returns_only_confirmable_candidates(template_cipher):
    client, _ = _client(template_cipher)
    png = b"\x89PNG\r\n\x1a\nvalidated-by-fake"

    response = client.post("/api/registration/ocr/ic", content=png, headers=_auth_headers("image/png"))

    assert response.status_code == 200
    assert response.json() == {
        "full_name": "ALICE TAN",
        "ic": "900101-01-1234",
        "requires_confirmation": True,
    }


def test_confirmed_ocr_details_map_to_profile_but_not_citizen_id(template_cipher):
    client, repository = _client(template_cipher)

    response = client.post(
        "/api/registration/details",
        json={"full_name": "ALICE TAN", "ic": "900101011234"},
        headers=_auth_headers(),
    )

    assert response.status_code == 204
    assert repository.details == [
        ("00000000-0000-0000-0000-000000000001", "ALICE TAN", "900101011234")
    ]


def test_live_face_is_encrypted_and_response_contains_no_template(template_cipher, jpeg_bytes):
    client, repository = _client(template_cipher)

    response = client.post(
        "/api/registration/face",
        content=jpeg_bytes,
        headers=_auth_headers("image/jpeg"),
    )

    assert response.status_code == 200
    assert response.json() == {
        "capture_status": "CAPTURE_READY",
        "liveness_status": "PAD_LIVE",
        "template_status": "TEMPLATE_ACTIVE",
    }
    assert len(repository.templates) == 1
    _, encrypted, version = repository.templates[0]
    assert version == "sfg-aesgcm-v1"
    assert len(encrypted.nonce) == 12
    assert len(encrypted.ciphertext) > 512
    assert "facial_template" not in response.text
    assert "ciphertext" not in response.text
    assert "fingerprint" not in response.text


def test_pin_must_be_six_digits_and_is_completed_server_side(template_cipher):
    client, repository = _client(template_cipher)

    rejected = client.post("/api/registration/pin", json={"pin": "12345"}, headers=_auth_headers())
    accepted = client.post("/api/registration/pin", json={"pin": "826419"}, headers=_auth_headers())

    assert rejected.status_code == 422
    assert accepted.json() == {"pin_status": "PIN_ACCEPTED", "enrolment_status": "ENROLMENT_COMPLETED"}
    assert repository.pins == [("00000000-0000-0000-0000-000000000001", "826419")]
