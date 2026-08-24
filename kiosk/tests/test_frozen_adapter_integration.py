from __future__ import annotations

import base64
from pathlib import Path

import pytest

from app.biometric_adapter import FrozenCoreGateway
from app.contracts import CaptureStatus
from app.settings import Settings


ROOT = Path(__file__).resolve().parents[2]


class EmptyCandidates:
    async def load_eligible_templates(self):
        return ()


@pytest.mark.asyncio
async def test_adapter_loads_exact_frozen_models_and_rejects_invalid_capture():
    gateway = FrozenCoreGateway.from_settings(
        Settings(
            yunet_model_path=ROOT / "biometric-core/models/face_detection_yunet_2023mar.onnx",
            sface_model_path=ROOT / "biometric-core/models/face_recognition_sface_2021dec.onnx",
            pad_model_dir=ROOT / "biometric-core/models/silent_face",
            biometric_template_encryption_key=base64.urlsafe_b64encode(bytes(range(32))).decode(),
        ),
        candidates=EmptyCandidates(),
    )
    result = await gateway.capture_and_match(b"not-an-image", "image/jpeg")
    assert result.capture_status is CaptureStatus.INVALID
    assert gateway.sface.fingerprint.fingerprint_id()
