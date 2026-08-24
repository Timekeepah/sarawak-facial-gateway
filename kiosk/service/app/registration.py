from __future__ import annotations

from dataclasses import dataclass
from typing import Any, Protocol

from pydantic import BaseModel, ConfigDict, Field

from .contracts import CaptureStatus, EnrolmentStatus, LivenessStatus, PinStatus, TemplateStatus
from .errors import KioskError
from .template_crypto import EncryptedTemplate, TemplateCipher


class AuthVerifier(Protocol):
    async def require_citizen(self, access_token: str, publishable_key: str) -> str: ...


class RegistrationRepository(Protocol):
    async def grant_consent(self, citizen_id: str) -> None: ...
    async def confirm_identity_details(self, citizen_id: str, full_name: str, ic: str) -> None: ...
    async def save_protected_template(
        self, citizen_id: str, encrypted: EncryptedTemplate, encryption_version: str
    ) -> str: ...
    async def set_pin_and_complete(self, citizen_id: str, pin: str) -> None: ...


class StrictRegistrationDto(BaseModel):
    model_config = ConfigDict(extra="forbid", str_strip_whitespace=True)


class ConsentResponse(StrictRegistrationDto):
    consent_status: str
    enrolment_status: EnrolmentStatus


class OCRResponse(StrictRegistrationDto):
    full_name: str | None
    ic: str | None
    requires_confirmation: bool


class ConfirmDetailsRequest(StrictRegistrationDto):
    full_name: str = Field(min_length=2, max_length=160)
    ic: str = Field(pattern=r"^\d{12}$")


class RegistrationFaceResponse(StrictRegistrationDto):
    capture_status: CaptureStatus
    liveness_status: LivenessStatus | None = None
    template_status: TemplateStatus | None = None


class RegistrationPinRequest(StrictRegistrationDto):
    pin: str = Field(pattern=r"^\d{6}$")


class RegistrationPinResponse(StrictRegistrationDto):
    pin_status: PinStatus
    enrolment_status: EnrolmentStatus


@dataclass(slots=True)
class RegistrationService:
    core: Any
    auth: AuthVerifier
    repository: RegistrationRepository
    cipher: TemplateCipher
    encryption_version: str

    async def require_citizen(self, access_token: str, publishable_key: str) -> str:
        try:
            return await self.auth.require_citizen(access_token, publishable_key)
        except Exception:
            raise KioskError(401, "authentication_required", "Sign in again to continue registration.") from None

    async def consent(self, citizen_id: str) -> ConsentResponse:
        try:
            await self.repository.grant_consent(citizen_id)
        except Exception:
            raise KioskError(503, "registration_store_unavailable", "Registration could not be updated.") from None
        return ConsentResponse(consent_status="CONSENT_GRANTED", enrolment_status=EnrolmentStatus.STARTED)

    async def confirm_details(self, citizen_id: str, full_name: str, ic: str) -> None:
        try:
            await self.repository.confirm_identity_details(citizen_id, full_name, ic)
        except Exception:
            raise KioskError(503, "registration_store_unavailable", "Registration details could not be updated.") from None

    async def scan_ic(self, citizen_id: str, image: bytes, media_type: str) -> OCRResponse:
        del citizen_id
        try:
            result = self.core.scan_ic(image, media_type)
            return OCRResponse.model_validate(result)
        except Exception:
            raise KioskError(422, "ocr_unavailable", "Use manual entry and confirm the details.") from None
        finally:
            image = b""

    async def capture_face(self, citizen_id: str, image: bytes, media_type: str) -> RegistrationFaceResponse:
        if media_type not in {"image/jpeg", "image/png"}:
            raise KioskError(415, "invalid_media_type", "Use a JPEG or PNG camera capture.")
        import cv2
        import numpy as np

        frame = cv2.imdecode(np.frombuffer(image, dtype=np.uint8), cv2.IMREAD_COLOR)
        image = b""
        if frame is None:
            return RegistrationFaceResponse(capture_status=CaptureStatus.INVALID)
        result = self.core.biometric.process_frame(frame)
        del frame
        capture_status = CaptureStatus(result.capture_status)
        liveness_status = LivenessStatus(result.liveness_status) if result.liveness_status else None
        if capture_status is not CaptureStatus.READY or liveness_status is not LivenessStatus.LIVE:
            return RegistrationFaceResponse(capture_status=capture_status, liveness_status=liveness_status)
        if result.template is None:
            raise KioskError(503, "template_generation_failed", "Face enrolment could not be completed.")

        from sfg_biometric_core.sface import serialize_template

        template = result.template
        payload = serialize_template(template)
        fingerprint = template.fingerprint.to_dict()
        try:
            encrypted = self.cipher.encrypt(payload, fingerprint)
            await self.repository.save_protected_template(citizen_id, encrypted, self.encryption_version)
        except Exception:
            raise KioskError(503, "template_store_unavailable", "Face enrolment could not be completed.") from None
        finally:
            payload = b""
            template = None
        return RegistrationFaceResponse(
            capture_status=CaptureStatus.READY,
            liveness_status=LivenessStatus.LIVE,
            template_status=TemplateStatus.ACTIVE,
        )

    async def set_pin(self, citizen_id: str, pin: str) -> RegistrationPinResponse:
        try:
            await self.repository.set_pin_and_complete(citizen_id, pin)
        except Exception:
            raise KioskError(503, "enrolment_not_ready", "Complete consent and face enrolment first.") from None
        finally:
            pin = ""
        return RegistrationPinResponse(pin_status=PinStatus.ACCEPTED, enrolment_status=EnrolmentStatus.COMPLETED)


class SupabaseAuthVerifier:
    def __init__(self, project_url: str):
        self.project_url = project_url.rstrip("/")

    async def require_citizen(self, access_token: str, publishable_key: str) -> str:
        import httpx

        async with httpx.AsyncClient(timeout=10.0) as client:
            response = await client.get(
                f"{self.project_url}/auth/v1/user",
                headers={"Authorization": f"Bearer {access_token}", "apikey": publishable_key},
            )
        if response.status_code != 200:
            raise PermissionError("AUTH_INVALID")
        payload = response.json()
        citizen_id = payload.get("id") if isinstance(payload, dict) else None
        if not isinstance(citizen_id, str) or not citizen_id:
            raise PermissionError("AUTH_INVALID")
        return citizen_id


__all__ = [
    "ConfirmDetailsRequest",
    "ConsentResponse",
    "OCRResponse",
    "RegistrationFaceResponse",
    "RegistrationPinRequest",
    "RegistrationPinResponse",
    "RegistrationService",
    "SupabaseAuthVerifier",
]
