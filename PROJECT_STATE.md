# SFG Project State

**Verified:** 23 August 2026 MYT
**Phase:** Shared Biometric Core v1 accepted/frozen; registration core with isolated PaddleOCR implemented and verified on its feature branch

## Current Verified Truth

- The official build window is active. Hard submission deadline: **10:00 AM MYT, 24 August 2026**. Final pitching: **11:00 AM MYT, 24 August 2026**.
- Locked team integration contract version: **1.2**.
- Workspace and Git root: `P:\Hackathon Projects\Sarawak Facial Gateway`.
- Repository: `https://github.com/AlepDenel/sarawak-facial-gateway.git`. The accepted mother remains on `feature/biometric-core-v1`; current additive work is on `feature/registration-core-paddleocr` from frozen baseline `37bbbf64ecb79bb2d8598ea3c3a0243b33e7ef31`.
- Starting technical-lock HEAD: `e8c8a356cf8705e7ccca6d4285e6f94784927cb5`. Verified implementation commit `8326100b46461f54f0f78abd7e379e695fe70a80` and documentation-verification commit `7115e1033d3da57eef6eb9c0a0a6e541eb2de594` are pushed to `origin/feature/biometric-core-v1`; `origin/main` remains at the technical lock and no merge, tag, or pull request was created.
- OpenClaw session `agent:main:sfg-prep`, physical session `5935b3ee-8d81-4232-a219-b5ccf9535ccd`, used the exact requested provider/model `openai/gpt-5.6-luna` with Think `max`; the configured and actual workspace were the exact path above. Luna's final visible response was stored, but the CLI's later transcript-compaction step timed out and left the session status `failed` with `abortedLastRun=false`.
- Luna Max implemented only the neutral reusable `biometric-core/` component under the locked `validated frame -> YuNet -> exactly-one-face -> Silent Face PAD -> SFace` pipeline. No backend, FastAPI, database, PIN, authorization, OCR, UI, deployment, or teammate-owned registration/app work was added.
- The core exposes in-process model/manifest validation and loading, structural frame/detection validation, PAD mapping, SFace alignment/template/serialization/cosine comparison, compatibility validation, protected 1:N policy with an opaque matched token available only through an explicit trusted-backend accessor, status-only safe projection, privacy-safe diagnostics, and the human A-J runner.
- Host baseline remains Windows 11 x64, Intel i7-13620H, with CPU-first inference. Human validation used physical OpenCV camera index 0 at an observed 640x480 frame geometry under Python 3.10.6. The manifest fingerprint was `a18bbbd47a57d14d`; protected calibration mode was not used.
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
- Durable human evidence is recorded in `biometric-core/HUMAN_VALIDATION_REPORT.md`.
- Human Test A passed with repeated `CAPTURE_READY`, `PAD_LIVE`, and transient finite float32 `(1,128)`/512-byte template metadata; a transient movement-related `NO_FACE` recovered.
- Test B passed with sustained `NO_FACE` and no downstream PAD/template generation.
- Test C attempt 1 remains inconclusive because participant distance/framing frequently yielded only the nearby face. Attempt 2 passed with two similarly near, clearly visible consenting participants repeatedly producing `MULTIPLE_FACES` and no downstream PAD/template generation.
- Test D passed with a transient same-person `MATCH_CONFIRMED`; repeated reference-key presses replaced the prior transient reference, which was cleared after comparison. This is not pose-robustness evidence.
- Test E passed with a different-person `NO_MATCH`; temporary `PAD_UNCERTAIN`/`PAD_REJECT` positioning states generated no template and failed closed before a later live capture.
- Test F passed for a physical passport/document portrait presentation attack, not an A4 printed-selfie test: repeated `PAD_REJECT`, no template generation, and intermittent `NO_FACE` for the small portrait.
- Test G passed for a phone-displayed consented facial image: single-face detections repeatedly produced `PAD_REJECT`; displayed two-face frames produced `MULTIPLE_FACES`; no template was generated.
- Test H passed with a mixed-run caveat: tested poor/edge frames repeatedly failed closed through `INVALID_CAPTURE` or `NO_FACE`; normal complete live-face control periods passed. This is not an exhaustive partial-face result or a rejection rate.
- Test I passed: unavailable camera index 2 produced `CAMERA_ERROR` through DirectShow and no successful biometric processing followed.
- Test J passed within the observed audit boundary: repository/media/suspicious-name/console checks found no unintended biometric or secret exposure, and the final read-only three-hour Windows TEMP suspicious-name scan returned no rows. This does not prove absence beyond the inspected locations and window.
- During one earlier manual run, synchronous CPU inference delayed `q`/Escape handling and Ctrl+C produced `KeyboardInterrupt` inside PyTorch `conv2d`; later runs stopped normally. This is a runner responsiveness/usability observation, not a biometric model failure.

## Validation Closure and Freeze Status

- A, B, C attempt 2, D, E, F, G, H, I, and J pass with the exact caveats above. C attempt 1 remains explicitly inconclusive.
- The Shared Biometric Core v1 human A-J gate is accepted on this evidence. Acceptance is limited to the recorded prototype environment and does not erase the C/H/J or presentation-media limitations.
- The Git closure commit containing this independently verified documentation becomes the accepted/frozen Shared Biometric Core v1 integration baseline when pushed to `origin/feature/biometric-core-v1`.
- Registration and kiosk may vary UI/orchestration/capture guidance/API/session/retry behavior but must consume the same compatibility-critical core. They must not independently fine-tune, retrain, or fork YuNet, Silent Face PAD, or SFace.

