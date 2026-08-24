"""Read-only preflight for Vercel Attempt A; not a substitute for a preview deployment."""

from __future__ import annotations

import importlib
from hashlib import sha256
from pathlib import Path


ROOT = Path(__file__).resolve().parents[2]
ASSETS = (
    (ROOT / "biometric-core/models/face_detection_yunet_2023mar.onnx", "8f2383e4dd3cfbb4553ea8718107fc0423210dc964f9f4280604804ed2552fa4"),
    (ROOT / "biometric-core/models/face_recognition_sface_2021dec.onnx", "0ba9fbfa01b5270c96627c4ef784da859931e02f04419c829e83484087c34e79"),
    (ROOT / "biometric-core/models/silent_face/2.7_80x80_MiniFASNetV2.pth", "a5eb02e1843f19b5386b953cc4c9f011c3f985d0ee2bb9819eea9a142099bec0"),
    (ROOT / "biometric-core/models/silent_face/4_0_0_80x80_MiniFASNetV1SE.pth", "84ee1d37d96894d5e82de5a57df044ef80a58be2b218b5ed7cdfd875ec2f5990"),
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
    for asset, expected_hash in ASSETS:
        if asset.is_file():
            payload_bytes += asset.stat().st_size
            actual_hash = sha256(asset.read_bytes()).hexdigest()
            status = "VERIFIED" if actual_hash == expected_hash else "HASH_MISMATCH"
            if status != "VERIFIED":
                failures.append(asset.name)
            print(f"asset={asset.name} status={status} bytes={asset.stat().st_size}")
        else:
            failures.append(asset.name)
            print(f"asset={asset.name} status=MISSING")
    print(f"model_payload_total_bytes={payload_bytes}")
    print("preview_deployment_required=true")
    return 1 if failures else 0


if __name__ == "__main__":
    raise SystemExit(main())
