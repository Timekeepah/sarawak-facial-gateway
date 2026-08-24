from __future__ import annotations

import base64
import hashlib
import hmac
from collections.abc import Awaitable, Callable
from datetime import datetime
from typing import Any

from .repositories import KioskRecord, MemoryRepository, ProtectedTemplateRecord
from .session_state import KioskSession
from .template_crypto import EncryptedTemplate


Transport = Callable[[str, dict[str, object], dict[str, str]], Awaitable[dict[str, object]]]


def _compact(value: object) -> str:
    """Drop the line wrapping Postgres adds to base64-encoded bytea."""

    return "".join(str(value).split())


class EdgeSessionRepository:
    """Use Edge for the kiosk registry and memory only for transient sessions."""

    def __init__(self, registry: Any, transient: MemoryRepository | None = None) -> None:
        self.registry = registry
        self.transient = transient or MemoryRepository(kiosks=())

    async def get_kiosk(self, kiosk_id: str) -> KioskRecord | None:
        return await self.registry.get_kiosk(kiosk_id)

    async def save_session(self, session: KioskSession) -> None:
        await self.transient.save_session(session)

    async def get_session(self, session_id: str) -> KioskSession | None:
        return await self.transient.get_session(session_id)


class SupabaseEdgeAdapter:
    """Trusted FastAPI-to-Supabase adapter; its derived credential never enters the browser."""

    def __init__(
        self,
        endpoint: str,
        encoded_template_key: str,
        *,
        approved_encryption_version: str,
        transport: Transport | None = None,
    ) -> None:
        try:
            raw_key = base64.urlsafe_b64decode(encoded_template_key.encode())
        except Exception as exc:
            raise ValueError("TEMPLATE_KEY_INVALID") from exc
        if len(raw_key) != 32:
            raise ValueError("TEMPLATE_KEY_INVALID")
        self.endpoint = endpoint
        self._backend_token = hmac.new(raw_key, b"sfg-edge-backend-v1", hashlib.sha256).hexdigest()
        self._approved_encryption_version = approved_encryption_version
        self._transport = transport or self._http_post

    @staticmethod
    async def _http_post(url: str, payload: dict[str, object], headers: dict[str, str]) -> dict[str, object]:
        import httpx

        async with httpx.AsyncClient(timeout=20.0) as client:
            response = await client.post(url, json=payload, headers=headers)
        response.raise_for_status()
        result = response.json()
        if not isinstance(result, dict):
            raise RuntimeError("SUPABASE_ADAPTER_RESPONSE_INVALID")
        return result

    async def _request(self, payload: dict[str, object]) -> dict[str, object]:
        return await self._transport(
            self.endpoint,
            payload,
            {"X-SFG-Backend-Key": self._backend_token, "Content-Type": "application/json"},
        )

    async def get_kiosk(self, kiosk_id: str) -> KioskRecord | None:
        result = await self._request({"action": "get_kiosk", "kiosk_id": kiosk_id})
        kiosk = result.get("kiosk")
        if kiosk is None:
            return None
        if not isinstance(kiosk, dict) or not isinstance(kiosk.get("kiosk_id"), str) or not isinstance(kiosk.get("kiosk_name"), str):
            raise RuntimeError("KIOSK_RECORD_INVALID")
        return KioskRecord(kiosk["kiosk_id"], kiosk["kiosk_name"])

    async def load_eligible_templates(self) -> tuple[ProtectedTemplateRecord, ...]:
        result = await self._request({
            "action": "load_templates",
            "encryption_version": self._approved_encryption_version,
        })
        values = result.get("templates")
        if not isinstance(values, list):
            raise RuntimeError("PROTECTED_TEMPLATE_RESPONSE_INVALID")
        records: list[ProtectedTemplateRecord] = []
        for item in values:
            if not isinstance(item, dict) or not isinstance(item.get("compatibility_fingerprint"), dict):
                raise RuntimeError("PROTECTED_TEMPLATE_RECORD_INVALID")
            records.append(ProtectedTemplateRecord(
                template_id=str(item["template_id"]),
                citizen_id=str(item["citizen_id"]),
                # Postgres encode(bytea,'base64') wraps at 76 chars, so strip whitespace
                # before strict decoding.
                ciphertext=base64.b64decode(_compact(item["encrypted_payload"]), validate=True),
                nonce=base64.b64decode(_compact(item["nonce"]), validate=True),
                fingerprint=item["compatibility_fingerprint"],
            ))
        return tuple(records)

    async def grant_consent(self, citizen_id: str) -> None:
        await self._request({"action": "grant_consent", "citizen_id": citizen_id})

    async def confirm_identity_details(self, citizen_id: str, full_name: str, ic: str) -> None:
        await self._request({"action": "confirm_details", "citizen_id": citizen_id, "full_name": full_name, "ic": ic})

    async def save_protected_template(
        self, citizen_id: str, encrypted: EncryptedTemplate, encryption_version: str
    ) -> str:
        result = await self._request({
            "action": "save_template",
            "citizen_id": citizen_id,
            "encrypted_payload": base64.b64encode(encrypted.ciphertext).decode("ascii"),
            "nonce": base64.b64encode(encrypted.nonce).decode("ascii"),
            "compatibility_fingerprint": encrypted.fingerprint,
            "encryption_version": encryption_version,
        })
        template_id = result.get("template_id")
        if not isinstance(template_id, str):
            raise RuntimeError("PROTECTED_TEMPLATE_WRITE_FAILED")
        return template_id

    async def set_pin_and_complete(self, citizen_id: str, pin: str) -> None:
        try:
            await self._request({"action": "set_pin", "citizen_id": citizen_id, "pin": pin})
        finally:
            pin = ""

    async def verify(self, citizen_id: str, pin: str) -> bool:
        try:
            result = await self._request({"action": "verify_pin", "citizen_id": citizen_id, "pin": pin})
            return result.get("accepted") is True
        finally:
            pin = ""

    async def record_access_decision(self, session: KioskSession, citizen_id: str) -> tuple[str, datetime]:
        result = await self._request({
            "action": "record_audit",
            "correlation_id": session.correlation_id,
            "citizen_id": citizen_id,
            "kiosk_id": session.kiosk_id,
        })
        audit_id = result.get("audit_event_id")
        completed_at = result.get("verification_completed_at")
        if not isinstance(audit_id, str) or not isinstance(completed_at, str):
            raise RuntimeError("AUDIT_RESPONSE_INVALID")
        return audit_id, datetime.fromisoformat(completed_at.replace("Z", "+00:00"))


__all__ = ["EdgeSessionRepository", "SupabaseEdgeAdapter"]
