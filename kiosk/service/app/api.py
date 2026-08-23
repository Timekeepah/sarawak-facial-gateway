from __future__ import annotations

from fastapi import APIRouter, Request, Response

from .biometric_adapter import FrozenCoreGateway
from .contracts import CaptureResponse, DecisionResponse, PinRequest, StartSessionRequest, StartSessionResponse
from .errors import KioskError


router = APIRouter(prefix="/api/kiosk", tags=["kiosk"])


async def _read_bounded_capture(request: Request) -> bytes:
    buffer = bytearray()
    try:
        async for chunk in request.stream():
            if len(buffer) + len(chunk) > FrozenCoreGateway.MAX_CAPTURE_BYTES:
                raise KioskError(413, "invalid_capture", "The camera capture could not be processed.")
            buffer.extend(chunk)
        return bytes(buffer)
    finally:
        buffer.clear()


@router.post("/sessions", response_model=StartSessionResponse)
async def start_session(payload: StartSessionRequest, request: Request) -> StartSessionResponse:
    return await request.app.state.orchestrator.start(payload.kiosk_id)


@router.post("/sessions/{session_id}/capture", response_model=CaptureResponse)
async def capture(session_id: str, request: Request) -> CaptureResponse:
    content_type = request.headers.get("content-type", "").split(";", 1)[0].strip().lower()
    body = await _read_bounded_capture(request)
    try:
        return await request.app.state.orchestrator.capture(session_id, body, content_type)
    finally:
        body = b""


@router.post("/sessions/{session_id}/pin", response_model=DecisionResponse)
async def verify_pin(session_id: str, payload: PinRequest, request: Request) -> DecisionResponse:
    try:
        return await request.app.state.orchestrator.verify_pin(session_id, payload.pin)
    finally:
        payload.pin = ""


@router.post("/sessions/{session_id}/cancel", status_code=204)
async def cancel(session_id: str, request: Request) -> Response:
    await request.app.state.orchestrator.cancel(session_id)
    return Response(status_code=204)
