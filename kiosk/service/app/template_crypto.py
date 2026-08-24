from __future__ import annotations

import base64
import json
from dataclasses import dataclass

from cryptography.exceptions import InvalidTag
from cryptography.hazmat.primitives.ciphers.aead import AESGCM


class TemplateCryptoError(ValueError):
    pass


@dataclass(frozen=True, slots=True)
class EncryptedTemplate:
    ciphertext: bytes
    nonce: bytes
    fingerprint: dict[str, object]


class TemplateCipher:
    def __init__(self, encoded_key: str):
        try:
            key = base64.urlsafe_b64decode(encoded_key.encode())
        except Exception as exc:
            raise TemplateCryptoError("TEMPLATE_KEY_INVALID") from exc
        if len(key) != 32:
            raise TemplateCryptoError("TEMPLATE_KEY_INVALID")
        self._cipher = AESGCM(key)

    @staticmethod
    def _aad(fingerprint: dict[str, object]) -> bytes:
        return json.dumps(fingerprint, sort_keys=True, separators=(",", ":")).encode()

    def encrypt(self, payload: bytes, fingerprint: dict[str, object]) -> EncryptedTemplate:
        if len(payload) != 512:
            raise TemplateCryptoError("TEMPLATE_PAYLOAD_INVALID")
        nonce = __import__("os").urandom(12)
        return EncryptedTemplate(self._cipher.encrypt(nonce, payload, self._aad(fingerprint)), nonce, fingerprint)

    def decrypt(self, record: EncryptedTemplate) -> bytes:
        if len(record.nonce) != 12:
            raise TemplateCryptoError("TEMPLATE_NONCE_INVALID")
        try:
            payload = self._cipher.decrypt(record.nonce, record.ciphertext, self._aad(record.fingerprint))
        except Exception as exc:
            raise TemplateCryptoError("TEMPLATE_DECRYPT_FAILED") from exc
        if len(payload) != 512:
            raise TemplateCryptoError("TEMPLATE_PAYLOAD_INVALID")
        return payload

    def decrypt_platform_bundle(
        self,
        record: EncryptedTemplate,
        *,
        citizen_id: str,
        expected_fingerprint_id: str,
    ) -> bytes:
        """Open the delivered platform's trusted AES-GCM template envelope."""

        fingerprint_id = record.fingerprint.get("fingerprint")
        if fingerprint_id != expected_fingerprint_id or len(record.fingerprint) != 1:
            raise TemplateCryptoError("TEMPLATE_FINGERPRINT_INVALID")
        if len(record.nonce) != 12 or not record.ciphertext.startswith(record.nonce):
            raise TemplateCryptoError("TEMPLATE_DECRYPT_FAILED")

        version = "sfg-aesgcm-v1"
        for pose in ("front", "right", "left"):
            aad = f"{citizen_id}|{pose}|{fingerprint_id}|{version}".encode("utf-8")
            try:
                opened = self._cipher.decrypt(record.nonce, record.ciphertext[12:], aad)
            except InvalidTag:
                continue
            try:
                document = json.loads(opened.decode("utf-8"))
                if document.get("pose") != pose or document.get("fingerprint") != fingerprint_id:
                    raise ValueError
                payload = base64.b64decode(document["template"], validate=True)
            except Exception as exc:
                raise TemplateCryptoError("TEMPLATE_PAYLOAD_INVALID") from exc
            if len(payload) != 512:
                raise TemplateCryptoError("TEMPLATE_PAYLOAD_INVALID")
            return payload

        raise TemplateCryptoError("TEMPLATE_DECRYPT_FAILED")
