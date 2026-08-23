# SFG Kiosk-Workstream Operating File

This file governs AI-assisted work in the SFG kiosk/database workstream. It does not govern teammate tool choices and does not expand the accepted product scope.

## Roles

- **Sol:** architecture, scope, integration contract, privacy/trust boundary, risk, coordination, and first-pass verification. Sol preserves the accepted proposal and intervenes on architecture, shared-contract, security/privacy, compatibility, and unresolved acceptance decisions.
- **Luna:** later primary implementation executor after the approved technical/architecture lock. Luna may execute authorized frontend, backend, CV, persistence, testing, debugging, integration, documentation, and deployment work, but must stop rather than guess at escalation boundaries.
- **Ox Alpha:** optional quota-saving auxiliary. OpenRouter authentication and model discovery succeeded, but Ox Alpha is not allowlisted for `main`. It never automatically replaces Sol or Luna, and no allowlist change is authorized.

OpenClaw, Sol, Luna, and Ox Alpha are workstream tools, not SFG runtime product features.

## Required Reading Order Before Future Implementation

1. `PRD.md`
2. `RULES.md`
3. `integration-contracts.md`
4. `AGENTS.md`
5. `PROJECT_STATE.md`
6. Relevant `CHANGELOG.md` entries
7. Current Git status and diff

## Operating Requirements

- Preserve the accepted proposal, the face-plus-mandatory-PIN invariant, the compatible SFG Shared Biometric Core, and contract v1.2 unless formal change control approves otherwise.
- Work only within the kiosk/database workstream and the explicitly shared integration surface. Do not modify teammate-owned assisted-registration/app work without authorization.
- Treat FastAPI as the trusted backend boundary and Supabase/PostgreSQL as supporting persistence behind it. Do not move final biometric, PIN, or authorization decisions into the frontend.
- Keep raw face captures, fresh templates, and plaintext PINs transient. Never expose sensitive values, candidates, scores, secrets, or protected records in unsafe surfaces.
- Require evidence before any completion claim. Failed or missing verification means incomplete.
- After a future coherent implementation change, report objective/owner, files changed, behavior, contract/config/dependency impact, commands/tests, observed results, limitations, and the next unblocked approved task.
- Iterate in focused changes and preserve frequent authorized Git checkpoints during build work; this governance materialization itself authorizes no commit.

## Stop and Escalate

Stop and obtain affected human-owner direction for any unresolved or proposed change involving:

- product scope or accepted proposal behavior;
- architecture or deployment trust boundary;
- privacy, security, biometric handling, or secrets;
- a shared variable, status, configuration name, API/database mapping, or contract semantic;
- biometric model replacement, weight training, preprocessing/template format, or cross-workstream template compatibility;
- final matching architecture, ambiguity policy, PAD threshold semantics, or unverified calibration;
- destructive or difficult-to-recover action;
- modification of teammate-owned work;
- an acceptance failure that cannot be resolved within the approved design.
