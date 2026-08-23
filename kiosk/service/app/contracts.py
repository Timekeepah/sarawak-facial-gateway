from __future__ import annotations

from enum import Enum

from pydantic import BaseModel, ConfigDict, Field


CANONICAL_SHARED_FIELDS = frozenset(
    {
        "citizen_id", "citizen_display_name", "session_id", "correlation_id", "template_id",
        "enrolment_status", "consent_status", "template_status", "capture_status",
        "liveness_status", "match_status", "identity_confirmation_status", "pin_status",
        "authorization_status", "service_access_status", "kiosk_id", "kiosk_name",
        "verification_completed_at", "audit_event_id", "audit_event_type", "facial_template", "pin",
    }
)

CANONICAL_CONFIG_NAMES = frozenset(
    {
        "APP_ENV", "API_BASE_URL", "PUBLIC_APP_URL", "CORS_ALLOWED_ORIGINS", "LOG_LEVEL",
        "DATABASE_URL", "YUNET_MODEL_PATH", "SFACE_MODEL_PATH", "PAD_MODEL_DIR",
        "SFACE_MATCH_THRESHOLD", "SFACE_AMBIGUITY_MARGIN", "PAD_ACCEPT_THRESHOLD",
        "PAD_REJECT_THRESHOLD", "BIOMETRIC_TEMPLATE_ENCRYPTION_KEY", "PIN_MAX_ATTEMPTS",
        "SESSION_TIMEOUT_SECONDS", "PADDLEOCR_LANG", "PADDLEOCR_MODEL_DIR",
    }
)


class StringEnum(str, Enum):
    pass


class EnrolmentStatus(StringEnum):
    STARTED = "ENROLMENT_STARTED"
    COMPLETED = "ENROLMENT_COMPLETED"
    FAILED = "ENROLMENT_FAILED"
    CANCELLED = "ENROLMENT_CANCELLED"


class ConsentStatus(StringEnum):
    GRANTED = "CONSENT_GRANTED"
    WITHDRAWN = "CONSENT_WITHDRAWN"
    REQUIRED = "CONSENT_REQUIRED"


class TemplateStatus(StringEnum):
    ACTIVE = "TEMPLATE_ACTIVE"
    REVOKED = "TEMPLATE_REVOKED"


class CaptureStatus(StringEnum):
    READY = "CAPTURE_READY"
    NO_FACE = "NO_FACE"
    MULTIPLE = "MULTIPLE_FACES"
    INVALID = "INVALID_CAPTURE"
    CAMERA_ERROR = "CAMERA_ERROR"


class LivenessStatus(StringEnum):
    LIVE = "PAD_LIVE"
    REJECT = "PAD_REJECT"
    UNCERTAIN = "PAD_UNCERTAIN"
    ERROR = "PAD_ERROR"


class MatchStatus(StringEnum):
    CONFIRMED = "MATCH_CONFIRMED"
    NO_MATCH = "NO_MATCH"
    AMBIGUOUS = "AMBIGUOUS_MATCH"
    ERROR = "MATCH_ERROR"


class IdentityConfirmationStatus(StringEnum):
    REQUIRED = "IDENTITY_CONFIRMATION_REQUIRED"
    CONFIRMED = "IDENTITY_CONFIRMED"
    REJECTED = "IDENTITY_REJECTED"


class PinStatus(StringEnum):
    ACCEPTED = "PIN_ACCEPTED"
    REJECTED = "PIN_REJECTED"
    LOCKED = "PIN_LOCKED"


class AuthorizationStatus(StringEnum):
    GRANTED = "AUTHORIZATION_GRANTED"
    DENIED = "AUTHORIZATION_DENIED"


class ServiceAccessStatus(StringEnum):
    GRANTED = "SERVICE_ACCESS_GRANTED"
    DENIED = "SERVICE_ACCESS_DENIED"


CANONICAL_STATUS_FAMILIES = {
    "enrolment_status": tuple(item.value for item in EnrolmentStatus),
    "consent_status": tuple(item.value for item in ConsentStatus),
    "template_status": tuple(item.value for item in TemplateStatus),
    "capture_status": tuple(item.value for item in CaptureStatus),
    "liveness_status": tuple(item.value for item in LivenessStatus),
    "match_status": tuple(item.value for item in MatchStatus),
    "identity_confirmation_status": tuple(item.value for item in IdentityConfirmationStatus),
    "pin_status": tuple(item.value for item in PinStatus),
    "authorization_status": tuple(item.value for item in AuthorizationStatus),
    "service_access_status": tuple(item.value for item in ServiceAccessStatus),
}


class StrictDto(BaseModel):
    model_config = ConfigDict(extra="forbid", str_strip_whitespace=True)


class StartSessionRequest(StrictDto):
    kiosk_id: str = Field(min_length=1, max_length=120)


class StartSessionResponse(StrictDto):
    session_id: str
    correlation_id: str
    kiosk_id: str
    kiosk_name: str
    SESSION_TIMEOUT_SECONDS: int = Field(gt=0)


class CaptureResponse(StrictDto):
    session_id: str
    correlation_id: str
    capture_status: CaptureStatus
    liveness_status: LivenessStatus | None = None
    match_status: MatchStatus | None = None


class PinRequest(StrictDto):
    pin: str = Field(min_length=1, max_length=128)


class DecisionResponse(StrictDto):
    session_id: str
    correlation_id: str
    pin_status: PinStatus
    authorization_status: AuthorizationStatus
    service_access_status: ServiceAccessStatus
    citizen_display_name: str | None = None
    kiosk_id: str | None = None
    kiosk_name: str | None = None
    verification_completed_at: str | None = None
    audit_event_id: str | None = None


class ErrorResponse(StrictDto):
    error: str
    message: str
