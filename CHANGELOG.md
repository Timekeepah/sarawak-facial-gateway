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
