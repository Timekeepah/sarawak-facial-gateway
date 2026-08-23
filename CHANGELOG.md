# SFG Changelog

## 23 August 2026 MYT — Governance Materialization

- Authoritative handoff and integration contract v1.2 installed as the canonical team handoff.
- Git initialized, `main` established, and GitHub origin connected at `https://github.com/TheRookiesUTS/sarawak-facial-gateway.git`.
- Before the first baseline commit, the repository target migrated from `https://github.com/TheRookiesUTS/sarawak-facial-gateway.git` to `https://github.com/AlepDenel/sarawak-facial-gateway.git` for the selected free Vercel deployment workflow. This infrastructure-only migration does not change SFG product scope, and the old GitHub repository was not deleted by this task.
- OpenClaw `main` workspace assigned to `P:\Hackathon Projects\Sarawak Facial Gateway`.
- Logical session `agent:main:sfg-prep` verified; normal physical-session-ID lifecycle rollover observed, with current physical ID `5935b3ee-8d81-4232-a219-b5ccf9535ccd`.
- Temporary global `agents.defaults.skipBootstrap=true` applied for the hackathon.
- Materialized exactly six governance files: `PRD.md`, `RULES.md`, `AGENTS.md`, `PROJECT_STATE.md`, `CHANGELOG.md`, and `integration-contracts.md`.
- Governance self-verification: **PASS**. The post-write read-only audit found exactly the authorized top-level set; six valid UTF-8 Markdown governance files; 22 unique canonical shared-variable definitions with exact source classifications and required responsibility/security fields; 32 unique exact status values in their correct families; and 18 unique exact canonical configuration names. It also confirmed unresolved audit-event categories, conditional 1:N/PAD semantics, distinct kiosk identity/label concepts, trusted backend completion time, the FastAPI and Supabase/PostgreSQL-only persistence boundaries, Vercel as infrastructure, and no product/development artifacts.

No product implementation, dependency/model installation, infrastructure configuration, commit, or push is recorded by this materialization.

## 23 August 2026 MYT — Sol XHigh Shared Biometric Core Technical Lock

- Verified the clean pushed governance baseline on `main`: local HEAD and remote `refs/heads/main` both resolved to `f3e554be49d6d2b0de623cb6e583f30d42651572` at `https://github.com/AlepDenel/sarawak-facial-gateway.git` before technical-lock edits.
- Inspected the real Windows host, CPU/RAM/GPU and driver/runtime availability, Python interpreters, global package metadata, OpenCV/PyTorch capabilities, camera PnP metadata, workspace/drive/ACL constraints, OpenClaw routing/configuration, and official model-source reachability using read-only checks.
- Consulted the accepted proposal and pinned primary-source OpenCV/MiniVision implementation evidence.
- Created `architecture.md` as the SFG Shared Biometric Core v1 technical lock.
- Selected a new isolated Python 3.10 x64 environment with an OpenCV 4.10 CPU-first baseline. Global packages are evidence only and are not the accepted environment.
- Locked OpenCV Zoo commit `47534e27c9851bb1128ccc0102f1145e27f23f98`, YuNet `face_detection_yunet_2023mar.onnx`, and SFace `face_recognition_sface_2021dec.onnx` with their official LFS SHA-256 values.
- Locked MiniVision Silent Face revision `b6d5f04ad78778917853b25c778acef6d5626d15` and the two repository models `2.7_80x80_MiniFASNetV2.pth` and `4_0_0_80x80_MiniFASNetV1SE.pth`; exact SHA-256 values remain pending computation after later authorized official acquisition.
- Selected protected server-side 1:N linear matching for the small prototype set, with zero/one/multiple candidates crossing the threshold mapping to `NO_MATCH`/`MATCH_CONFIRMED`/`AMBIGUOUS_MATCH`. `SFACE_AMBIGUITY_MARGIN` remains inactive.
- Classified OpenCV's cosine `0.363` only as a provisional sample-derived starting point. No SFG calibration or biometric performance claim was made.
- Kept `PAD_ACCEPT_THRESHOLD` and `PAD_REJECT_THRESHOLD` inactive because the selected desktop Silent Face implementation uses a two-model three-class ensemble rather than approved two-scalar accept/reject semantics.
- Recorded the exact SFace alignment/preprocessing/template/serialization compatibility rule, canonical status mapping, automated plan, all A-J human camera procedures as not executed, and the full Core v1 acceptance gate.
- Camera device/index and all physical camera outcomes remain unresolved because no connected Camera/Image PnP device was reported and no camera was opened.
- Updated `PROJECT_STATE.md` to the technical-lock phase. Implementation and tests have not started.
- Post-write technical-lock self-verification: **PASS**. The read-only audit found only `architecture.md`, `PROJECT_STATE.md`, and `CHANGELOG.md` changed/untracked; preserved the expected top-level manifest plus the newly authorized architecture artifact; reconfirmed the exact 22 shared variables, 32 statuses, and 18 configuration names; retained unresolved audit-event values and conditional PAD/ambiguity settings; found all A-J human tests explicitly pending; and reconfirmed unchanged local/remote baseline SHA with no implementation, commit, or push.

