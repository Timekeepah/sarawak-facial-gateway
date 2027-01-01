"""Real ASGI routes and pinned models. Local Supabase. Positive turn tests explicitly script pose."""

import asyncio
import base64
import json
import logging
import os
import re
import secrets
import tempfile
from dataclasses import replace
from datetime import timedelta
from decimal import Decimal
from pathlib import Path
from uuid import uuid4

import cv2
import httpx
import numpy as np
import pytest
from fastapi.testclient import TestClient

from api.config import Settings
from api.main import create_app
from api.services.biometric_core import decode_frame
from api.tests.test_corecv_integration import VALIDATED_FINGERPRINT, jpeg

HERO = Path(__file__).resolve().parents[2] / "web/public/landing/hero"
LIMIT = 5 * 1024 * 1024


def portrait(width):
    return cv2.imread(str(HERO / f"face-{width}.webp"))


class LocalSupabase:
    """One consenting, active test profile. No network, credentials or real money."""

    def __init__(self):
        self.subject = str(uuid4())
        self.token = secrets.token_urlsafe()
        self.pin = f"{secrets.randbelow(1_000_000):06d}"
        self.balance = Decimal("50.00")
        self.charges = []
        self.rows = []
        self.sealed = []
        self.gallery_reads = 0
        self.pin_checks = 0
        self.profile_reads = 0

    def handle(self, request):
        assert request.url.host == "local.invalid"
        if request.url.path == "/auth/v1/user":
            assert request.method == "GET"
            assert request.headers["authorization"] == f"Bearer {self.token}"
            return httpx.Response(200, json={"id": self.subject})

        assert request.method == "POST"
        data = json.loads(request.content)
        rpc = request.url.path.removeprefix("/rest/v1/rpc/sfg_backend_")
        if rpc == "load_identification_gallery":
            self.gallery_reads += 1
            rows = [r for r in self.rows if r["capture_pose"] == "front"
                    and r["encryption_version"] == data["p_encryption_version"]]
            return httpx.Response(200, json=rows)

        assert data["p_citizen_id"] == self.subject
        if rpc == "replace_template_generation":
            bundles = data["p_bundles"]
            assert [b["capture_pose"] for b in bundles] == ["front", "right", "left"]
            self.rows = [
                dict(b, citizen_id=self.subject, template_id=str(uuid4()),
                     generation_id=data["p_generation_id"])
                for b in bundles
            ]
            self.sealed.extend(r["encrypted_payload"].encode() for r in self.rows)
            body = {"template_ids": [r["template_id"] for r in self.rows]}
        elif rpc == "profile_identity":
            self.profile_reads += 1
            body = {"citizen_id": self.subject, "full_name": "Test Citizen", "ic_number": "0" * 12}
        elif rpc == "verify_pin":
            self.pin_checks += 1
            body = {"accepted": data["p_pin"] == self.pin}
        elif rpc == "charge_profile_wallet":
            self.charges.append(data["p_idempotency_key"])
            self.balance -= Decimal(data["p_amount"])
            body = dict(transaction_id=str(uuid4()), reference="SFG-LOCAL", merchant_name="Test",
                        amount=data["p_amount"], balance_after=str(self.balance))
        else:
            pytest.fail("Unexpected outbound RPC")
        return httpx.Response(200, json=body)


