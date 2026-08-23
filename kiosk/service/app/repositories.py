from __future__ import annotations

import hmac
import secrets
from dataclasses import dataclass
from datetime import datetime, timezone
from hashlib import pbkdf2_hmac
from typing import Any, Protocol

from .contracts import PinStatus
from .errors import KioskError
from .session_state import KioskSession


@dataclass(frozen=True, slots=True)
class KioskRecord:
    kiosk_id: str
    kiosk_name: str


@dataclass(frozen=True, slots=True)
class ProtectedTemplateRecord:
    template_id: str
    citizen_id: str
    ciphertext: bytes
    nonce: bytes
    fingerprint: dict[str, object]


class SessionRepository(Protocol):
    async def get_kiosk(self, kiosk_id: str) -> KioskRecord | None: ...
    async def save_session(self, session: KioskSession) -> None: ...
    async def get_session(self, session_id: str) -> KioskSession | None: ...


class CandidateRepository(Protocol):
    async def load_eligible_templates(self) -> tuple[ProtectedTemplateRecord, ...]: ...


class PinVerifier(Protocol):
    async def verify(self, citizen_id: str, pin: str) -> bool: ...


class AuditWriter(Protocol):
    async def record_access_decision(self, session: KioskSession, citizen_id: str) -> tuple[str, datetime]: ...


class MemoryRepository(SessionRepository):
    """Test/development session store only; never a final citizen database."""

    def __init__(self, kiosks: tuple[KioskRecord, ...] = (KioskRecord("SFG-KIOSK-TEST", "Test Kiosk"),)):
        self.kiosks = {item.kiosk_id: item for item in kiosks}
        self.sessions: dict[str, KioskSession] = {}

    async def get_kiosk(self, kiosk_id: str) -> KioskRecord | None:
        return self.kiosks.get(kiosk_id)

    async def save_session(self, session: KioskSession) -> None:
        self.sessions[session.session_id] = session

    async def get_session(self, session_id: str) -> KioskSession | None:
        return self.sessions.get(session_id)


class UnavailableCandidateRepository(CandidateRepository):
    async def load_eligible_templates(self) -> tuple[ProtectedTemplateRecord, ...]:
        raise KioskError(503, "template_repository_unavailable", "Verification is temporarily unavailable.")


class UnavailablePinVerifier(PinVerifier):
    async def verify(self, citizen_id: str, pin: str) -> bool:
        del citizen_id, pin
        raise KioskError(503, "pin_policy_unavailable", "PIN verification is temporarily unavailable.")


class UnavailableAuditWriter(AuditWriter):
    async def record_access_decision(self, session: KioskSession, citizen_id: str) -> tuple[str, datetime]:
        del session, citizen_id
        raise KioskError(503, "audit_policy_unavailable", "Service access is temporarily unavailable.")


class MemoryPinVerifier(PinVerifier):
    """Test-only verifier. Production integration consumes the shared Supabase verifier."""

    def __init__(self, values: dict[str, str]):
        self._records: dict[str, tuple[bytes, bytes]] = {}
        for citizen_id, pin in values.items():
            salt = secrets.token_bytes(16)
            digest = pbkdf2_hmac("sha256", pin.encode(), salt, 120_000)
            self._records[citizen_id] = (salt, digest)

    async def verify(self, citizen_id: str, pin: str) -> bool:
        salt, expected = self._records.get(citizen_id, (b"0" * 16, b"0" * 32))
        actual = pbkdf2_hmac("sha256", pin.encode(), salt, 120_000)
        return hmac.compare_digest(actual, expected)


class MemoryAuditWriter(AuditWriter):
    """Test-only sink. It deliberately does not define an audit_event_type value."""

    def __init__(self):
        self.events: list[tuple[str, str]] = []

    async def record_access_decision(self, session: KioskSession, citizen_id: str) -> tuple[str, datetime]:
        audit_event_id = str(__import__("uuid").uuid4())
        self.events.append((audit_event_id, session.session_id))
        return audit_event_id, datetime.now(timezone.utc)
