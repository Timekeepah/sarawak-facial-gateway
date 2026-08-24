from __future__ import annotations

import uuid
from dataclasses import dataclass

from .biometric_adapter import BiometricGateway
from .contracts import (
    AuthorizationStatus, CaptureResponse, CaptureStatus, DecisionResponse, LivenessStatus, MatchStatus, PinStatus,
    ServiceAccessStatus, StartSessionResponse,
)
from .errors import KioskError
from .repositories import AuditWriter, PinVerifier, SessionRepository
from .session_state import KioskPhase, KioskSession
from .settings import Settings


@dataclass(slots=True)
class KioskOrchestrator:
    settings: Settings
    sessions: SessionRepository
    biometric: BiometricGateway
    pin_verifier: PinVerifier
    audit_writer: AuditWriter

    async def start(self, kiosk_id: str) -> StartSessionResponse:
        try:
            self.settings.validate_kiosk_policy()
        except ValueError as exc:
            raise KioskError(503, str(exc).lower(), "The kiosk policy is not ready.") from None
        kiosk = await self.sessions.get_kiosk(kiosk_id)
        if kiosk is None:
            raise KioskError(404, "kiosk_unavailable", "This kiosk is not available.")
        session = KioskSession.create(
            session_id=str(uuid.uuid4()),
            correlation_id=str(uuid.uuid4()),
            kiosk_id=kiosk.kiosk_id,
            kiosk_name=kiosk.kiosk_name,
            timeout_seconds=self.settings.session_timeout_seconds or 0,
        )
        await self.sessions.save_session(session)
        return StartSessionResponse(
            session_id=session.session_id,
            correlation_id=session.correlation_id,
            kiosk_id=session.kiosk_id,
            kiosk_name=session.kiosk_name,
            SESSION_TIMEOUT_SECONDS=self.settings.session_timeout_seconds or 0,
        )

    async def _require(self, session_id: str) -> KioskSession:
        session = await self.sessions.get_session(session_id)
        if session is None:
            raise KioskError(404, "session_not_found", "This session is no longer available.")
        if session.is_expired():
            session.phase = KioskPhase.EXPIRED
            session.clear_sensitive()
            await self.sessions.save_session(session)
            raise KioskError(408, "session_expired", "This session has timed out. Please start again.")
        return session

    async def capture(self, session_id: str, image: bytes, content_type: str | None) -> CaptureResponse:
        session = await self._require(session_id)
        if session.phase is not KioskPhase.CAMERA:
            raise KioskError(409, "invalid_session_order", "Return to the current kiosk step.")
        result = await self.biometric.capture_and_match(image, content_type)
        session.capture_status = result.capture_status
        session.liveness_status = result.liveness_status
        session.match_status = result.match_status
        valid_match = (
            result.capture_status is CaptureStatus.READY
            and result.liveness_status is LivenessStatus.LIVE
            and result.match_status is MatchStatus.CONFIRMED
            and result.matched_candidate_token is not None
        )
        if valid_match:
            session.matched_candidate_token = result.matched_candidate_token
            session.phase = KioskPhase.PIN
        else:
            if result.match_status is MatchStatus.CONFIRMED:
                session.match_status = MatchStatus.ERROR
            session.clear_sensitive()
        await self.sessions.save_session(session)
        return CaptureResponse(
            session_id=session.session_id,
            correlation_id=session.correlation_id,
            capture_status=result.capture_status,
            liveness_status=result.liveness_status,
            match_status=session.match_status,
        )

    async def verify_pin(self, session_id: str, pin: str) -> DecisionResponse:
        session = await self._require(session_id)
        if session.phase is not KioskPhase.PIN or session.match_status is not MatchStatus.CONFIRMED or session.matched_candidate_token is None:
            raise KioskError(409, "invalid_session_order", "Complete face verification first.")
        citizen_id = str(session.matched_candidate_token)
        session.pin_attempts += 1
        try:
            accepted = await self.pin_verifier.verify(citizen_id, pin)
        except Exception:
            session.authorization_status = AuthorizationStatus.DENIED
            session.service_access_status = ServiceAccessStatus.DENIED
            session.phase = KioskPhase.DENIED
            session.clear_sensitive()
            await self.sessions.save_session(session)
            raise KioskError(503, "pin_service_unavailable", "Access was not granted. Please ask for assistance.") from None
        finally:
            pin = ""
        if not accepted:
            if session.pin_attempts >= (self.settings.pin_max_attempts or 0):
                session.pin_status = PinStatus.LOCKED
                session.phase = KioskPhase.DENIED
                session.clear_sensitive()
            else:
                session.pin_status = PinStatus.REJECTED
            session.authorization_status = AuthorizationStatus.DENIED
            session.service_access_status = ServiceAccessStatus.DENIED
            await self.sessions.save_session(session)
            return self._decision(session)

        session.pin_status = PinStatus.ACCEPTED
        try:
            audit_event_id, completed_at = await self.audit_writer.record_access_decision(session, citizen_id)
        except Exception:
            session.authorization_status = AuthorizationStatus.DENIED
            session.service_access_status = ServiceAccessStatus.DENIED
            session.phase = KioskPhase.DENIED
            session.clear_sensitive()
            await self.sessions.save_session(session)
            return self._decision(session)
        session.authorization_status = AuthorizationStatus.GRANTED
        session.service_access_status = ServiceAccessStatus.GRANTED
        session.phase = KioskPhase.COMPLETE
        session.clear_sensitive()
        await self.sessions.save_session(session)
        return self._decision(session, audit_event_id=audit_event_id, completed_at=completed_at.isoformat())

    async def cancel(self, session_id: str) -> None:
        session = await self.sessions.get_session(session_id)
        if session is None:
            return
        session.phase = KioskPhase.CANCELLED
        session.clear_sensitive()
        await self.sessions.save_session(session)

    @staticmethod
    def _decision(session: KioskSession, *, audit_event_id: str | None = None, completed_at: str | None = None) -> DecisionResponse:
        return DecisionResponse(
            session_id=session.session_id,
            correlation_id=session.correlation_id,
            pin_status=session.pin_status or PinStatus.REJECTED,
            authorization_status=session.authorization_status or AuthorizationStatus.DENIED,
            service_access_status=session.service_access_status or ServiceAccessStatus.DENIED,
            kiosk_id=session.kiosk_id if session.service_access_status is ServiceAccessStatus.GRANTED else None,
            kiosk_name=session.kiosk_name if session.service_access_status is ServiceAccessStatus.GRANTED else None,
            verification_completed_at=completed_at,
            audit_event_id=audit_event_id,
        )
