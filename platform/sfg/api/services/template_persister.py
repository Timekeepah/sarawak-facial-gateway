"""Upload sealed template bundles to the hosted private biometric store.

This is the approved trusted-tier-to-Supabase connection for the platform
child's enrolment persistence. It speaks PostgREST RPC with a server-side
service credential; the browser never sees this secret and the kiosk never
touches this path.

Fails closed: any non-2xx, timeout, or malformed response raises and leaves the
local encrypted store untouched. Responses are reduced to ``template_id``
before logging, so no payload material can reach a log line.
"""

from __future__ import annotations

import logging
from typing import Any

import httpx

from .template_sealer import ENCRYPTION_VERSION, SealedTemplateBundle


LOGGER = logging.getLogger(__name__)

RPC_PATH = "/rest/v1/rpc/sfg_backend_complete_reenrolment"
REQUEST_TIMEOUT_SECONDS = 10.0


class TemplatePersistError(RuntimeError):
    """Raised when the hosted store refuses or fails to record a bundle."""

    def __init__(self, code: str) -> None:
        super().__init__(code)
        self.code = code


def _rpc_payload(
    citizen_id: str, bundle: SealedTemplateBundle
) -> dict[str, str]:
    return {
        "p_citizen_id": citizen_id,
        "p_encrypted_payload": bundle.encrypted_payload,
        "p_nonce": bundle.nonce,
        "p_compatibility_fingerprint": {"fingerprint": bundle.compatibility_fingerprint},
        "p_encryption_version": ENCRYPTION_VERSION,
    }


class SupabaseTemplatePersister:
    """Record one sealed bundle per completed enrolment session."""

    def __init__(
        self,
        *,
        supabase_url: str,
        backend_secret: str,
        client: Any | None = None,
    ) -> None:
        if not supabase_url or not backend_secret:
            raise TemplatePersistError("PERSIST_NOT_CONFIGURED")
        base = supabase_url.rstrip("/")
        # Defense in depth: refuse to send the secret over plaintext transport.
        if not (base.startswith("https://") or base.rsplit(":", 1)[-1].strip("/") == "54321"):
            raise TemplatePersistError("PERSIST_INSECURE_URL")
        self._url = f"{base}{RPC_PATH}"
        self._secret = backend_secret
        self._client = client

    def _request(self, payload: dict[str, Any]) -> httpx.Response:
        headers = {
            "Authorization": f"Bearer {self._secret}",
            "apikey": self._secret,
            "Content-Type": "application/json",
            "Prefer": "return=representation",
        }
        sender = self._client or httpx
        return sender.post(
            self._url,
            json=payload,
            headers=headers,
            timeout=REQUEST_TIMEOUT_SECONDS,
        )

    def persist(
        self,
        *,
        citizen_id: str,
        pose: str,
        bundle: SealedTemplateBundle,
    ) -> str:
        """Upload one bundle; returns the hosted template id on success."""

        del pose  # bound inside the sealed AAD; the RPC contract has no pose field
        try:
            response = self._request(_rpc_payload(citizen_id, bundle))
        except Exception as exc:
            LOGGER.warning("biometric persist=unreachable detail=%s", type(exc).__name__)
            raise TemplatePersistError("PERSIST_UNREACHABLE") from None
        if response.status_code == 401 or response.status_code == 403:
            raise TemplatePersistError("PERSIST_FORBIDDEN")
        if response.status_code == 404:
            raise TemplatePersistError("PERSIST_RPC_MISSING")
        if response.status_code // 100 != 2:
            # Status only: response bodies may echo request fragments.
            LOGGER.warning("biometric persist=refused status=%s", response.status_code)
            raise TemplatePersistError("PERSIST_REFUSED")
        try:
            body = response.json()
        except Exception:
            raise TemplatePersistError("PERSIST_MALFORMED_RESPONSE") from None
        rows = body if isinstance(body, list) else [body]
        template_id = None
        for row in rows:
            if isinstance(row, dict) and isinstance(row.get("template_id"), str):
                template_id = row["template_id"]
                break
        if not template_id:
            raise TemplatePersistError("PERSIST_MALFORMED_RESPONSE")
        return template_id


__all__ = ["SupabaseTemplatePersister", "TemplatePersistError"]
