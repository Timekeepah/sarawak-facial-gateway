# SFG Project State

**Verified:** 23 August 2026 MYT
**Phase:** SFG Shared Biometric Core technical lock; implementation not started

## Current Verified Truth

- The official build window is active. Hard submission deadline: **10:00 AM MYT, 24 August 2026**. Final pitching: **11:00 AM MYT, 24 August 2026**.
- Locked team integration contract version: **1.2**.
- Workspace and Git root: `P:\Hackathon Projects\Sarawak Facial Gateway`.
- Repository: `https://github.com/AlepDenel/sarawak-facial-gateway.git`, branch `main`.
- Governance baseline commit: `f3e554be49d6d2b0de623cb6e583f30d42651572` (`chore: establish SFG governance baseline`). Local HEAD and remote `refs/heads/main` both resolved to this SHA before the technical-lock edits, proving the baseline was pushed.
- OpenClaw agent `main` is configured for the exact SFG workspace. Logical session key: `agent:main:sfg-prep`; observed model: `openai/gpt-5.6-sol`; thinking: `xhigh`.
- The prior physical session ID remains historical evidence only; the current physical ID was not exposed by the read-only session-status evidence used for this lock.
- Global `agents.defaults.skipBootstrap=true` remains applied temporarily for the hackathon.
- Sol XHigh completed the documentation-only Shared Biometric Core technical lock in `architecture.md`. No implementation, model load, inference, dependency installation, model download, or camera exercise occurred.
- Directly observed target: Windows 11 x64 version `10.0.26200` build `26200`; Intel i7-13620H; approximately 31.7 GiB RAM; NVIDIA RTX 4050 Laptop GPU plus Intel UHD Graphics.
- GPU/CUDA tooling is present and PyTorch 2.6 under Python 3.10 reports the RTX 4050, but the installed OpenCV wheel exposes no CUDA DNN targets. Core v1 is locked CPU-first; GPU is optional and not required.
- Python 3.10.6 x64 and 3.12.3 x64 are installed and can create virtual environments. Python 3.10 has the compatible API family (`opencv-python` 4.10.0.84, NumPy 2.2.6, PyTorch 2.6.0+cu126, Pillow 11.3.0). Accepted implementation must use a new isolated Python 3.10 environment rather than global packages.
- No connected Camera/Image PnP device was reported. Camera identity/index and all physical camera outcomes remain unresolved.
- Selected YuNet: OpenCV Zoo commit `47534e27c9851bb1128ccc0102f1145e27f23f98`, `face_detection_yunet_2023mar.onnx`, SHA-256 `8f2383e4dd3cfbb4553ea8718107fc0423210dc964f9f4280604804ed2552fa4`.
- Selected SFace: the same OpenCV Zoo commit, `face_recognition_sface_2021dec.onnx`, SHA-256 `0ba9fbfa01b5270c96627c4ef784da859931e02f04419c829e83484087c34e79`.
- Selected Silent Face PAD: MiniVision commit `b6d5f04ad78778917853b25c778acef6d5626d15` with `2.7_80x80_MiniFASNetV2.pth` and `4_0_0_80x80_MiniFASNetV1SE.pth`, PyTorch CPU baseline, YuNet-supplied box, and the pinned two-model three-class preprocessing/ensemble semantics.
- `PAD_ACCEPT_THRESHOLD` and `PAD_REJECT_THRESHOLD` remain inactive because the selected desktop PAD implementation does not expose the approved two-scalar accept/reject semantics.
- Matching architecture is protected server-side 1:N linear comparison over the small eligible prototype set. Zero/one/multiple candidates crossing the threshold map to `NO_MATCH`/`MATCH_CONFIRMED`/`AMBIGUOUS_MATCH`. `SFACE_AMBIGUITY_MARGIN` remains inactive.
- `SFACE_MATCH_THRESHOLD=0.363` is only an OpenCV sample-derived provisional starting point. No threshold or result is SFG-validated or demo-calibrated.
- SFace templates are locked to the identical asset, OpenCV 4.10 five-landmark alignment, 112 x 112 feature preprocessing, raw finite float32 shape `(1,128)`, little-endian 512-byte protected serialization, and OpenCV cosine match. Compatibility mismatch rejects before comparison.
- Supabase/PostgreSQL remains selected supporting persistence behind FastAPI. FastAPI remains the trusted orchestration/matching/PIN/authorization/audit boundary. PaddleOCR, PIN, authorization, persistence, UI, and deployment remain outside the Shared Biometric Core.
- Vercel remains deployment infrastructure; no SFG deployment or final topology is claimed by this lock.

## Blocking or Pending Evidence

- Independent operator verification of the three-file technical-lock diff.
- Exact official Silent Face file SHA-256 values after later authorized acquisition; current official commit, byte sizes, and Git blob SHA-1 values are pinned in `architecture.md`.
- Clean isolated-environment dependency lock and reproduction.
- Exact model loading and template-generation evidence.
- Human camera/index selection and the full A-J physical validation matrix.
- SFG demo calibration for the SFace threshold and observed genuine/impostor/PAD outcomes.
- Consenting validation participants and protected calibration-evidence handling.
- Core acceptance-gate evidence; every item is currently pending.
- Existing governance unresolved items outside this lock: human owners/backups, Supabase connection/schema/access controls, API shapes, audit-event values, PIN/session policy, OCR selection, URLs/CORS, and final deployment topology.

## Explicit Non-Claims

- The Shared Biometric Core is not implemented or accepted.
- No automated test or physical camera test has run.
- No model has been downloaded, loaded, or executed.
- No biometric accuracy, FAR, FRR, PAD rejection, production-readiness, certification, or universal-security claim exists.

## Next Authorized Technical Action

Only after independent operator verification of this lock: **Luna Max implements the minimum SFG Shared Biometric Core under `architecture.md`, then produces the automated and human-gated evidence required by the Core v1 acceptance gate.**
