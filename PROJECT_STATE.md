# SFG Project State

**Verified:** 23 August 2026 MYT
**Phase:** Shared Biometric Core implementation / automated verification

## Current Verified Truth

- The official build window is active. Hard submission deadline: **10:00 AM MYT, 24 August 2026**. Final pitching: **11:00 AM MYT, 24 August 2026**.
- Locked team integration contract version: **1.2**.
- Workspace and Git root: `P:\Hackathon Projects\Sarawak Facial Gateway`.
- Repository: `https://github.com/AlepDenel/sarawak-facial-gateway.git`, feature branch `feature/biometric-core-v1`.
- Starting technical-lock HEAD: `e8c8a356cf8705e7ccca6d4285e6f94784927cb5`. Verified implementation commit `8326100b46461f54f0f78abd7e379e695fe70a80` is pushed to `origin/feature/biometric-core-v1`; `origin/main` remains at the technical lock and no merge, tag, or pull request was created.
- OpenClaw session `agent:main:sfg-prep`, physical session `5935b3ee-8d81-4232-a219-b5ccf9535ccd`, used the exact requested provider/model `openai/gpt-5.6-luna` with Think `max`; the configured and actual workspace were the exact path above. Luna's final visible response was stored, but the CLI's later transcript-compaction step timed out and left the session status `failed` with `abortedLastRun=false`.
- Luna Max implemented only the neutral reusable `biometric-core/` component under the locked `validated frame -> YuNet -> exactly-one-face -> Silent Face PAD -> SFace` pipeline. No backend, FastAPI, database, PIN, authorization, OCR, UI, deployment, or teammate-owned registration/app work was added.
- The core exposes in-process model/manifest validation and loading, structural frame/detection validation, PAD mapping, SFace alignment/template/serialization/cosine comparison, compatibility validation, protected 1:N policy with an opaque matched token available only through an explicit trusted-backend accessor, status-only safe projection, privacy-safe diagnostics, and the human A-J runner.
- Host baseline remains Windows 11 x64, Intel i7-13620H, with CPU-first inference. No camera/Image PnP device was observed; no physical camera was opened.
- Accepted isolated environments are `biometric-core/.venv/` and the separate clean reproduction `biometric-core/.venv-reproduction/`; both are Python 3.10.6 x64, without system-site packages, and are ignored by Git.
- Accepted dependency baseline: Python `3.10.6`, OpenCV `4.10.0.84`, NumPy `2.2.6`, PyTorch `2.6.0+cpu`, pytest `9.1.1`; Pillow is not used. The exact runtime/test set is in `biometric-core/requirements-biometric-core.lock.txt`.
- Selected YuNet: OpenCV Zoo commit `47534e27c9851bb1128ccc0102f1145e27f23f98`, `face_detection_yunet_2023mar.onnx`, SHA-256 `8f2383e4dd3cfbb4553ea8718107fc0423210dc964f9f4280604804ed2552fa4`, exact size `232589` bytes.
- Selected SFace: the same OpenCV Zoo commit, `face_recognition_sface_2021dec.onnx`, SHA-256 `0ba9fbfa01b5270c96627c4ef784da859931e02f04419c829e83484087c34e79`, exact size `38696353` bytes.
- Selected Silent Face PAD: MiniVision commit `b6d5f04ad78778917853b25c778acef6d5626d15`; `2.7_80x80_MiniFASNetV2.pth` SHA-256 `a5eb02e1843f19b5386b953cc4c9f011c3f985d0ee2bb9819eea9a142099bec0`, size `1849453`, Git blob SHA-1 `47c4af2023fb072c0f5b0e0ade4824053a0558e1`; `4_0_0_80x80_MiniFASNetV1SE.pth` SHA-256 `84ee1d37d96894d5e82de5a57df044ef80a58be2b218b5ed7cdfd875ec2f5990`, size `1856130`, Git blob SHA-1 `55a25b316ef33ced3925687007a31a5e306990db`.
- `PAD_ACCEPT_THRESHOLD` and `PAD_REJECT_THRESHOLD` remain inactive. `SFACE_MATCH_THRESHOLD=0.363` remains only a sample-derived provisional starting point; no SFG calibration or biometric performance claim exists.

## Verification Evidence

- TDD RED/GREEN evidence is recorded in the implementation changelog: the first focused pipeline test intentionally failed at collection with `ModuleNotFoundError: sfg_biometric_core`; the smallest pipeline implementation then produced `1 passed`, followed by focused component slices and the final suite.
- Independent operator review found and test-first corrected two gaps before commit: the unique 1:N match now retains its opaque account token only for an explicit trusted-backend accessor while the safe projection omits it; and the manual runner now supports transient D/E reference/fresh comparison plus camera-free J audit guidance.
- `.venv` full suite after corrections: `49 passed`.
- `.venv-reproduction` full suite after corrections: `49 passed`.
- Actual pinned model integration: `3 passed`; manifest/hash validation passed; YuNet, SFace, and both Silent Face state dictionaries loaded on CPU with `weights_only=True`; synthetic non-sensitive structural PAD inference returned a canonical status; synthetic SFace generation produced finite `(1,128)` float32. No raw image/template was persisted or printed.
- Both isolated environments exactly match all 19 locked package versions with no missing or extra package after excluding environment-bootstrap `pip`/`setuptools`.
- Model payloads are ignored by root `.gitignore`; source, tests, manifests, notices, docs, and configuration remain reviewable.

## Blocking or Pending Evidence

- Human camera/index selection and the full locked A-J physical validation matrix; every A-J item remains **PENDING HUMAN OBSERVATION**.
- Human-approved fixture/participant observations, protected calibration evidence, and SFG demo calibration for the SFace threshold and target-camera PAD behaviour.
- Core acceptance-gate evidence that depends on physical camera observations and human data handling.
- Existing governance unresolved items outside this core: human owners/backups, Supabase connection/schema/access controls, API shapes, audit-event values, PIN/session policy, OCR selection, URLs/CORS, and final deployment topology.
- OpenClaw transcript compaction for the completed Luna turn timed out; the visible instruction/response and implementation evidence remain intact, but the session-maintenance failure is unresolved.

## Explicit Non-Claims

- The automated implementation portion is verified, but the Shared Biometric Core is **not fully accepted**.
- No physical camera test or A-J item has run.
- No accuracy, FAR, FRR, PAD rejection, production-readiness, certification, or universal-security claim exists.

## Next Authorized Technical Action

**Human camera validation beginning with Test A. Core v1 remains human-gated and is not claimed accepted.**
