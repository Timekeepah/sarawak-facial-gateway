from __future__ import annotations

from fastapi.testclient import TestClient


def test_local_end_to_end_stops_at_pin_then_grants(service_dependencies):
    app, _, _ = service_dependencies
    client = TestClient(app, raise_server_exceptions=False)
    started = client.post("/api/kiosk/sessions", json={"kiosk_id": "SFG-KIOSK-TEST"})
    assert started.status_code == 200
    assert started.headers["cache-control"] == "no-store"
    assert started.headers["x-content-type-options"] == "nosniff"
    session_id = started.json()["session_id"]

    captured = client.post(
        f"/api/kiosk/sessions/{session_id}/capture",
        content=b"jpeg",
        headers={"Content-Type": "image/jpeg"},
    )
    assert captured.status_code == 200
    assert captured.json()["match_status"] == "MATCH_CONFIRMED"
    assert "authorization_status" not in captured.json()

    decided = client.post(f"/api/kiosk/sessions/{session_id}/pin", json={"pin": "test-pin"})
    assert decided.status_code == 200
    assert decided.json()["authorization_status"] == "AUTHORIZATION_GRANTED"
    assert decided.json()["service_access_status"] == "SERVICE_ACCESS_GRANTED"


def test_unknown_request_fields_are_rejected(service_dependencies):
    app, _, _ = service_dependencies
    response = TestClient(app, raise_server_exceptions=False).post(
        "/api/kiosk/sessions", json={"kiosk_id": "SFG-KIOSK-TEST", "wallet": "forbidden"}
    )
    assert response.status_code == 422
    assert response.json() == {"error": "invalid_request", "message": "Check the submitted information and try again."}


def test_cancel_is_idempotent_and_clears_match(service_dependencies):
    app, repository, _ = service_dependencies
    client = TestClient(app, raise_server_exceptions=False)
    session_id = client.post("/api/kiosk/sessions", json={"kiosk_id": "SFG-KIOSK-TEST"}).json()["session_id"]
    client.post(f"/api/kiosk/sessions/{session_id}/capture", content=b"jpeg", headers={"Content-Type": "image/jpeg"})
    assert client.post(f"/api/kiosk/sessions/{session_id}/cancel").status_code == 204
    assert repository.sessions[session_id].matched_candidate_token is None
    assert client.post(f"/api/kiosk/sessions/{session_id}/cancel").status_code == 204


def test_oversized_capture_is_rejected_before_biometric_processing(service_dependencies):
    app, _, _ = service_dependencies
    client = TestClient(app, raise_server_exceptions=False)
    session_id = client.post("/api/kiosk/sessions", json={"kiosk_id": "SFG-KIOSK-TEST"}).json()["session_id"]

    response = client.post(
        f"/api/kiosk/sessions/{session_id}/capture",
        content=b"x" * (2 * 1024 * 1024 + 1),
        headers={"Content-Type": "image/jpeg"},
    )

    assert response.status_code == 413
    assert response.json() == {
        "error": "invalid_capture",
        "message": "The camera capture could not be processed.",
    }