class Flow:
    def __init__(self, client, backend, key):
        self.client = client
        self.backend = backend
        self.auth = {"Authorization": f"Bearer {backend.token}"}
        self.kiosk = {"X-Kiosk-Key": key}
        self.images = []
        self.responses = []
        self.sessions = []
        self.spills = []

    def post(self, path, *, status=200, **kwargs):
        headers = self.kiosk if path.startswith("/pay/") else self.auth
        response = self.client.post(path, headers=headers, **kwargs)
        self.responses.append(response.content)
        self.responses.extend(v for _, v in response.headers.raw)
        assert response.status_code == status, (path, response.status_code)
        body = response.json()
        allowed = {
            "session_id", "correlation_id", "nonce", "expires_at", "purpose", "kiosk_id", "kiosk_name",
            "enrolment_status", "required_positions", "positions_complete", "templates_accepted",
            "capture_status", "liveness_status", "match_status", "template_status", "templates_stored",
            "next_step", "citizen_display_name", "subject_type", "masked_ic", "amount",
            "identity_confirmation_status", "pin_status", "authorization_status", "attempts_left",
            "verification_completed_at", "transaction_id", "reference", "merchant_name", "balance_after",
            "error", "message", "required_pose",
        }
        if not body.keys() <= allowed:
            pytest.fail("Unexpected response field", pytrace=False)
        return body

    def start(self, pay=False):
        if pay:
            body = self.post("/pay/session", json={"kiosk_id": "SFG-KIOSK-001", "amount": "2.50"})
        else:
            body = self.post("/biometric/session", json={})
            self.sessions.append(body["session_id"])
        return {k: body[k] for k in ("session_id", "nonce")}

    def upload(self, session, image, pose="front", mime="image/jpeg", status=200):
        self.images.append(image)
        path = "/biometric/capture" if pose else "/pay/identify"
        fields = dict(session, pose=pose) if pose else session
        return self.post(path, data=fields, files={"frame": ("frame.jpg", image, mime)}, status=status)

    def complete(self, session, status=200):
        return self.post("/biometric/complete", json={"session_id": session["session_id"]}, status=status)

    def pin(self, session, pin, status):
        return self.post("/pay/confirm", json=dict(session, pin=pin), status=status)


def local_settings(tmp_path):
    return replace(
        Settings.from_env(), app_env="development", kiosk_key_file=tmp_path / "absent",
        biometric_key_file=tmp_path / "disposable.key", biometric_template_db=tmp_path / "stage.db",
        supabase_url="https://local.invalid", supabase_publishable_key=secrets.token_urlsafe(),
        supabase_backend_secret=secrets.token_urlsafe(),
    )


@pytest.fixture
def flow(tmp_path, monkeypatch, caplog):
    caplog.set_level(logging.INFO)
    backend = LocalSupabase()
    monkeypatch.setattr(httpx.HTTPTransport, "handle_request", lambda _, req: backend.handle(req))
    settings = local_settings(tmp_path)
    key = secrets.token_urlsafe()
    with TestClient(create_app(settings, kiosk_key=key)) as client:
        health = client.get("/health").json()
        assert health["biometric_core"]["compatibility_fingerprint"] == VALIDATED_FINGERPRINT
        assert health["real_kiosk_payment"] == "configured"
        flow = Flow(client, backend, key)
        original = tempfile.SpooledTemporaryFile.rollover

        def observe(file):
            original(file)
            file.flush()
            # Calling fileno on the wrapper would trigger another rollover.
            flow.spills.append(os.fstat(file._file.fileno()).st_size)

        monkeypatch.setattr(tempfile.SpooledTemporaryFile, "rollover", observe)
        yield flow
        store = client.app.state.template_store
        records = store.read_active_templates_for_trusted_backend(backend.subject)
        for session in flow.sessions:
            records.extend(store.read_session_staged_templates(session, backend.subject))
        protected = [r.payload_base64.encode() for r in records]
        protected.extend(backend.sealed)
        for image in flow.images:
            protected.extend((image, base64.b64encode(image), repr(image[:64]).encode()[2:-1]))
        output = b"\n".join([caplog.text.encode(), *flow.responses])
        if any(value in output for value in protected) or re.search(
            rb"(?i)score|embedding|encrypted_payload|payload_base64|similarity|[a-z0-9+/]{128}", output
        ):
            pytest.fail("Sensitive material in logs or client response", pytrace=False)
        for path in tmp_path.rglob("*"):
            if path.is_file() and any(image in path.read_bytes() for image in flow.images):
                pytest.fail("Raw image retained in runtime storage", pytrace=False)


