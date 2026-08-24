from __future__ import annotations

import base64
import importlib.util
from pathlib import Path
import sys
from types import SimpleNamespace

import pytest

from app.biometric_adapter import FrozenCoreGateway
from app.repositories import ProtectedTemplateRecord
from app.template_crypto import EncryptedTemplate, TemplateCipher, TemplateCryptoError


ROOT = Path(__file__).resolve().parents[2]
PLATFORM_SEALER = ROOT / "platform" / "sfg" / "api" / "services" / "template_sealer.py"


def _load_platform_sealer():
    spec = importlib.util.spec_from_file_location("delivered_platform_template_sealer", PLATFORM_SEALER)
    assert spec and spec.loader
    module = importlib.util.module_from_spec(spec)
    sys.modules[spec.name] = module
    spec.loader.exec_module(module)
    return module


def test_kiosk_decrypts_delivered_platform_template_envelope():
    platform = _load_platform_sealer()
    key = bytes(range(32))
    encoded_key = base64.urlsafe_b64encode(key).decode("ascii")
    fingerprint_id = "a18bbbd47a57d14d"
    citizen_id = "11111111-1111-1111-1111-111111111111"
    payload = bytes(range(256)) * 2
    bundle = platform.seal_template_bundle(
        citizen_id=citizen_id,
        pose="front",
        payload_base64=base64.b64encode(payload).decode("ascii"),
        fingerprint_id=fingerprint_id,
        key=key,
    )
    record = EncryptedTemplate(
        ciphertext=base64.b64decode(bundle.encrypted_payload, validate=True),
        nonce=base64.b64decode(bundle.nonce, validate=True),
        fingerprint={"fingerprint": fingerprint_id},
    )

    decrypted = TemplateCipher(encoded_key).decrypt_platform_bundle(
        record,
        citizen_id=citizen_id,
        expected_fingerprint_id=fingerprint_id,
    )

    assert decrypted == payload


def test_platform_template_envelope_is_bound_to_citizen():
    platform = _load_platform_sealer()
    key = bytes(range(32))
    encoded_key = base64.urlsafe_b64encode(key).decode("ascii")
    fingerprint_id = "a18bbbd47a57d14d"
    payload = b"x" * 512
    bundle = platform.seal_template_bundle(
        citizen_id="11111111-1111-1111-1111-111111111111",
        pose="right",
        payload_base64=base64.b64encode(payload).decode("ascii"),
        fingerprint_id=fingerprint_id,
        key=key,
    )
    record = EncryptedTemplate(
        ciphertext=base64.b64decode(bundle.encrypted_payload, validate=True),
        nonce=base64.b64decode(bundle.nonce, validate=True),
        fingerprint={"fingerprint": fingerprint_id},
    )

    with pytest.raises(TemplateCryptoError, match="TEMPLATE_DECRYPT_FAILED"):
        TemplateCipher(encoded_key).decrypt_platform_bundle(
            record,
            citizen_id="22222222-2222-2222-2222-222222222222",
            expected_fingerprint_id=fingerprint_id,
        )


def test_frozen_gateway_accepts_platform_fingerprint_projection():
    platform = _load_platform_sealer()
    key = bytes(range(32))
    encoded_key = base64.urlsafe_b64encode(key).decode("ascii")
    citizen_id = "11111111-1111-1111-1111-111111111111"
    fingerprint_id = "a18bbbd47a57d14d"
    payload = b"z" * 512
    bundle = platform.seal_template_bundle(
        citizen_id=citizen_id,
        pose="left",
        payload_base64=base64.b64encode(payload).decode("ascii"),
        fingerprint_id=fingerprint_id,
        key=key,
    )
    expected_fingerprint = SimpleNamespace(fingerprint_id=lambda: fingerprint_id)
    gateway = FrozenCoreGateway(
        core=None,
        sface=SimpleNamespace(fingerprint=expected_fingerprint),
        candidates=None,
        cipher=TemplateCipher(encoded_key),
        threshold=0.363,
    )
    record = ProtectedTemplateRecord(
        template_id="template-1",
        citizen_id=citizen_id,
        ciphertext=base64.b64decode(bundle.encrypted_payload, validate=True),
        nonce=base64.b64decode(bundle.nonce, validate=True),
        fingerprint={"fingerprint": fingerprint_id},
    )

    decrypted, fingerprint = gateway._decrypt_candidate(record)

    assert decrypted == payload
    assert fingerprint is expected_fingerprint
