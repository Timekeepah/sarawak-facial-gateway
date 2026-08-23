from __future__ import annotations

from fastapi import FastAPI, Request
from fastapi.exceptions import RequestValidationError
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse, Response

from .api import router
from .biometric_adapter import BiometricGateway, UnavailableBiometricGateway
from .contracts import ErrorResponse
from .errors import KioskError, SAFE_GENERIC_ERROR
from .orchestrator import KioskOrchestrator
from .repositories import AuditWriter, MemoryRepository, PinVerifier, SessionRepository, UnavailableAuditWriter, UnavailablePinVerifier
from .registration import RegistrationService
from .registration_api import router as registration_router
from .safe_logging import configure_safe_logging
from .settings import Settings


def create_app(
    settings: Settings | None = None,
    *,
    sessions: SessionRepository | None = None,
    biometric: BiometricGateway | None = None,
    pin_verifier: PinVerifier | None = None,
    audit_writer: AuditWriter | None = None,
    registration: RegistrationService | None = None,
) -> FastAPI:
    resolved = settings or Settings.from_env()
    configure_safe_logging(resolved.log_level)
    app = FastAPI(title="SFG Kiosk API", version="1.0.0", docs_url=None, redoc_url=None, openapi_url=None)
    app.add_middleware(
        CORSMiddleware,
        allow_origins=list(resolved.cors_allowed_origins),
        allow_credentials=False,
        allow_methods=["GET", "POST", "OPTIONS"],
        allow_headers=["Content-Type", "Authorization", "apikey"],
    )
    app.state.orchestrator = KioskOrchestrator(
        resolved,
        sessions or MemoryRepository(),
        biometric or UnavailableBiometricGateway(),
        pin_verifier or UnavailablePinVerifier(),
        audit_writer or UnavailableAuditWriter(),
    )
    app.state.registration = registration
    app.include_router(router)
    app.include_router(registration_router)

    @app.middleware("http")
    async def protect_kiosk_responses(request: Request, call_next):
        response = await call_next(request)
        if request.url.path.startswith(("/api/kiosk/", "/api/registration/")):
            response.headers["Cache-Control"] = "no-store"
            response.headers["Pragma"] = "no-cache"
            response.headers["X-Content-Type-Options"] = "nosniff"
            response.headers["Referrer-Policy"] = "no-referrer"
        return response

    @app.get("/health", status_code=204)
    async def health() -> Response:
        return Response(status_code=204, headers={"Cache-Control": "no-store"})

    @app.exception_handler(KioskError)
    async def kiosk_error(_: Request, exc: KioskError) -> JSONResponse:
        return JSONResponse(
            status_code=exc.status_code,
            content=ErrorResponse(error=exc.code, message=exc.message).model_dump(),
            headers={"Cache-Control": "no-store"},
        )

    @app.exception_handler(RequestValidationError)
    async def validation_error(_: Request, __: RequestValidationError) -> JSONResponse:
        return JSONResponse(
            status_code=422,
            content=ErrorResponse(error="invalid_request", message="Check the submitted information and try again.").model_dump(),
            headers={"Cache-Control": "no-store"},
        )

    @app.exception_handler(Exception)
    async def unknown_error(_: Request, __: Exception) -> JSONResponse:
        return JSONResponse(
            status_code=500,
            content=ErrorResponse(error="service_error", message=SAFE_GENERIC_ERROR).model_dump(),
            headers={"Cache-Control": "no-store"},
        )
    return app


app = create_app()