@pytest.mark.parametrize("case,expected,status", [
    ("blank", "NO_FACE", 200),
    ("two", "MULTIPLE_FACES", 200),
    ("webp", "invalid_media_type", 415),
    ("mislabeled", "invalid_capture", 422),
    ("oversize", "invalid_capture", 413),
    ("over_pixels", "invalid_capture", 422),
    ("large", "NO_FACE", 200),
])
def test_uploads_on_both_routes(flow, case, expected, status):
    mime = "image/jpeg"
    if case == "two":
        image = jpeg(np.hstack([portrait(360)] * 2))
    elif case in ("webp", "mislabeled"):
        image = (HERO / "face-360.webp").read_bytes()
        if case == "webp":
            mime = "image/webp"
    elif case == "oversize":
        image = jpeg(np.zeros((64, 64, 3), np.uint8)).ljust(LIMIT + 1, b"\0")
    else:
        height, width = {"large": (3000, 4000), "over_pixels": (4001, 5000)}.get(case, (480, 640))
        image = jpeg(np.zeros((height, width, 3), np.uint8))
        assert len(image) < LIMIT
    for pay in (False, True):
        result = flow.upload(flow.start(pay), image, None if pay else "front", mime, status)
        assert result.get("error" if status != 200 else "capture_status") == expected
        assert result.get("templates_accepted", 0) == 0
    assert flow.backend.gallery_reads == 0
    assert not flow.backend.charges


def test_still_and_exif_orientation_6(flow):
    upright = portrait(360)
    sideways = jpeg(cv2.rotate(upright, cv2.ROTATE_90_COUNTERCLOCKWISE))
    # JPEG APP1, little-endian TIFF, one orientation entry (rotate 90 clockwise).
    exif = bytes.fromhex("ffe1002245786966000049492a0008000000010012010300010000000600000000000000")
    tagged = sideways[:2] + exif + sideways[2:]
    frame = decode_frame(tagged, "image/jpeg", max_upload_bytes=LIMIT)
    assert frame.shape == upright.shape
    assert np.array_equal(frame, cv2.rotate(decode_frame(
        sideways, "image/jpeg", max_upload_bytes=LIMIT), cv2.ROTATE_90_CLOCKWISE))
    for image in (jpeg(upright), tagged):
        session = flow.start()
        result = flow.upload(session, image)
        assert result["capture_status"] == "CAPTURE_READY"
        assert result["liveness_status"] in ("PAD_REJECT", "PAD_UNCERTAIN")
        assert result["templates_accepted"] == 0
        assert flow.complete(session, 422)["error"] == "insufficient_templates"
        denied = flow.upload(flow.start(True), image, None, status=403)
        assert denied["error"] == "liveness_rejected"
    assert flow.backend.gallery_reads == 0


def test_expiry(flow):
    state = flow.client.app.state
    enrol = flow.start()
    pay = flow.start(True)
    state.biometric_sessions.require(enrol["session_id"], flow.backend.subject).expires_at -= timedelta(days=1)
    state.store.sessions[pay["session_id"]].expires_at -= timedelta(days=1)
    image = jpeg(portrait(360))
    assert flow.upload(enrol, image, status=404)["error"] == "session_not_found"
    assert flow.upload(pay, image, None, status=410)["error"] == "session_expired"
    assert not flow.backend.charges


def test_repository_still_must_not_enrol(flow):
    session = flow.start()
    image = jpeg(portrait(480))
    front = flow.upload(session, image)
    assert front["positions_complete"] == ["front"]
    print("front", front["liveness_status"], "accepted slots", front["templates_accepted"])
    for pose in ("right", "left"):
        denied = flow.upload(session, image, pose, status=422)
        assert denied["error"] == "pose_mismatch"
        print(pose, 422, denied["error"])
    result = flow.complete(session, 422)
    assert result["error"] == "insufficient_templates"
    assert not flow.backend.rows
    print("complete", 422, result["error"], "uploaded", len(flow.backend.rows))


