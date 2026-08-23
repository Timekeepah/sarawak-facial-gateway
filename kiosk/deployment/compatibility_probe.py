"""Read-only preflight for Vercel Attempt A; not a substitute for a preview deployment."""

from __future__ import annotations

import importlib
from pathlib import Path


ROOT = Path(__file__).resolve().parents[2]
ASSETS = (
    ROOT / "biometric-core/models/face_detection_yunet_2023mar.onnx",
    ROOT / "biometric-core/models/face_recognition_sface_2021dec.onnx",
    ROOT / "biometric-core/models/silent_face/2.7_80x80_MiniFASNetV2.pth",
    ROOT / "biometric-core/models/silent_face/4_0_0_80x80_MiniFASNetV1SE.pth",
)


def main() -> int:
    failures: list[str] = []
    for module in ("cv2", "numpy", "torch", "fastapi", "sfg_biometric_core"):
        try:
            imported = importlib.import_module(module)
            print(f"import={module} status=OK version={getattr(imported, '__version__', 'n/a')}")
        except Exception:
            failures.append(module)
            print(f"import={module} status=FAILED")
    payload_bytes = 0
    for asset in ASSETS:
        if asset.is_file():
            payload_bytes += asset.stat().st_size
            print(f"asset={asset.name} status=PRESENT bytes={asset.stat().st_size}")
        else:
            failures.append(asset.name)
            print(f"asset={asset.name} status=MISSING")
    print(f"model_payload_total_bytes={payload_bytes}")
    print("preview_deployment_required=true")
    return 1 if failures else 0


if __name__ == "__main__":
    raise SystemExit(main())
