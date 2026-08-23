# Kiosk integration status — 23 August 2026 MYT

This is a read-only evidence record. No Supabase migration, RPC, row write,
Vercel link, or deployment was performed.

## Proven locally

- The kiosk service and web app form a complete mock-backed vertical skeleton.
- The exact four frozen payloads match the accepted manifest and load through the
  unchanged core.
- Physical camera indices 0 and 1 opened at 640x480. Index 0 ran the frozen
  pipeline and safely returned `NO_FACE`, then `CAPTURE_READY/PAD_UNCERTAIN`; no
  frame or template was persisted.
- The rendered welcome, camera, assisted-service help, keyboard focus return,
  cancel, and reset states were exercised in a browser.

## Authoritative Supabase read-only probe

Project: `oxpvsblgjrvfbrbaluxp`.

- Two profiles currently satisfy `ENROLMENT_COMPLETED` and `CONSENT_GRANTED`.
- Zero legacy face template rows are currently `TEMPLATE_ACTIVE`.
- `face_templates.embedding` exists; protected ciphertext storage does not.
- `profiles.pin_hash` exists.
- The only observed kiosk registry row is `SFG-KIOSK-001 / Kiosk UTC`, but it is
  inactive; there are zero active kiosks.
- `audit_log` has zero rows and `audit_event_type` remains unresolved.
- Contract-shaped verification/session columns exist alongside the quarantined
  payment/family/merchant drift already identified by the team.

Therefore a real platform-enrolled citizen cannot yet pass kiosk matching without
violating the protected-template contract, and no real kiosk can start while the
only registry row remains inactive. The read-only adapter now supports the
review-draft private protected-template shape if it is later approved and present;
it intentionally fails closed while that table or the approved encryption-version
policy is absent and never falls back to the legacy vector column.

## Deployment gate

The local Attempt A probe loaded FastAPI, OpenCV 4.10, NumPy 2.2.6, CPU PyTorch
2.6, the core, and cryptographically verified all 42,634,525 bytes of frozen
model payloads. This proves local package compatibility only, not Vercel
serverless viability.

The pinned Vercel CLI probe (`59.5.0`) reports logged out. The authenticated
Vercel connector currently exposes only the forbidden `TheRookiesUTS` scope and
no selectable personal Hobby scope. A deployment was correctly not started.
Attempt A needs a deployable thin integration, approved model-payload delivery,
and confirmed personal scope; Attempt B needs an approved external trusted Python
backend URL and the same personal scope.

## Owner decisions still required

- approved `PIN_MAX_ATTEMPTS` and `SESSION_TIMEOUT_SECONDS` values;
- approved `audit_event_type` values and audit write behavior;
- protected encrypted compatible-template storage/migration approval;
- approved internal protected-template encryption-version identifier;
- shared registration writer and kiosk session/audit repository wiring;
- activation/confirmation of a real shared kiosk identity;
- stable registration workstream integration surface;
- accessible personal Vercel Hobby scope and, if Attempt A fails, an external
  trusted Python host.