def seed_gallery(flow):
    """Make one eligible gallery entry from the real front alone to isolate payment."""
    from api.services.template_sealer import seal_template_bundle
    from api.services.template_store import load_or_create_key

    state = flow.client.app.state
    session = flow.start()
    flow.upload(session, jpeg(portrait(480)))
    [record] = state.template_store.read_session_staged_templates(session["session_id"], flow.backend.subject)
    bundle = seal_template_bundle(
        citizen_id=flow.backend.subject, pose="front", payload_base64=record.payload_base64,
        fingerprint_id=record.fingerprint_id, key=load_or_create_key(state.settings.biometric_key_file),
    )
    flow.backend.rows = [dict(
        template_id=str(uuid4()), generation_id=str(uuid4()), citizen_id=flow.backend.subject,
        capture_pose="front", encrypted_payload=bundle.encrypted_payload, nonce=bundle.nonce,
        encryption_version=bundle.encryption_version,
        compatibility_fingerprint={"fingerprint": record.fingerprint_id},
    )]


def test_same_still_cannot_reveal_identity_or_reach_pin(flow):
    seed_gallery(flow)
    pay = flow.start(True)
    image = jpeg(portrait(480))
    challenge = flow.upload(pay, image, None)
    assert set(challenge) == {"required_pose"}
    assert challenge["required_pose"] in ("right", "left")
    flow.post("/pay/identity/confirm", json=dict(pay, confirmed=True), status=409)
    assert flow.upload(pay, image, None, status=422)["error"] == "pose_mismatch"
    flow.pin(pay, flow.backend.pin, 409)
    assert not flow.backend.profile_reads and not flow.backend.pin_checks and not flow.backend.charges


def test_five_point_direction_and_invalid_geometry():
    from api.services.biometric_core import classify_pose

    for x, expected in [(50, "front"), (30, "right"), (70, "left"), (59, "unknown")]:
        points = np.array([[0, 0], [100, 0], [x, 45], [20, 80], [80, 80]], dtype=float)
        assert classify_pose(points) == expected
        assert classify_pose(points @ [[.8, .6], [-.6, .8]] * 3 + 42) == expected
    for bad in [None, np.zeros((4, 2)), np.zeros((5, 2)), np.full((5, 2), np.nan)]:
        assert classify_pose(bad) == "unknown"


