# Sarawak Facial Gateway

This repository contains the architecture v0.3 implementation and integrated
development system: `web/`, `api/`, `db/`, `kiosk/`, and `scripts/`.

The retired single-file UI prototype and superseded early documents are kept in
`archive/`, clearly labeled. They are history only; do not use them to understand
current behavior.

The active profile is the payment/wallet prototype. It uses face matching to identify and the main account holder's six-digit PIN to authorize. It never maps payment success to `SERVICE_ACCESS_GRANTED`.

## Current implementation boundary

The React citizen app is connected to the active `Sarawak Facial Gateway (SFG)` Supabase project. Supabase Auth owns password hashes and sessions; registered profile, wallet, Family Member, and transaction data persist in PostgreSQL under RLS. IC numbers are login identifiers only and are not checked against a government system.

**Face recognition is real for enrolment.** Citizen registration and personal face re-enrolment capture live camera frames and process them in the trusted FastAPI tier with the frozen SFG Shared Biometric Core in `biometric/`: YuNet detection, Silent Face passive liveness, and SFace embedding. Accepted captures become encrypted templates stored privately by the server. A frame is decoded, processed, and discarded inside one request; no image is written to disk, browser storage, or a log, and no template or embedding is ever returned to a browser.

Only a genuinely live person passes the liveness check. Photos, screens, and rendered images are refused by design.

Still simulated: kiosk 1:N identification and payment, Family Member enrolment capture, top-ups, and document OCR. No bank, card, payment gateway, or government identity system is connected, and no accuracy, FAR, FRR, PAD, or certification claim is made.

## Prerequisites

- Node.js 22+
- Python 3.13+
- About 300 MB of disk for the face recognition runtime and pinned models, downloaded on first run
- Access to the configured Supabase project when testing persistent citizen data

## Run the complete system

On Windows, double-click `run-sfg.cmd`, or run this one command from the repository root:

```powershell
.\run-sfg.cmd
```

On macOS or Linux, run:

```bash
python3 scripts/run_dev.py
```

The launcher automatically creates the Python environment, installs missing backend and frontend dependencies, installs the face recognition runtime, downloads and hash-verifies the four commit-pinned biometric models, generates the local secrets, starts all three services, and opens the citizen app. First-time setup downloads roughly 300 MB and may take several minutes; later starts are fast. Press `Ctrl+C` once in the launcher window to stop everything.

- Citizen app: `http://127.0.0.1:5500`
- Merchant kiosk: `http://127.0.0.1:5501`
- API documentation: `http://127.0.0.1:8000/docs`
- API health: `http://127.0.0.1:8000/health`

The launcher connects the citizen app to the active Supabase project. Registration profiles, authenticated sessions, wallets, Family Members, and transaction records persist across restarts. A Family Member must record front, right, and left development-capture positions before their profile becomes active and transfers are enabled. IC numbers and face capture remain explicitly unverified development inputs; no face image is stored and top-ups do not connect to a bank or card. The separate kiosk/FastAPI biometric adapter remains an in-memory simulation and resets whenever the launcher stops.

The generated development kiosk key is written to the git-ignored `api/.runtime/kiosk.key`; enter it into the kiosk setup field. Do not paste that value into source, documentation, screenshots, chat, or Git. The launcher creates the git-ignored `web/.env.local` from `web/.env.example` when needed. The checked-in Supabase value is a browser-safe publishable key; never place a secret or service-role key in a `VITE_` variable.

Optional launcher commands:

```powershell
# Prepare dependencies without starting the services
python scripts\run_dev.py --setup-only

# Start without opening a browser tab
python scripts\run_dev.py --no-open
```

## Test and build

```powershell
python -m pytest api\tests -q
.\.venv\Scripts\python.exe scripts\verify_biometric.py
Set-Location web
npm test -- --run
npm run build
```

`scripts/verify_biometric.py` checks that the vendored core still matches its frozen baseline, that the v1.2 contract and the four pinned model payloads are intact, and that the runtime compatibility fingerprint is unchanged. Run it after touching anything under `biometric/` or the pins in `api/requirements-biometric.txt`; a changed OpenCV runtime invalidates every stored template.

## Database

Apply migrations in filename order:

```text
db/migrations/001_extensions.sql
db/migrations/002_tables.sql
db/migrations/003_rls.sql
db/migrations/004_functions.sql
db/migrations/005_seed_kiosks.sql
db/migrations/006_supabase_auth_client.sql
db/migrations/007_advisor_hardening.sql
db/migrations/008_flexible_topup_amounts.sql
db/migrations/009_family_member_face_enrolment.sql
db/migrations/010_enforce_family_capture_positions.sql
db/migrations/011_profile_security_actions.sql
```

After any wallet operation, `db/invariant_check.sql` must return zero rows.

## Handoff package

Give the next developer or coding agent all of the following together:

1. This complete Git repository, including any uncommitted work.
2. `AGENTS.md` and `CHANGELOGS.md` as the current operating guide and timeline.
3. This README.
4. The package manager and commands above.
5. Credentials only through approved local secret files or a secret manager; never through prompts, fixtures, documentation, screenshots, or Git.

`archive/` holds superseded documents and the retired prototype; consult it only for historical design intent.
