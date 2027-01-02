"""Keep multipart captures below Starlette's temporary-file rollover size."""

from fastapi import HTTPException, Request, Response
from fastapi.params import Form
from fastapi.routing import APIRoute
from starlette.formparsers import MultiPartParser
from starlette.types import Message

from ..errors import ApiError


class _UploadTooLarge(HTTPException):
    """FastAPI propagates HTTPException during body parsing."""


class FaceUploadRoute(APIRoute):
    def get_route_handler(self):
        handler = super().get_route_handler()
        if not self.body_field or not isinstance(self.body_field.field_info, Form):
            return handler

        async def bounded(request: Request) -> Response:
            # Count actual bytes, including form overhead, even without Content-Length.
            remaining = min(1024 * 1024, MultiPartParser.spool_max_size)

            async def receive() -> Message:
                nonlocal remaining
                message = await request.receive()
                remaining -= len(message.get("body", b""))
                if remaining < 0:
                    raise _UploadTooLarge(413)
                return message

            try:
                return await handler(Request(request.scope, receive=receive))
            except _UploadTooLarge:
                raise ApiError(413, "invalid_capture", "Send a smaller capture.") from None

        return bounded
