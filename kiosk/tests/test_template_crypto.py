from __future__ import annotations

import base64
import os

import pytest

from app.template_crypto import EncryptedTemplate, TemplateCipher, TemplateCryptoError


def test_template_cipher_round_trip_and_tamper_rejection():
    cipher = TemplateCipher(base64.urlsafe_b64encode(os.urandom(32)).decode())
    fingerprint = {"model": "frozen-test", "shape": [1, 128]}
    encrypted = cipher.encrypt(b"x" * 512, fingerprint)
    assert cipher.decrypt(encrypted) == b"x" * 512
    tampered = EncryptedTemplate(encrypted.ciphertext[:-1] + bytes([encrypted.ciphertext[-1] ^ 1]), encrypted.nonce, fingerprint)
    with pytest.raises(TemplateCryptoError, match="TEMPLATE_DECRYPT_FAILED"):
        cipher.decrypt(tampered)


def test_template_cipher_rejects_wrong_key_size_and_payload():
    with pytest.raises(TemplateCryptoError, match="TEMPLATE_KEY_INVALID"):
        TemplateCipher(base64.urlsafe_b64encode(b"short").decode())
    cipher = TemplateCipher(base64.urlsafe_b64encode(os.urandom(32)).decode())
    with pytest.raises(TemplateCryptoError, match="TEMPLATE_PAYLOAD_INVALID"):
        cipher.encrypt(b"wrong", {})
