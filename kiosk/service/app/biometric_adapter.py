from __future__ import annotations

from dataclasses import dataclass
from typing import Any, Protocol

from .contracts import CaptureStatus, LivenessStatus, MatchStatus
from .errors import KioskError
from .repositories import CandidateRepository
from .template_crypto import EncryptedTemplate, TemplateCipher


@dataclass(frozen=True, slots=True)
class CaptureMatchResult:
    capture_status: CaptureStatus
    liveness_status: LivenessStatus | None = None
    match_status: MatchStatus | None = None
    matched_candidate_token: Any | None = None


class BiometricGateway(Protocol):
    async def capture_and_match(self, image: bytes, content_type: str | None) -> CaptureMatchResult: ...


class UnavailableBiometricGateway(BiometricGateway):
    async def capture_and_match(self, image: bytes, content_type: str | None) -> CaptureMatchResult:
        del image, content_type
        raise KioskError(503, "biometric_service_unavailable", "Face verification is temporarily unavailable.")


class FrozenCoreGateway(BiometricGateway):
    """Exact frozen core adapter. No model, preprocessing, template, or metric changes live here."""

    MAX_CAPTURE_BYTES = 2 * 1024 * 1024

    def __init__(self, *, core: Any, sface: Any, candidates: CandidateRepository, cipher: TemplateCipher, threshold: float):
        self.core = core
        self.sface = sface
        self.candidates = candidates
        self.cipher = cipher
        self.threshold = threshold

    @classmethod
    def from_settings(cls, settings: Any, *, candidates: CandidateRepository) -> "FrozenCoreGateway":
        if not all((settings.yunet_model_path, settings.sface_model_path, settings.pad_model_dir)):
            raise KioskError(503, "model_configuration_missing", "Face verification is temporarily unavailable.")
        if not settings.biometric_template_encryption_key:
            raise KioskError(503, "template_key_missing", "Face verification is temporarily unavailable.")
        from sfg_biometric_core import BiometricCorePipeline
        from sfg_biometric_core.sface import SFaceEngine
        from sfg_biometric_core.silent_face_pad import SilentFacePAD
        from sfg_biometric_core.yunet import YuNetDetector

        detector = YuNetDetector.from_model_path(settings.yunet_model_path)
        pad = SilentFacePAD.from_model_dir(settings.pad_model_dir)
        sface = SFaceEngine.from_model_path(settings.sface_model_path)
        return cls(
            core=BiometricCorePipeline(detector=detector, pad=pad, sface=sface),
            sface=sface,
            candidates=candidates,
            cipher=TemplateCipher(settings.biometric_template_encryption_key),
            threshold=settings.sface_match_threshold,
        )

    @staticmethod
    def _fingerprint_from_dict(value: dict[str, object]) -> Any:
        from sfg_biometric_core.compatibility import CompatibilityFingerprint

        normalized = dict(value)
        normalized["landmark_order"] = tuple(normalized["landmark_order"])
        normalized["template_shape"] = tuple(normalized["template_shape"])
        return CompatibilityFingerprint(**normalized)

    def _decrypt_candidate(self, record: Any) -> tuple[bytes, Any]:
        if set(record.fingerprint) == {"fingerprint"}:
            expected = self.sface.fingerprint
            payload = self.cipher.decrypt_platform_bundle(
                EncryptedTemplate(record.ciphertext, record.nonce, record.fingerprint),
                citizen_id=record.citizen_id,
                expected_fingerprint_id=expected.fingerprint_id(),
            )
            return payload, expected
        fingerprint = self._fingerprint_from_dict(record.fingerprint)
        payload = self.cipher.decrypt(
            EncryptedTemplate(record.ciphertext, record.nonce, record.fingerprint)
        )
        return payload, fingerprint

    async def capture_and_match(self, image: bytes, content_type: str | None) -> CaptureMatchResult:
        if content_type not in {"image/jpeg", "image/png"}:
            raise KioskError(415, "invalid_media_type", "Use a JPEG or PNG camera capture.")
        if not image or len(image) > self.MAX_CAPTURE_BYTES:
            raise KioskError(413, "invalid_capture", "The camera capture could not be processed.")
        import cv2
        import numpy as np

        frame = cv2.imdecode(np.frombuffer(image, dtype=np.uint8), cv2.IMREAD_COLOR)
        del image
        if frame is None:
            return CaptureMatchResult(CaptureStatus.INVALID)
        result = self.core.process_frame(frame)
        del frame
        capture = CaptureStatus(result.capture_status)
        liveness = LivenessStatus(result.liveness_status) if result.liveness_status else None
        if capture is not CaptureStatus.READY or liveness is not LivenessStatus.LIVE:
            return CaptureMatchResult(capture, liveness)
        if result.template is None:
            return CaptureMatchResult(capture, liveness, MatchStatus.ERROR)

        from sfg_biometric_core.sface import TemplateCandidate, deserialize_template, match_1_to_n

        fresh = result.template
        protected_records = await self.candidates.load_eligible_templates()
        candidate_values: list[TemplateCandidate] = []
        try:
            for record in protected_records:
                payload, fingerprint = self._decrypt_candidate(record)
                template = deserialize_template(payload, fingerprint=fingerprint)
                candidate_values.append(TemplateCandidate(record.citizen_id, template, fingerprint))
            protected = match_1_to_n(
                fresh,
                candidate_values,
                threshold=self.threshold,
                compare=self.sface.compare,
                expected_fingerprint=self.sface.fingerprint,
            )
            status = MatchStatus(protected.status)
            token = protected.matched_candidate_token_for_trusted_backend()
            return CaptureMatchResult(capture, liveness, status, token)
        except Exception:
            return CaptureMatchResult(capture, liveness, MatchStatus.ERROR)
        finally:
            candidate_values.clear()
            fresh = None


__all__ = ["BiometricGateway", "CaptureMatchResult", "FrozenCoreGateway", "UnavailableBiometricGateway"]
