from __future__ import annotations

import base64
from datetime import datetime, timezone

import pytest

from app.supabase_edge_adapter import SupabaseEdgeAdapter
from app.template_crypto import EncryptedTemplate


class FakeTransport:
    def __init__(self):
        self.calls: list[tuple[str, dict[str, object], dict[str, str]]] = []
        self.responses: dict[str, dict[str, object]] = {}

    async def __call__(self, url: str, payload: dict[str, object], headers: dict[str, str]):
        self.calls.append((url, payload, headers))
        return self.responses[payload["action"]]


@pytest.fixture
def edge(template_cipher):
    transport = FakeTransport()
    adapter = SupabaseEdgeAdapter(
        "https://example.supabase.co/functions/v1/sfg-backend-adapter",
        "MDEyMzQ1Njc4OWFiY2RlZjAxMjM0NTY3ODlhYmNkZWY=",
        transport=transport,
        approved_encryption_version="sfg-aesgcm-v1",
    )
    return adapter, transport


@pytest.mark.asyncio
async def test_edge_adapter_maps_protected_templates_without_legacy_vectors(edge):
    adapter, transport = edge
    transport.responses["load_templates"] = {"templates": [{
        "template_id": "template-1",
        "citizen_id": "citizen-1",
        "encrypted_payload": base64.b64encode(b"cipher").decode(),
        "nonce": base64.b64encode(b"123456789012").decode(),
        "compatibility_fingerprint": {"template_shape": [1, 128]},
    }]}

    records = await adapter.load_eligible_templates()

    assert records[0].ciphertext == b"cipher"
    assert records[0].citizen_id == "citizen-1"
    assert transport.calls[0][1] == {"action": "load_templates", "encryption_version": "sfg-aesgcm-v1"}
    assert "X-SFG-Backend-Key" in transport.calls[0][2]


@pytest.mark.asyncio
async def test_edge_adapter_supports_registration_pin_and_audit(edge):
    adapter, transport = edge
    transport.responses.update({
        "grant_consent": {}, "confirm_details": {}, "save_template": {"template_id": "template-1"},
        "set_pin": {}, "verify_pin": {"accepted": True},
        "record_audit": {"audit_event_id": "audit-1", "verification_completed_at": "2026-08-24T01:00:00+00:00"},
    })
    encrypted = EncryptedTemplate(b"cipher", b"123456789012", {"template_shape": [1, 128]})

    await adapter.grant_consent("citizen-1")
    await adapter.confirm_identity_details("citizen-1", "Alice Tan", "900101011234")
    assert await adapter.save_protected_template("citizen-1", encrypted, "sfg-aesgcm-v1") == "template-1"
    await adapter.set_pin_and_complete("citizen-1", "826419")
    assert await adapter.verify("citizen-1", "826419") is True

    class Session:
        correlation_id = "00000000-0000-0000-0000-000000000010"
        kiosk_id = "SFG-KIOSK-001"

    audit_id, completed = await adapter.record_access_decision(Session(), "citizen-1")
    assert audit_id == "audit-1"
    assert completed == datetime(2026, 8, 24, 1, 0, tzinfo=timezone.utc)
    serialized = str([call[1] for call in transport.calls]).lower()
    assert "face_only" not in serialized
    assert "wallet" not in serialized
    assert "embedding" not in serialized