def test_one_process_round_trip_and_pin_gate(flow, monkeypatch):
    # Script ONLY pose to exercise success without claiming a human turned.
    from api.services import biometric_core

    pose_reading = "front"
    monkeypatch.setattr(biometric_core, "classify_pose", lambda points: pose_reading)
    image = jpeg(portrait(480))
    session = flow.start()
    for pose, count in [("front", 1), ("front", 1), ("right", 2), ("left", 3)]:
        pose_reading = pose
        capture = flow.upload(session, image, pose)
        assert capture["templates_accepted"] == count
        if count == 1:
            assert flow.complete(session, 422)["error"] == "insufficient_templates"
    assert flow.complete(session)["templates_stored"] == 3
    backend = flow.backend
    assert len(backend.rows) == 3
    assert len(flow.client.app.state.template_store.read_active_templates_for_trusted_backend(
        backend.subject)) == 3

    def propose_and_accept():
        nonlocal pose_reading
        pose_reading = "front"
        pay = flow.start(True)
        challenge = flow.upload(pay, image, None)
        assert set(challenge) == {"required_pose"}
        pose_reading = challenge["required_pose"]
        result = flow.upload(pay, image, None)
        assert result["match_status"] == "MATCH_CONFIRMED"
        assert result["identity_confirmation_status"] == "IDENTITY_CONFIRMATION_REQUIRED"
        assert result["masked_ic"] == "******-**-0000"
        assert flow.pin(pay, backend.pin, 409)["error"] == "identity_confirmation_required"
        accepted = flow.post("/pay/identity/confirm", json=dict(pay, confirmed=True))
        assert accepted["identity_confirmation_status"] == "IDENTITY_CONFIRMED"
        return pay

    locked = propose_and_accept()
    wrong = f"{(int(backend.pin) + 1) % 1_000_000:06d}"
    for code, error in [(401, "wrong_pin"), (401, "wrong_pin"), (423, "pin_locked")]:
        assert flow.pin(locked, wrong, code)["error"] == error
        assert not backend.charges and backend.balance == Decimal("50.00")
    assert flow.pin(locked, backend.pin, 409)["error"] == "invalid_session_order"
    assert not backend.charges and backend.pin_checks == 3
    fresh = propose_and_accept()
    receipt = flow.pin(fresh, backend.pin, 200)
    assert receipt["authorization_status"] == "AUTHORIZATION_GRANTED"
    assert flow.pin(fresh, backend.pin, 200) == receipt
    assert backend.charges == [f"pay:{fresh['session_id']}"]
    assert backend.balance == Decimal("47.50")
    assert backend.gallery_reads == 4 and backend.pin_checks == 4
    # Local active SQLite records alone must never become a payment gallery.
    pose_reading = "front"
    backend.rows.clear()
    missing = flow.upload(flow.start(True), image, None, status=404)
    assert missing["match_status"] == "NO_MATCH"
    assert len(backend.charges) == 1
    assert not flow.spills
    print("Scripted pose | slots 1,1,2,3 | MATCH_CONFIRMED | PIN 401,401,423 | locked charges 0")
    print("Fresh session | AUTHORIZATION_GRANTED | charges after retry", len(backend.charges),
          "| empty gallery", missing["match_status"])


@pytest.mark.parametrize("pay", [False, True], ids=["capture", "identify"])
def test_no_temporary_image_file(flow, pay):
    image = jpeg(np.random.default_rng(7).integers(0, 256, (1200, 1600, 3), dtype=np.uint8))
    assert 1024**2 < len(image) < LIMIT
    denied = flow.upload(flow.start(pay), image, None if pay else "front", status=413)
    assert denied["error"] == "invalid_capture"
    assert not flow.spills


@pytest.mark.parametrize("path", ["/biometric/capture", "/pay/identify"])
def test_chunked_upload_never_reaches_disk_even_without_auth(flow, path):
    body = (b'--bound\r\nContent-Disposition: form-data; name="frame"; filename="a.jpg"\r\n'
            b'Content-Type: image/jpeg\r\n\r\n' + b'x' * (1024**2 + 1) + b'\r\n--bound--\r\n')
    # TestClient joins chunks. ASGITransport delivers one receive event per yield.
    async def chunks():
        for i in range(0, len(body), 65536):
            yield body[i:i+65536]

    async def upload():
        transport = httpx.ASGITransport(app=flow.client.app)
        async with httpx.AsyncClient(transport=transport, base_url="http://testserver") as client:
            request = client.build_request(
                "POST", path, content=chunks(), headers={"Content-Type": "multipart/form-data; boundary=bound"}
            )
            assert "content-length" not in request.headers
            return await client.send(request)

    response = asyncio.run(upload())
    assert response.status_code == 413
    assert not flow.spills


