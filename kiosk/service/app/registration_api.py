from __future__ import annotations

from fastapi import APIRouter, Request

from .biometric_adapter import FrozenCoreGateway
from .errors import KioskError
from .registration import (
    ConfirmDetailsRequest,
    ConsentResponse,
    OCRResponse,
    RegistrationFaceResponse,
    RegistrationPinRequest,
    RegistrationPinResponse,
)


router = APIRouter(prefix="/api/registration", tags=["registration"])


async def _citizen_id(
    request: Request,
) -> str:
    service = getattr(request.app.state, "registration", None)
    if service is None:
        raise KioskError(503, "registration_unavailable", "Registration is temporarily unavailable.")
    authorization = request.headers.get("authorization")
    publishable_key = request.headers.get("apikey")
    if not authorization or not authorization.startswith("Bearer ") or not publishable_key:
        raise KioskError(401, "authentication_required", "Sign in again to continue registration.")
    return await service.require_citizen(authorization.removeprefix("Bearer ").strip(), publishable_key)


async def _read_bounded(request: Request, limit: int) -> bytes:
    buffer = bytearray()
    try:
        async for chunk in request.stream():
            if len(buffer) + len(chunk) > limit:
                raise KioskError(413, "invalid_capture", "The uploaded image could not be processed.")
            buffer.extend(chunk)
        return bytes(buffer)
    finally:
        buffer.clear()


@router.post("/consent", response_model=ConsentResponse)
async def consent(request: Request) -> ConsentResponse:
    verified = await _citizen_id(request)
    return await request.app.state.registration.consent(verified)


@router.post("/details", status_code=204)
async def details(payload: ConfirmDetailsRequest, request: Request) -> None:
    verified = await _citizen_id(request)
    await request.app.state.registration.confirm_details(verified, payload.full_name, payload.ic)


@router.post("/ocr/ic", response_model=OCRResponse)
async def scan_ic(request: Request) -> OCRResponse:
    verified = await _citizen_id(request)
    media_type = request.headers.get("content-type", "").split(";", 1)[0].strip().lower()
    body = await _read_bounded(request, 5 * 1024 * 1024)
    return await request.app.state.registration.scan_ic(verified, body, media_type)


@router.post("/face", response_model=RegistrationFaceResponse)
async def face(request: Request) -> RegistrationFaceResponse:
    verified = await _citizen_id(request)
    media_type = request.headers.get("content-type", "").split(";", 1)[0].strip().lower()
    body = await _read_bounded(request, FrozenCoreGateway.MAX_CAPTURE_BYTES)
    return await request.app.state.registration.capture_face(verified, body, media_type)


@router.post("/pin", response_model=RegistrationPinResponse)
async def pin(payload: RegistrationPinRequest, request: Request) -> RegistrationPinResponse:
    verified = await _citizen_id(request)
    try:
        return await request.app.state.registration.set_pin(verified, payload.pin)
    finally:
        payload.pin = ""
