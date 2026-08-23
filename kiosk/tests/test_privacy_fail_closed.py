from __future__ import annotations

import json

from fastapi.testclient import TestClient


FORBIDDEN_RESPONSE_KEYS = {
    "citizen_id", "template_id", "facial_template", "pin_hash", "pin_verifier",
    "candidate", "candidate_token", "score", "similarity", "pad_score", "audit_event_type",
}


def test_public_responses_contain_no_protected_match_material(service_dependencies):
    app, _, _ = service_dependencies
    client = TestClient(app, raise_server_exceptions=False)
    started = client.post("/api/kiosk/sessions", json={"kiosk_id": "SFG-KIOSK-TEST"})
    session_id = started.json()["session_id"]
    capture = client.post(
        f"/api/kiosk/sessions/{session_id}/capture",
        content=b"jpeg",
        headers={"Content-Type": "image/jpeg"},
    )
    pin = client.post(f"/api/kiosk/sessions/{session_id}/pin", json={"pin": "test-pin"})
    payload = json.dumps([started.json(), capture.json(), pin.json()]).lower()
    for forbidden in FORBIDDEN_RESPONSE_KEYS:
        assert f'"{forbidden.lower()}"' not in payload
    assert "test-pin" not in payload


def test_unavailable_real_policies_fail_closed():
    from app.main import create_app
    from app.settings import Settings

    app = create_app(Settings(pin_max_attempts=3, session_timeout_seconds=90))
    client = TestClient(app, raise_server_exceptions=False)
    session_id = client.post("/api/kiosk/sessions", json={"kiosk_id": "SFG-KIOSK-TEST"}).json()["session_id"]
    response = client.post(
        f"/api/kiosk/sessions/{session_id}/capture",
        content=b"jpeg",
        headers={"Content-Type": "image/jpeg"},
    )
    assert response.status_code == 503
    assert "AUTHORIZATION_GRANTED" not in response.text
    assert "SERVICE_ACCESS_GRANTED" not in response.text