No product code, dependency installation, model download/load/inference, database or deployment work, camera test, commit, or push is recorded by this technical-lock task.

## 23 August 2026 MYT — Luna Max Shared Biometric Core implementation / automated verification

- On feature branch `feature/biometric-core-v1` at starting HEAD `e8c8a356cf8705e7ccca6d4285e6f94784927cb5`, implemented only the neutral top-level `biometric-core/` component. No commit, push, merge, tag, pull request, backend, database, PIN, authorization, OCR, UI, deployment, or teammate-owned registration/app change was made.
- Added the locked in-process pipeline and focused modules for manifest validation, CPU YuNet, exactly-one-face enforcement, pinned Silent Face MiniFASNet PAD, SFace alignment/template/serialization/cosine comparison, compatibility fingerprints, protected 1:N status policy, safe result mapping, privacy-safe diagnostics, documentation, configuration example, third-party notices, and the human A-J manual runner.
- Acquired and hash-verified the exact approved assets from OpenCV Zoo commit `47534e27c9851bb1128ccc0102f1145e27f23f98` and MiniVision commit `b6d5f04ad78778917853b25c778acef6d5626d15`. Exact filenames, sizes, SHA-256 values, Git/LFS identities, source URLs, and license/redistribution status are recorded in `biometric-core/MODEL_MANIFEST.md`; payloads are ignored and not committed.
- RED/GREEN evidence: the first focused pipeline test failed at collection with `ModuleNotFoundError: sfg_biometric_core`; the smallest pipeline implementation made it `1 passed`. Subsequent focused RED/GREEN slices covered YuNet/compatibility, PAD, SFace/matching, and pipeline/privacy behavior; final `.venv` and clean reproduction each report `45 passed`.
- Model integration evidence: exact manifest validation, YuNet load, SFace load, both Silent Face weights-only CPU loads, synthetic non-sensitive structural PAD inference, finite `(1,128)` SFace generation, and protected synthetic 1:N status all passed without persisting or printing biometric values.
- Dependency evidence: isolated Python 3.10.6 x64 environments use the exact lock with OpenCV `4.10.0.84`, NumPy `2.2.6`, CPU PyTorch `2.6.0+cpu`, pytest `9.1.1`, and only the recorded transitive runtime/test packages. The second environment reproduced imports, manifest validation, all four model loads, and the full suite.
- Human camera tests A-J were not run. All remain `PENDING HUMAN OBSERVATION`; no Core v1 acceptance claim is made.

## 23 August 2026 MYT — Independent operator correction and verification

- Audited Luna's actual host diff rather than accepting its summary. Confirmed exact model payload sizes/SHA-256 values, both Silent Face Git object IDs, official pinned license files, ignored model/venv state, 19/19 dependency-lock parity in both isolated environments, unchanged contract/governance authorities, and no out-of-scope product component.
- Found two integration gaps before commit: the protected 1:N function discarded the unique matched opaque token needed for the later same-account PIN step, and the A-J runner did not operationally perform D/E comparisons or camera-free J guidance.
- TDD correction evidence: the new focused checks first produced `4 failed`; the smallest protected-result and transient-runner changes produced `4 passed`. A test-loader registration issue encountered during the first GREEN attempt was corrected in the test harness without changing production behavior.
- Added an explicit trusted-backend matched-token accessor with a status-only safe projection and redacted representations. Added transient in-memory D/E reference/fresh controls (`r` then `f`), optional visibly protected score output, immediate reference clearing, and a J human-inspection checklist that opens no camera or model.
- Fresh independent verification after the corrections: `.venv` `49 passed`; `.venv-reproduction` `49 passed`; actual pinned-model integration `3 passed`; import/compile smoke passed; focused privacy/matching suite `10 passed`; no physical camera test ran.
- Committed and pushed the reviewable neutral implementation as `8326100b46461f54f0f78abd7e379e695fe70a80` (`feat: implement neutral SFG biometric core v1`) on `feature/biometric-core-v1`. `main` remains unmerged at the technical-lock commit.
- OpenClaw stored Luna's final visible response under the exact Luna Max run, but its later transcript-compaction step timed out. The session reports `failed` with `abortedLastRun=false`; this did not alter the verified repository files or automated results.

## 23 August 2026 MYT — Shared Biometric Core v1 human-validation closure reconciliation

