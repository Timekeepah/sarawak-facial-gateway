from __future__ import annotations

from dataclasses import dataclass

import pytest

from app.main import create_production_app
from app.repositories import KioskRecord
from app.settings import Settings


class FakeEdge:
    async def get_kiosk(self, kiosk_id: str):
        return KioskRecord(kiosk_id, "Kiosk UTC")


class FakeCore:
    pass


@dataclass
class FakeGateway:
    core: object
    cipher: object


@dataclass
class FakeRegistrationCore:
    biometric: object


class FakeAuth:
    pass


@pytest.mark.asyncio
async def test_production_composition_uses_edge_for_shared_state_and_memory_only_for_sessions():
    edge = FakeEdge()
    core = FakeCore()
    cipher = object()
    gateway = FakeGateway(core=core, cipher=cipher)
    registration_core = FakeRegistrationCore(biometric=core)
    auth = FakeAuth()

    app = create_production_app(
        Settings(
            biometric_template_encryption_key="MDEyMzQ1Njc4OWFiY2RlZjAxMjM0NTY3ODlhYmNkZWY=",
            pin_max_attempts=3,
            session_timeout_seconds=90,
        ),
        edge_adapter=edge,
        biometric=gateway,
        registration_core=registration_core,
        auth_verifier=auth,
    )

    orchestrator = app.state.orchestrator
    assert orchestrator.biometric is gateway
    assert orchestrator.pin_verifier is edge
    assert orchestrator.audit_writer is edge
    assert orchestrator.sessions.registry is edge
    assert await orchestrator.sessions.get_kiosk("SFG-KIOSK-001") == KioskRecord(
        "SFG-KIOSK-001", "Kiosk UTC"
    )

    registration = app.state.registration
    assert registration.repository is edge
    assert registration.core is registration_core
    assert registration.core.biometric is gateway.core
    assert registration.cipher is gateway.cipher
    assert registration.auth is auth


def test_production_composition_rejects_registration_core_drift():
    edge = FakeEdge()
    gateway = FakeGateway(core=FakeCore(), cipher=object())

    with pytest.raises(ValueError, match="BIOMETRIC_CORE_INSTANCE_MISMATCH"):
        create_production_app(
            Settings(
                biometric_template_encryption_key="MDEyMzQ1Njc4OWFiY2RlZjAxMjM0NTY3ODlhYmNkZWY=",
                pin_max_attempts=3,
                session_timeout_seconds=90,
            ),
            edge_adapter=edge,
            biometric=gateway,
            registration_core=FakeRegistrationCore(biometric=FakeCore()),
            auth_verifier=FakeAuth(),
        )


def test_project_url_uses_only_a_valid_environment_reference(monkeypatch):
    from app.main import project_url

    monkeypatch.delenv("SUPABASE_PROJECT_REF", raising=False)
    with pytest.raises(ValueError, match="SUPABASE_PROJECT_REF"):
        project_url()
    monkeypatch.setenv("SUPABASE_PROJECT_REF", "invalid.example/path")
    with pytest.raises(ValueError, match="SUPABASE_PROJECT_REF"):
        project_url()
    monkeypatch.setenv("SUPABASE_PROJECT_REF", "a" * 20)
    assert project_url() == "https://" + "a" * 20 + ".supabase.co"
