# Sarawak Facial Gateway

This repository now contains two deliberately separate layers:

- `SFG Prototype.dc.html` is the preserved UI/UX prototype already under development.
- `web/`, `api/`, `db/`, `kiosk/`, and `scripts/` are the architecture v0.3 implementation scaffold and integrated development system.

The active profile is the payment/wallet prototype. It uses face matching to identify and the main account holder's six-digit PIN to authorize. It never maps payment success to `SERVICE_ACCESS_GRANTED`.

## Current implementation boundary

The React citizen app is connected to the active `Sarawak Facial Gateway (SFG)` Supabase project. Supabase Auth owns password hashes and sessions; registered profile, wallet, Family Member, and transaction data persist in PostgreSQL under RLS. IC numbers are login identifiers only and are not checked against a government system.

The separate FastAPI/kiosk biometric adapter remains an in-memory development simulator and resets when it restarts. Real biometric matching remains blocked until approved model assets are installed and the architecture's encrypted-template versus pgvector-search conflict is resolved. The development adapter discards uploaded bytes and stores no face frame or embedding. There is still no real identity, banking, or payment processing.

## Prerequisites

- Node.js 22+
- Python 3.13+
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

The launcher automatically creates the Python environment, installs missing backend and frontend dependencies, generates the local kiosk secret, starts all three services, and opens the citizen app. First-time setup may take a few minutes; later starts are fast. Press `Ctrl+C` once in the launcher window to stop everything.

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
Set-Location web
npm test -- --run
npm run build
```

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
```

After any wallet operation, `db/invariant_check.sql` must return zero rows.

## Handoff package

Give the next developer or coding agent all of the following together:

1. This complete Git repository, including the preserved prototype and any uncommitted UI work.
2. `ARCHITECTURE1` as architecture v0.3 and `UI_BACKEND_CONTINUATION_BRIEF.md` from the adjacent `sfg rule` folder.
3. This README and `IMPLEMENTATION_STATUS.md`.
4. The package manager and commands above.
5. Credentials only through approved local secret files or a secret manager; never through prompts, fixtures, documentation, screenshots, or Git.

See `IMPLEMENTATION_STATUS.md` for completed areas, verified commands, and unresolved architecture decisions.
