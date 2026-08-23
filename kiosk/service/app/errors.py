from __future__ import annotations


class KioskError(RuntimeError):
    def __init__(self, status_code: int, code: str, message: str):
        super().__init__(code)
        self.status_code = status_code
        self.code = code
        self.message = message


SAFE_GENERIC_ERROR = "The kiosk could not complete this step. Please try again or ask for assistance."
