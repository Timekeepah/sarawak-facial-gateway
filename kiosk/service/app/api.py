from __future__ import annotations

from fastapi import APIRouter, Request, Response

from .contracts import CaptureResponse, DecisionResponse, PinRequest, StartSessionRequest, StartSessionResponse


router = APIRouter(prefix="/api/kiosk", tags=["kiosk"])


@router.post("/sessions", response_model=StartSessionResponse)
async def start_session(payload: StartSessionRequest, request: Request) -> StartSessionResponse:
    return await request.app.state.orchestrator.start(payload.kiosk_id)


@router.post("/sessions/{session_id}/capture", response_model=CaptureResponse)
async def capture(session_id: str, request: Request) -> CaptureResponse:
    content_type = request.headers.get("content-type", "").split(";", 1)[0].strip().lower()
    body = await request.body()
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
