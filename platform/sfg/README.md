# Sarawak Facial Gateway

This repository contains the architecture v0.3 implementation and integrated
development system: `web/`, `api/`, `supabase/`, `kiosk/`, and `scripts/`.

The active profile is the payment/wallet prototype. It uses face matching to identify and the main account holder's six-digit PIN to authorize. It never maps payment success to `SERVICE_ACCESS_GRANTED`.

## Current implementation boundary

The React citizen app is connected to the active `Sarawak Facial Gateway (SFG)` Supabase project. Supabase Auth owns password hashes and sessions; registered profile, wallet, Family Member, and transaction data persist in PostgreSQL under RLS. IC numbers are login identifiers only and are not checked against a government system.

**Face recognition is real for citizen enrolment and main-citizen kiosk identification.** Registration, personal face re-enrolment, and the kiosk capture live camera frames and process them in the trusted FastAPI tier with the frozen SFG Shared Biometric Core in `biometric/`: YuNet detection, Silent Face passive liveness, and SFace embedding. Accepted enrolment captures become AES-GCM-sealed private templates. Kiosk identification decrypts eligible front templates only inside the trusted tier, runs the mother's protected linear 1:N policy, proposes one masked identity, requires an explicit Yes, then verifies that Supabase profile's six-digit PIN before invoking an idempotent server-side Supabase wallet deduction. A frame is decoded, processed, and discarded inside one request; no image is written to disk, browser storage, or a log, and no template, embedding, or score is ever returned to a browser or kiosk.

The liveness check is intended to reject spoof attempts. Verify its behaviour with the [manual test sheet](../../docs/mad/FACE_TEST_SHEET.md) on the target hardware.

The real kiosk path requires `supabase/migrations/20260824013625_real_kiosk_face_payment.sql`, the trusted service credential, an active kiosk, and a citizen with a current three-pose generation. Migration `20260824013625` is applied to the active Supabase project, and the trusted gallery/profile/decryption probes currently pass for one eligible generation. It fails closed with `real_kiosk_unavailable` when any hosted dependency is absent or malformed. Still simulated or incomplete: external bank/card settlement, top-ups, Family Member face capture/identification, and document OCR. No government identity system is connected, and no accuracy, FAR, FRR, PAD, or certification claim is made. The kiosk uses the explicit POC application threshold `0.40`; target-hardware calibration remains required.

## Prerequisites

- Node.js 22+
- Python 3.13+
- About 300 MB of disk for the face recognition runtime and pinned models, downloaded on first run
- An authorised test project for persistent data. Before launching, create ignored `web/.env.local` with `VITE_SUPABASE_URL` and `VITE_SUPABASE_PUBLISHABLE_KEY`. A clean checkout does not supply `web/.env.example`. Configure `SUPABASE_BACKEND_SECRET` only for the API in ignored `api/.env`. Never put server credentials in a browser variable.

## Run the complete system

On Windows, double-click `run-sfg.cmd`, or run this one command from `platform/sfg/`:

```powershell
.\run-sfg.cmd
```

On macOS or Linux, run:

```bash
python3 scripts/run_platform.py
```

The launcher automatically creates the Python environment, installs missing backend and frontend dependencies, installs the face recognition runtime, downloads and hash-verifies the four commit-pinned biometric models, generates the local secrets, starts all three services, and opens the citizen app. First-time setup downloads roughly 300 MB and may take several minutes; later starts are fast. Press `Ctrl+C` once in the launcher window to stop everything.

- Citizen app: `http://127.0.0.1:5500`
- Merchant kiosk: `http://127.0.0.1:5501`
- API documentation: `http://127.0.0.1:8000/docs`
- API health: `http://127.0.0.1:8000/health`

The launcher connects the citizen app and trusted FastAPI tier to the active Supabase project when the required server-only configuration exists. Registration profiles, authenticated sessions, wallets, Family Members, sealed citizen face generations, and transaction records persist across restarts. A Family Member must record front, right, and left development-capture positions before their profile becomes active and transfers are enabled. IC numbers are mock POC login identifiers and are not government-verified; no face image is stored and top-ups do not connect to a bank or card. The in-memory biometric simulator is now restricted to explicit automated test scenarios and is not requested by the kiosk UI.

The generated development kiosk key is written to the git-ignored `api/.runtime/kiosk.key`; enter it into the kiosk setup field. Do not paste that value into source, documentation, screenshots, chat, or Git.

Optional launcher commands:

```powershell
# Prepare dependencies without starting the services
python scripts\run_platform.py --setup-only

# Start without opening a browser tab
python scripts\run_platform.py --no-open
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

The single migration sequence is in `supabase/migrations/`. See [the approval table](../../docs/mad/DB_COMPARISON.md) before applying any changes.

After wallet operations, [the balance check](../../docs/mad/checks/wallet_balances.sql) must return zero rows.
