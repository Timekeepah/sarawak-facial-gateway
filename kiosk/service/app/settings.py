from __future__ import annotations

import os
from dataclasses import dataclass
from pathlib import Path


def _optional_float(name: str) -> float | None:
    value = os.getenv(name)
    return None if value is None or not value.strip() else float(value)


def _optional_int(name: str) -> int | None:
    value = os.getenv(name)
    return None if value is None or not value.strip() else int(value)


@dataclass(frozen=True, slots=True)
class Settings:
    app_env: str = "development"
    api_base_url: str = "http://127.0.0.1:8000"
    public_app_url: str = "http://127.0.0.1:5173"
    cors_allowed_origins: tuple[str, ...] = ("http://127.0.0.1:5173",)
    log_level: str = "INFO"
    database_url: str | None = None
    yunet_model_path: Path | None = None
    sface_model_path: Path | None = None
    pad_model_dir: Path | None = None
    sface_match_threshold: float = 0.363
    sface_ambiguity_margin: float | None = None
    pad_accept_threshold: float | None = None
    pad_reject_threshold: float | None = None
    biometric_template_encryption_key: str | None = None
    pin_max_attempts: int | None = None
    session_timeout_seconds: int | None = None
    paddleocr_lang: str | None = None
    paddleocr_model_dir: Path | None = None

    @classmethod
    def from_env(cls) -> "Settings":
        origins = tuple(x.strip() for x in os.getenv("CORS_ALLOWED_ORIGINS", "http://127.0.0.1:5173").split(",") if x.strip())
        if "*" in origins:
            raise ValueError("CORS_ALLOWED_ORIGINS_WILDCARD_FORBIDDEN")
        return cls(
            app_env=os.getenv("APP_ENV", "development"),
            api_base_url=os.getenv("API_BASE_URL", "http://127.0.0.1:8000"),
            public_app_url=os.getenv("PUBLIC_APP_URL", "http://127.0.0.1:5173"),
            cors_allowed_origins=origins,
            log_level=os.getenv("LOG_LEVEL", "INFO").upper(),
            database_url=os.getenv("DATABASE_URL") or None,
            yunet_model_path=Path(value) if (value := os.getenv("YUNET_MODEL_PATH")) else None,
            sface_model_path=Path(value) if (value := os.getenv("SFACE_MODEL_PATH")) else None,
            pad_model_dir=Path(value) if (value := os.getenv("PAD_MODEL_DIR")) else None,
            sface_match_threshold=float(os.getenv("SFACE_MATCH_THRESHOLD", "0.363")),
            sface_ambiguity_margin=_optional_float("SFACE_AMBIGUITY_MARGIN"),
            pad_accept_threshold=_optional_float("PAD_ACCEPT_THRESHOLD"),
            pad_reject_threshold=_optional_float("PAD_REJECT_THRESHOLD"),
            biometric_template_encryption_key=os.getenv("BIOMETRIC_TEMPLATE_ENCRYPTION_KEY") or None,
            pin_max_attempts=_optional_int("PIN_MAX_ATTEMPTS"),
            session_timeout_seconds=_optional_int("SESSION_TIMEOUT_SECONDS"),
            paddleocr_lang=os.getenv("PADDLEOCR_LANG") or None,
            paddleocr_model_dir=Path(value) if (value := os.getenv("PADDLEOCR_MODEL_DIR")) else None,
        )

    def validate_kiosk_policy(self) -> None:
        if self.pin_max_attempts is None or self.pin_max_attempts < 1:
            raise ValueError("PIN_POLICY_UNRESOLVED")
        if self.session_timeout_seconds is None or self.session_timeout_seconds < 1:
            raise ValueError("SESSION_POLICY_UNRESOLVED")
        if self.sface_ambiguity_margin is not None or self.pad_accept_threshold is not None or self.pad_reject_threshold is not None:
            raise ValueError("INACTIVE_THRESHOLD_CONFIGURED")
