# SFG kiosk vertical slice

This workstream implements the accepted kiosk flow around the frozen SFG Shared
Biometric Core v1:

`welcome -> camera -> capture/PAD/match -> mandatory PIN -> authorization -> simulated access -> reset`

`MATCH_CONFIRMED` only advances the trusted session to the PIN step. It never
authorizes or grants service access.

## Boundaries

- `web/` is untrusted presentation and transient camera/PIN input. It uses
  relative `/api/*` requests and does not use Supabase directly.
- `service/` owns sessions, frozen-core invocation, protected 1:N matching, PIN
  verification, authorization, audit gating, and safe responses.
- `config/` contains the exact 18-name configuration surface and a review-only
  database migration draft. The draft has not been applied.
- `deployment/` contains thin-integration artifacts for a personal Vercel scope.
  It does not bind this branch to a Vercel team.

The service deliberately fails closed until human owners provide the unresolved
PIN attempt/session timeout policy, a protected compatible-template schema, and
approved `audit_event_type` values. No arbitrary audit value is invented.
The kiosk page likewise requires a real registry `kiosk_id` in its URL query and
does not promote the contract's example identifier into a real database identity.

## Local verification

Use Python 3.10 and acquire the four ignored frozen model payloads at the exact
paths and hashes in `../biometric-core/MODEL_MANIFEST.md`.

```powershell
$env:PYTHONPATH = 'kiosk/service;biometric-core/src'
& kiosk/service/.venv/Scripts/python.exe -m pytest kiosk/tests -q -p no:cacheprovider
& kiosk/service/.venv/Scripts/python.exe -m pytest biometric-core/tests -q -p no:cacheprovider

Set-Location kiosk/web
npm test
npm run build
```

For the local UI, run the API and Vite server in separate terminals after setting
the local values in `config/kiosk.env.example`. For `APP_ENV=demo` or
`production`, also set `SUPABASE_PROJECT_REF=<project-ref>` in the service
environment. Use the approved 20-character project identifier without a URL.
The service requires it for both the Edge adapter and user verification.

```powershell
$env:PYTHONPATH = 'kiosk/service;biometric-core/src'
& kiosk/service/.venv/Scripts/python.exe -m uvicorn app.main:app --app-dir kiosk/service --host 127.0.0.1 --port 8100

Set-Location kiosk/web
npm run dev -- --host 127.0.0.1
```

The production composition root is intentionally not wired to prototype database
drift. `ReadOnlySupabaseAdapter` can probe/map the shared project, verify an
existing compatible PIN hash, and read the review-draft protected-template shape
when it exists and its internal encryption version has been approved. It fails
closed while either condition is absent and never falls back to
`face_templates.embedding`. Protected template/session/audit writes remain blocked
pending approved shared-platform decisions.

## Shared-database mapping

The external contract remains canonical. The backend mapping layer documents:

- `profiles.id -> citizen_id`
- `profiles.full_name -> citizen_display_name`
- `face_templates.id -> template_id`
- `kiosks.id -> kiosk_id`
- `verification_sessions.matched_user -> citizen_id`

Wallet, transaction, payment, merchant, family, transfer, and every `face_only`
path are quarantined. The browser receives no enrolled or fresh template, score,
candidate identity, PIN verifier, service credential, or encryption key.

## Deployment handoff

The final thin integration must combine the stabilized registration/platform and
kiosk without merging active worktrees prematurely. The public personal-Vercel
origin must expose `/`, `/registration`, and `/kiosk`; HTTPS supplies browser
camera permission. Attempt A may host FastAPI only if an actual personal-scope
preview proves the native frozen stack reliable. Otherwise Attempt B keeps the
frontends/landing on personal Vercel and proxies `/api/*` to an external trusted
Python host using the same Supabase project `<project-ref>`.

See `deployment/README.md` for the evidence gate and remaining blockers.

## Windows presentation setup

Run these commands from the repository root in PowerShell with 64-bit Python
and Node 22+. The launcher uses separate environments for the presentation
kiosk and the platform API. Their dependency versions differ.

```powershell
py -3.10 -m venv kiosk/service/.venv
& kiosk/service/.venv/Scripts/python.exe -m pip install -r kiosk/service/requirements.lock.txt -r biometric-core/requirements-biometric-core.lock.txt
py -3.13 -m venv platform/sfg/.venv-main
& platform/sfg/.venv-main/Scripts/python.exe -m pip install -r platform/sfg/api/requirements.txt -r platform/sfg/api/requirements-biometric.txt
npm ci --prefix kiosk/web
npm ci --prefix platform/sfg/web
```

Follow the local verification steps above for the models and local settings.
The launcher reads the kiosk settings from the root `.env.local` and requires
`BIOMETRIC_TEMPLATE_ENCRYPTION_KEY`. For hosted demo or production mode set
`SUPABASE_PROJECT_REF=<project-ref>` there too. The platform uses its own
[setup](../platform/sfg/README.md) and `platform/sfg/web/.env.local`.
Keep both files private. Start with `.\run-demo.cmd`.
