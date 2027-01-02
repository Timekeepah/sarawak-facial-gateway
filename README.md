# Sarawak Facial Gateway · MAD

SFG is a student demo of face enrolment and PIN-authorised payments with a simulated wallet. It grew from the team's August SFG prototype. The [app contract](docs/mad/CONTRACT.md) and [demo checklist](docs/mad/TRACEABILITY.md) describe the assignment.

## Where to start

| Folder | Purpose |
| --- | --- |
| `platform/sfg/api` and `platform/sfg/biometric` | FastAPI, face matching and the model package it loads |
| `platform/sfg/web` and `platform/sfg/kiosk` | August citizen website and the merchant kiosk for the wallet demo |
| `platform/sfg/supabase` | Registration function and the single ordered migration directory |
| `kiosk/`, `biometric-core/`, `SFG_Registration_Core_v1/` | Separate presentation launcher, kiosk service and its two Python dependencies |
| `docs/mad/` | Project plan, demo checks and scratch database tests |

The Flutter app and staff dashboard are on `mad/mobile` and `mad/admin`. This base doesn't include those directories yet.

## Run locally

- **Wallet demo** — Follow [platform setup](platform/sfg/README.md) with Node 22+ and Python 3.13+. Configure an authorised test environment first. From `platform/sfg/`, run `python3 scripts/run_platform.py` or `run-sfg.cmd` on Windows. The website uses port 5500, the payment kiosk 5501 and the API 8000. Use the kiosk on **5501** to demonstrate a wallet debit and receipt.
- **Presentation** — On a prepared Windows machine, `run-demo.cmd` starts the website and platform API plus the root kiosk on 5173 and its service on 8100. The default page creates a local demonstration receipt. It does not debit the wallet. Run one launcher at a time.
- **Client branches** — With the relevant tree present, use `cd admin && npm ci && npm run dev` for the synthetic dashboard or `cd mobile && flutter pub get && flutter run` for the Flutter preview without hosted settings.
- **Database checks** — From the root, run `bash docs/mad/db-tests/run_all.sh` with [these prerequisites](docs/mad/db-tests/README.md). See the [approval and undo table](docs/mad/DB_COMPARISON.md). Optional 010 must stay on hold while the website is supported.

Keep credentials and model data outside Git. The separate face branch needs a kiosk that can prompt for a turn before it can be used for the payment demo.