- Reconciled the completed physical A-J human-observation cycle without changing executable/core code, tests, dependencies, model assets, contracts, architecture, PRD, RULES, AGENTS, or compatibility-critical behavior.
- Added `biometric-core/HUMAN_VALIDATION_REPORT.md` as the durable evidence record for target Windows host validation using Python 3.10.6, camera index 0, observed 640x480 frames, and manifest fingerprint `a18bbbd47a57d14d`; protected calibration mode was not used.
- Recorded A and B as passed; C attempt 1 as explicitly inconclusive due to participant distance/framing and C attempt 2 as passed; D, E, F, G, I, and J as passed; and H as passed with its mixed-run caveat.
- Preserved exact attack-media descriptions: F used a physical passport/document portrait rather than an A4 printed selfie; G used a consented facial image displayed on a phone, including frames containing two displayed faces.
- Recorded fail-closed observations, transient-reference clearing, safe template representation metadata, the bounded Test J filesystem/log/Git/console findings, and the no-row three-hour Windows TEMP suspicious-name scan without claiming proof beyond the inspected locations/time window.
- Recorded one earlier manual-runner responsiveness observation in which synchronous CPU inference delayed `q`/Escape handling and Ctrl+C produced `KeyboardInterrupt` inside PyTorch `conv2d`; later runs stopped normally. This is classified as usability evidence, not a biometric model failure.
- Accepted the human A-J gate on the supplied evidence while preserving no FAR, FRR, general accuracy, universal PAD/security, certification, or production-readiness claims. `SFACE_MATCH_THRESHOLD=0.363` remains sample-derived/provisional.
- Documented that only the future independently verified and pushed Git closure commit becomes the accepted/frozen Shared Biometric Core v1 integration baseline. Registration and kiosk must consume the same compatibility-critical core and must not independently fine-tune, retrain, or fork YuNet, Silent Face PAD, or SFace.
- Kept PaddleOCR and the next registration/enrolment adapter workstream outside this documentation-only closure and outside `biometric-core/` and its virtual environment.

No commit, push, merge, ZIP packaging, PaddleOCR implementation, or next-workstream implementation was performed by this reconciliation.

## 23 August 2026 MYT - SFG Registration Core v1 with isolated PaddleOCR

- Started `feature/registration-core-paddleocr` from the accepted/frozen Shared Biometric Core v1 baseline `37bbbf64ecb79bb2d8598ea3c3a0243b33e7ef31` and preserved the compatibility-critical root biometric source, contract v1.2, and human-validation report unchanged.
- Safely recovered only the allowlisted OCR-related teammate reference files from `platform/sfg.zip` into locally excluded `platform/sfg-reference/`; the sensitive runtime key and environment files were neither read nor propagated, and teammate platform source was not modified or staged.
- Added one teammate-facing `SFG_Registration_Core_v1/` base containing the complete tracked mother plus an additive `SFGRegistrationCore` facade, conservative in-memory IC/name OCR candidate extraction, exact locks, setup/verification commands, tests, provenance, notices, and concise integration documentation.
- Kept Paddle outside the mother environments. Evidence rejected a combined environment because PaddleOCR's OpenCV contrib distribution overlaps the mother's exact OpenCV package identity; the package uses a hidden OCR-only Python 3.10 process behind the same facade and one setup path.
- Verified CPU PaddlePaddle 3.3.1 `run_check`, PaddleOCR 3.7.0 import, explicit `PP-OCRv5_mobile_det` and `en_PP-OCRv5_mobile_rec` initialization, and synthetic non-sensitive in-memory inference. Disabled OCR-only oneDNN after its Paddle 3.3.1 conversion path failed; CPU inference then passed.
- TDD began with the expected missing-package RED and a focused one-test GREEN. Final `verify.cmd` and `setup.cmd` each passed exact 19-package mother and 73-package OCR lock checks, the 21-file mother immutability/fingerprint gate, four biometric model checks/loads, exact 22-variable/32-status/18-config contract audit, `49 passed` frozen mother tests, and `29 passed` registration/OCR tests.
- OCR remains local unconfirmed registration assistance. It does not promote `ic` to `citizen_id`, promote an unconfirmed name to authoritative `citizen_display_name`, persist or ordinarily log document/identity/biometric values, inspect PINs, authenticate, authorize, prove document authenticity/ownership, or use the document portrait as an enrolment reference.
- Preserved third-party notices and exact installed license texts. Biometric and PaddleOCR model payloads remain ignored and are excluded from the distributable ZIP while redistribution review is pending; setup performs their automatic acquisition/initialization.

No UI, teammate platform, backend route, database, schema, Supabase, PIN, authorization, audit-event, deployment, or frozen biometric behavior was changed.
