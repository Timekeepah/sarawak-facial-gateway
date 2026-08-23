from __future__ import annotations

import pytest
from datetime import datetime, timedelta, timezone

from app.biometric_adapter import CaptureMatchResult
from app.contracts import (
    AuthorizationStatus, CaptureStatus, LivenessStatus, MatchStatus, PinStatus, ServiceAccessStatus,
)
from app.errors import KioskError
from app.orchestrator import KioskOrchestrator
from app.repositories import MemoryAuditWriter, MemoryPinVerifier, UnavailableAuditWriter
from conftest import FakeBiometricGateway


@pytest.mark.asyncio
async def test_match_requires_pin_before_authorization(settings, memory_repository):
    orchestrator = KioskOrchestrator(
        settings,
        memory_repository,
        FakeBiometricGateway(),
        MemoryPinVerifier({"citizen-test-1": "correct"}),
        MemoryAuditWriter(),
    )
    started = await orchestrator.start("SFG-KIOSK-TEST")
    captured = await orchestrator.capture(started.session_id, b"jpeg", "image/jpeg")
    session = await memory_repository.get_session(started.session_id)
    assert captured.match_status is MatchStatus.CONFIRMED
    assert session.authorization_status is None
    assert session.service_access_status is None


@pytest.mark.asyncio
async def test_correct_pin_grants_authorization_and_access(settings, memory_repository):
    audit = MemoryAuditWriter()
    orchestrator = KioskOrchestrator(
        settings, memory_repository, FakeBiometricGateway(),
        MemoryPinVerifier({"citizen-test-1": "correct"}), audit,
    )
    started = await orchestrator.start("SFG-KIOSK-TEST")
    await orchestrator.capture(started.session_id, b"jpeg", "image/jpeg")
    decision = await orchestrator.verify_pin(started.session_id, "correct")
    assert decision.pin_status is PinStatus.ACCEPTED
    assert decision.authorization_status is AuthorizationStatus.GRANTED
    assert decision.service_access_status is ServiceAccessStatus.GRANTED
    assert decision.audit_event_id
    session = await memory_repository.get_session(started.session_id)
    assert session.matched_candidate_token is None


@pytest.mark.asyncio
async def test_wrong_pin_never_authorizes_and_locks_at_injected_policy(settings, memory_repository):
    orchestrator = KioskOrchestrator(
        settings, memory_repository, FakeBiometricGateway(),
        MemoryPinVerifier({"citizen-test-1": "correct"}), MemoryAuditWriter(),
    )
    started = await orchestrator.start("SFG-KIOSK-TEST")
    await orchestrator.capture(started.session_id, b"jpeg", "image/jpeg")
    for expected in (PinStatus.REJECTED, PinStatus.REJECTED, PinStatus.LOCKED):
        decision = await orchestrator.verify_pin(started.session_id, "wrong")
        assert decision.pin_status is expected
        assert decision.authorization_status is AuthorizationStatus.DENIED
        assert decision.service_access_status is ServiceAccessStatus.DENIED


@pytest.mark.asyncio
async def test_audit_policy_unavailable_denies_service_access(settings, memory_repository):
    orchestrator = KioskOrchestrator(
        settings, memory_repository, FakeBiometricGateway(),
        MemoryPinVerifier({"citizen-test-1": "correct"}), UnavailableAuditWriter(),
    )
    started = await orchestrator.start("SFG-KIOSK-TEST")
    await orchestrator.capture(started.session_id, b"jpeg", "image/jpeg")
    decision = await orchestrator.verify_pin(started.session_id, "correct")
    assert decision.authorization_status is AuthorizationStatus.GRANTED
    assert decision.service_access_status is ServiceAccessStatus.DENIED
    assert decision.audit_event_id is None


@pytest.mark.asyncio
async def test_no_match_cannot_reach_pin(settings, memory_repository):
    gateway = FakeBiometricGateway(CaptureMatchResult(CaptureStatus.READY, LivenessStatus.LIVE, MatchStatus.NO_MATCH))
    orchestrator = KioskOrchestrator(
        settings, memory_repository, gateway,
        MemoryPinVerifier({"citizen-test-1": "correct"}), MemoryAuditWriter(),
    )
    started = await orchestrator.start("SFG-KIOSK-TEST")
    await orchestrator.capture(started.session_id, b"jpeg", "image/jpeg")
    with pytest.raises(KioskError) as caught:
        await orchestrator.verify_pin(started.session_id, "correct")
    assert caught.value.code == "invalid_session_order"


@pytest.mark.asyncio
async def test_inconsistent_match_without_live_capture_or_token_fails_closed(settings, memory_repository):
    gateway = FakeBiometricGateway(
        CaptureMatchResult(CaptureStatus.READY, LivenessStatus.UNCERTAIN, MatchStatus.CONFIRMED, None)
    )
    orchestrator = KioskOrchestrator(
        settings, memory_repository, gateway,
        MemoryPinVerifier({"citizen-test-1": "correct"}), MemoryAuditWriter(),
    )
    started = await orchestrator.start("SFG-KIOSK-TEST")
    captured = await orchestrator.capture(started.session_id, b"jpeg", "image/jpeg")
    assert captured.match_status is MatchStatus.ERROR
    with pytest.raises(KioskError):
        await orchestrator.verify_pin(started.session_id, "correct")


@pytest.mark.asyncio
async def test_expired_session_clears_match_and_never_advances(settings, memory_repository):
    orchestrator = KioskOrchestrator(
        settings, memory_repository, FakeBiometricGateway(),
        MemoryPinVerifier({"citizen-test-1": "correct"}), MemoryAuditWriter(),
    )
    started = await orchestrator.start("SFG-KIOSK-TEST")
    await orchestrator.capture(started.session_id, b"jpeg", "image/jpeg")
    session = await memory_repository.get_session(started.session_id)
    session.expires_at = datetime.now(timezone.utc) - timedelta(seconds=1)
    with pytest.raises(KioskError) as caught:
        await orchestrator.verify_pin(started.session_id, "correct")
    assert caught.value.code == "session_expired"
    assert session.matched_candidate_token is None
    assert session.authorization_status is None


@pytest.mark.asyncio
async def test_pin_backend_failure_denies_and_clears_match(settings, memory_repository):
    class FailingPinVerifier:
        async def verify(self, citizen_id: str, pin: str) -> bool:
            raise RuntimeError("database unavailable")

    orchestrator = KioskOrchestrator(
        settings, memory_repository, FakeBiometricGateway(), FailingPinVerifier(), MemoryAuditWriter(),
    )
    started = await orchestrator.start("SFG-KIOSK-TEST")
    await orchestrator.capture(started.session_id, b"jpeg", "image/jpeg")
    with pytest.raises(KioskError) as caught:
        await orchestrator.verify_pin(started.session_id, "correct")
    session = await memory_repository.get_session(started.session_id)
    assert caught.value.code == "pin_service_unavailable"
    assert session.matched_candidate_token is None
    assert session.authorization_status is AuthorizationStatus.DENIED
    assert session.service_access_status is ServiceAccessStatus.DENIED