@pytest.mark.parametrize("missing", ["supabase_url", "supabase_publishable_key", "supabase_backend_secret"])
def test_missing_backend_setting(tmp_path, missing, monkeypatch):
    def no_network(*args):
        pytest.fail("Unexpected backend request")

    monkeypatch.setattr(httpx.HTTPTransport, "handle_request", no_network)
    settings = local_settings(tmp_path)
    with TestClient(create_app(replace(settings, **{missing: None}))) as client:
        health = client.get("/health").json()
        assert health["biometric_core"]["state"] == "loaded"
        identity = missing == "supabase_backend_secret"
        assert (health["identity_verification"] == "configured") == identity
        for field in ("template_persistence", "real_kiosk_payment"):
            assert (health[field] == "configured") == (missing == "supabase_publishable_key")
        if not identity:
            auth = {"Authorization": f"Bearer {secrets.token_urlsafe()}"}
            result = client.post("/biometric/session", headers=auth, json={})
            assert result.status_code == 503
            assert result.json()["error"] == "identity_verification_unavailable"
        denied = client.post("/pay/session", json={"kiosk_id": "SFG-KIOSK-001", "amount": "2.50"})
        assert denied.status_code == 401
        assert denied.json()["error"] == "invalid_kiosk"


@pytest.mark.parametrize("name", ["YUNET_MODEL_PATH", "SFACE_MODEL_PATH", "PAD_MODEL_DIR"])
def test_missing_models_disable_real_routes(tmp_path, name, monkeypatch):
    monkeypatch.setenv(name, str(tmp_path / "missing"))
    backend = LocalSupabase()
    monkeypatch.setattr(httpx.HTTPTransport, "handle_request", lambda _, req: backend.handle(req))
    settings = local_settings(tmp_path)
    key = secrets.token_urlsafe()
    with TestClient(create_app(settings, kiosk_key=key)) as client:
        health = client.get("/health").json()
        assert health["biometric_core"]["state"] == "unavailable"
        assert health["real_kiosk_payment"] == "unconfigured"
        flow = Flow(client, backend, key)
        assert flow.post("/biometric/session", json={}, status=503)["error"] == "models_unavailable"
        result = flow.upload(flow.start(True), jpeg(portrait(360)), None, status=503)
        assert result["error"] == "real_kiosk_unavailable"


def test_indeterminate_pose_cannot_skip_challenge(flow, monkeypatch):
    from api.services import biometric_core

    seed_gallery(flow)
    monkeypatch.setattr(biometric_core, "classify_pose", lambda _: None)
    image = jpeg(portrait(480))
    assert flow.upload(flow.start(), image, status=422)["error"] == "pose_mismatch"
    assert flow.upload(flow.start(True), image, None, status=422)["error"] == "pose_mismatch"
    assert not flow.backend.profile_reads


def test_mixed_enrolment_cannot_publish(flow, monkeypatch):
    from api.services import biometric_core
    from api.tests.test_face_identification import template

    session = flow.start()
    for pose in ("front", "right", "left"):
        monkeypatch.setattr(biometric_core, "classify_pose", lambda _, p=pose: p)
        flow.upload(session, jpeg(portrait(480)), pose)
    # Substitute a synthetic nonmatching side at the trusted staging boundary.
    state = flow.client.app.state
    payload, fingerprint = biometric_core.seal_template(template(0))
    state.template_store.stage_template(session["session_id"], flow.backend.subject, "left", payload, fingerprint)
    assert flow.complete(session, 422)["error"] == "identity_not_confirmed"
    assert not flow.backend.rows


def test_challenge_is_bound_to_one_payment_and_identity(flow, monkeypatch):
    from api.services import biometric_core

    seed_gallery(flow)
    image = jpeg(portrait(480))
    pay = flow.start(True)
    direction = flow.upload(pay, image, None)["required_pose"]
    monkeypatch.setattr(biometric_core, "classify_pose", lambda _: direction)
    assert flow.upload(flow.start(True), image, None, status=422)["error"] == "pose_mismatch"
    identifier = flow.client.app.state.face_identification
    identify = identifier.identify
    monkeypatch.setattr(identifier, "identify", lambda *args: replace(identify(*args), citizen_id=str(uuid4())))
    assert flow.upload(pay, image, None, status=403)["error"] == "identity_not_confirmed"
    assert not flow.backend.profile_reads and not flow.backend.charges
