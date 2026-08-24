from __future__ import annotations

from dataclasses import dataclass
from datetime import datetime, timedelta, timezone
from enum import Enum
from typing import Any

from .contracts import (
    AuthorizationStatus, CaptureStatus, LivenessStatus, MatchStatus, PinStatus, ServiceAccessStatus,
)


class KioskPhase(str, Enum):
    CAMERA = "camera"
    PIN = "pin"
    COMPLETE = "complete"
    DENIED = "denied"
    CANCELLED = "cancelled"
    EXPIRED = "expired"


@dataclass(slots=True)
class KioskSession:
    session_id: str
    correlation_id: str
    kiosk_id: str
    kiosk_name: str
    created_at: datetime
    expires_at: datetime
    phase: KioskPhase = KioskPhase.CAMERA
    capture_status: CaptureStatus | None = None
    liveness_status: LivenessStatus | None = None
    match_status: MatchStatus | None = None
    pin_status: PinStatus | None = None
    authorization_status: AuthorizationStatus | None = None
    service_access_status: ServiceAccessStatus | None = None
    pin_attempts: int = 0
    matched_candidate_token: Any | None = None

    @classmethod
    def create(cls, *, session_id: str, correlation_id: str, kiosk_id: str, kiosk_name: str, timeout_seconds: int) -> "KioskSession":
        now = datetime.now(timezone.utc)
        return cls(session_id, correlation_id, kiosk_id, kiosk_name, now, now + timedelta(seconds=timeout_seconds))

    def is_expired(self, now: datetime | None = None) -> bool:
        return (now or datetime.now(timezone.utc)) >= self.expires_at

    def clear_sensitive(self) -> None:
        self.matched_candidate_token = None