## Registration Core and PaddleOCR Evidence

- `SFG_Registration_Core_v1/` is newly implemented and verified as one teammate-facing registration base package. Its `internal/biometric-core/` contains the complete 21-file tracked mother from baseline `37bbbf64ecb79bb2d8598ea3c3a0243b33e7ef31`; all recorded SHA-256 values match, fingerprint `a18bbbd47a57d14d` is unchanged, and the root frozen core has zero tracked source diff from that baseline.
- `SFGRegistrationCore` exposes `scan_ic`, safe `process_face`, and `registration.biometric` as the actual accepted mother interface. Registration source contains no second YuNet, Silent Face PAD, SFace, pipeline, or compatibility implementation.
- The combined-runtime dry-run was rejected because PaddleOCR 3.7.0 requires `opencv-contrib-python==4.10.0.84`, while the mother lock requires `opencv-python==4.10.0.84`; both distributions own `cv2`. The one-package setup therefore creates a hidden isolated `.venv-ocr` worker while leaving the primary `.venv` on the exact mother lock.
- Verified OCR runtime: Python 3.10.6, PaddlePaddle 3.3.1, PaddleOCR 3.7.0, PaddleX 3.7.2, OpenCV contrib 4.10.0.84, NumPy 2.2.6, and Pillow 12.3.0, CPU-first. `paddle.utils.run_check()` passed. Explicit `PP-OCRv5_mobile_det` and `en_PP-OCRv5_mobile_rec` initialization and in-memory synthetic CPU inference passed with oneDNN disabled after the initial Paddle 3.3.1 oneDNN path proved incompatible.
- TDD evidence began with an expected `ModuleNotFoundError: sfg_registration_core`, then a focused `1 passed` GREEN. The final straight-through `verify.cmd` and `setup.cmd` gates each passed: 19-package mother lock parity, 73-package OCR lock parity, 21-file mother immutability, four biometric model hashes/loads, Paddle CPU/model checks, `49 passed` frozen mother tests, and `29 passed` registration/OCR tests including real synthetic OCR inference and privacy/facade/contract checks.
- Contract v1.2 remains byte-for-byte unchanged with exactly 22 shared variables, 32 statuses, and 18 canonical configuration names. OCR adds no shared field, status, alias, audit type, authorization result, or PIN behavior.
- OCR accepts validated in-memory JPEG/PNG only, returns only unconfirmed local `full_name`/normalized `ic` candidates with `requires_confirmation=true`, and does not persist or ordinarily log document images, full OCR text, names, IC values, templates, scores, PINs, or secrets. `ic` is not `citizen_id`; a candidate name is not authoritative `citizen_display_name` before trusted human-confirmed orchestration.
- Biometric and OCR model payloads are intentionally absent from the distributable package while redistribution review remains pending. `setup.cmd` acquires the exact hash-pinned biometric assets and explicit OCR models into ignored local locations; the package preserves license/notices and exact dependency locks.
- This is hackathon registration assistance, not document authenticity/ownership proof, portrait-to-live-person proof, authentication, authorization, biometric calibration, certification, or production-readiness evidence. The live camera remains the enrolment biometric source, and later correct backend PIN verification remains mandatory.

## Genuine Remaining Limitations and Unresolved Work

- `SFACE_MATCH_THRESHOLD=0.363` remains sample-derived/provisional and is not separately SFG-calibrated.
- No protected calibration evidence was produced. Test D is functional same-person evidence, not pose robustness or a biometric performance measurement.
- Test C attempt 1 records a distance/framing limitation for reliable multiple-face detection.
- Test F used a physical passport/document portrait because no printer was available; it was not an A4 printed-selfie test.
- Test H was a mixed run and does not prove that all partial-face poses are rejected or establish a rejection rate.
- Test J is bounded to the observed repository/filesystem/log/console checks and the inspected three-hour Windows TEMP window.
- Manual-runner keyboard responsiveness can be delayed by synchronous CPU inference.
- Existing governance unresolved items outside this core: human owners/backups, Supabase connection/schema/access controls, API shapes, audit-event values, PIN/session policy, OCR selection, URLs/CORS, and final deployment topology.
- OpenClaw transcript compaction for the completed Luna turn timed out; the visible instruction/response and implementation evidence remain intact, but the session-maintenance failure is unresolved.

## Explicit Non-Claims

- No FAR, FRR, general biometric accuracy percentage, universal PAD/security guarantee, certification, or production-readiness claim exists.
- Human acceptance does not turn `MATCH_CONFIRMED` into authorization; the later correct PIN remains mandatory.
- The physical observations do not generalize beyond the recorded host, camera, people, media, framing, lighting, and runs.

## Next Authorized Technical Action

**Teammate integration may consume `SFG_Registration_Core_v1` as one unit after independent review. Keep PaddleOCR outside `biometric-core/` and its accepted environments; do not fork or tune the frozen mother. Platform API/UI, persistence, PIN, authorization, Supabase, and deployment work require their own authorization and coordination.**
