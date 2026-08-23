from __future__ import annotations

import logging


class SensitiveDataFilter(logging.Filter):
    BLOCKED = {
        "pin", "pin_hash", "pin_verifier", "facial_template", "template", "frame", "image",
        "candidate", "candidate_token", "score", "similarity", "pad_score", "database_url",
        "biometric_template_encryption_key", "authorization", "service_role", "citizen_id",
        "citizen_display_name", "embedding", "ciphertext", "nonce", "plaintext_pin",
    }

    def filter(self, record: logging.LogRecord) -> bool:
        if isinstance(record.args, dict):
            record.args = {
                key: "[REDACTED]" if str(key).lower() in self.BLOCKED else value
                for key, value in record.args.items()
            }
        return True


def configure_safe_logging(level: str) -> None:
    logging.basicConfig(level=getattr(logging, level, logging.INFO))
    for handler in logging.getLogger().handlers:
        handler.addFilter(SensitiveDataFilter())
