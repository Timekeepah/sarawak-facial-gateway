# G15 MAD build contract (v0.1, 1 Jan 2027)

One contract for the Flutter app, the web admin and the report. If this file and any other file disagree, this file wins until the disagreement is changed here by pull request.

**Sources, highest first:** (1) MAD Group Assignment 2026 brief (s.3 six essentials, s.4 marks, s.5 hand-in). (2) Aleef's instructions of 1 Jan. (3) Lecturer comments relayed in the 17 Dec review and the 15 Dec group chat. (4) The live Supabase project `oxpvsblgjrvfbrbaluxp`, read-only, checked 1 Jan. (5) The repo code. Where live and repo differ, live is treated as the truth and the difference is stated.

**Dates.** Files due 2 Jan 2027 (brief prints 2 Jan 2028, read as a typo). Demo Wed 6 Jan 2027, 6 PM.

## 1. Architecture and trust boundaries

```
Flutter app (mobile/) ──publishable key + user JWT──► Supabase: Auth, tables (RLS), RPCs, Storage
        │
        └──Bearer user JWT, JPEG frames──► Face service (FastAPI, platform/sfg/api, routes /biometric/*)
Web admin (admin/) ──publishable key + admin's own login──► Supabase RPCs named sfg_admin_*
Kiosk (existing web page) ──X-Kiosk-Key──► Face service (/pay/*) ──server secret──► Supabase
```

- The phone and the admin never hold a service-role key or `SUPABASE_BACKEND_SECRET`. Only the face service does.
- Payment happens at the kiosk, not on the phone. The phone shows wallet, receipts, kiosks and the profile. Top-up is a simulated prototype (no bank or card). That is stated in the report and the demo.
- Android only. Family members, OCR and the `/enrol/*` routes are out of scope for the app.

## 2. Folders and branches

| Path | Content | Owner |
|---|---|---|
| `mobile/` | Flutter app (Android), `flutter_bloc`, `supabase_flutter`, `sqflite`, `geolocator`, `flutter_map`, `image_picker`, `camera`, `flutter_local_notifications`, `flutter_secure_storage` | app builder |
| `admin/` | Web admin: Vite + React + TypeScript + `@supabase/supabase-js`, static deploy (Vercel or Netlify) | admin builder |
| `docs/mad/` | This contract, traceability, proposals, report skeleton, AI log | M3 |
| `platform/sfg/supabase/migrations/2027*` | MAD migrations only | M3 |
| `platform/sfg/api`, `biometric`, `kiosk`, `web`, existing migrations | **Frozen.** No edits from MAD branches. | group |

**Branch rules.** Work on `mad/<area>-<name>` cut from `main_MAD`. Open a pull request into `main_MAD`. A person who did not write it approves it before merge. No force-push to `main_MAD`. No merge to `main`. Every PR states what was run and what was not. No secrets, passwords, keys or real personal data in any file, commit message or screenshot (the repo is public).

## 3. Features and acceptance tests

| ID | Feature (brief item) | Acceptance test (one each) |
|---|---|---|
| F1 | Register, login, token (3a) | Register a new account, close and reopen the app: still signed in. A wrong password shows "IC number or password is incorrect." and stays on login. |
| F2 | Face enrolment, PIN, activation (3a, lecturer: face scan must work) | A new user records front, right and left captures, sets a PIN and reaches the dashboard with `profile_state = active`. Section 6 has the face tests. |
| F3 | BLoC dashboard (3b) | Top up MYR 10 in the app: balance and the activity list update without a manual refresh. |
| F4 | Browse kiosks and nearest kiosk on a map (3c, "browsing") | With location on, the kiosk list is sorted by distance, a search box filters by name, and tapping a kiosk shows it on an in-app map with distance. With location off the list still shows, unsorted, with a hint. |
| F5 | Receipts with where the payment was made, offline cache (3e, lecturer: GPS where payment was made, offline receipts) | After one online load, switch the phone to flight mode: receipts still list with the banner "You are offline. Showing receipts saved on this phone." A receipt for a kiosk payment shows a map pin at that kiosk. |
| F6 | Profile: edit name, profile picture from gallery or camera, "Where my data lives" (3d, lecturer: media, image stored and retrieved, profile editable, show how data is stored) | Change the name and the picture. Sign out, sign in on another phone or reinstall: the new name and the picture come back. The object is visible in Supabase Storage under `avatars/<user id>/avatar.jpg`. |
| F7 | Notifications (3f, lecturer: pop-ups) | With the app open, a kiosk payment for the signed-in user raises a system notification "Payment of MYR x at <merchant>" within 30 seconds. A top-up raises "Wallet topped up". |
| F8 | Help video (lecturer: video; optional, build last) | The Help screen plays a 30 to 60 second bundled clip with play, pause and a visible progress bar. |
| A1 | Admin sign-in | A signed-in non-admin sees "This account is not an admin." and no data. An admin reaches the dashboard. |
| A2 | Admin dashboard counts | Counts match `select count(*)` from the tables. |
| A3 | Users table, suspend and reactivate, avatar thumbnail | Suspend an active user: that user's next kiosk payment is refused and the row shows `suspended`. Reactivate restores `active`. |
| A4 | Kiosks add or edit with coordinates | Add a kiosk with coordinates: it appears in the app's kiosk list after refresh. |
| A5 | Transactions with filters and CSV export | Filter by type and date. The exported CSV row count equals the filtered count. |
| A6 | Audit log viewer | Suspending a user in A3 appears as `ADMIN_PROFILE_STATE_CHANGED`. |

The kiosk list shows every kiosk that has coordinates. Only `SFG-KIOSK-001` can take a real payment, because the face service accepts only the key in its own `kiosk.key` file. Kiosks added in the admin are for the locator and map. Say this in the report.

## 4. Screens and flow

`Splash → Welcome → Register (form + consent text) → Face enrolment (3 captures) → Set PIN → Review and activate → Home`
`Login → Home`. Bottom tabs on Home: **Home** (balance, activity, top-up) · **Kiosks** (list, search, map) · **Receipts** (list, type filter, detail with map) · **Profile** (picture, edit name, Data and storage, Change PIN, Re-enrol face, Help video, Sign out).
Account states on sign-in: `pending_face` resumes at face enrolment, `pending_pin` at Set PIN, `pending_review` at Review, `suspended` shows "Your account is suspended. Contact the SFG administrator." and no data, `active` goes Home.
Design system: one theme file, Material 3, minimum tap target 48 dp, works at 360 dp and 600 dp width.

## 5. Data contract

**Phone reads (RLS, own rows only).** `profiles(id, ic_number, full_name, email, enrolment_status, consent_status, profile_state, avatar_path, created_at, updated_at)`. `wallets(id, balance, currency)`. `transactions(id, type, status, amount, balance_after, merchant_name, kiosk_id, auth_method, reference, created_at)`. Transaction `type` values: `topup, purchase, transfer_out, transfer_in, reversal`.
**Phone writes.** `profiles.full_name` (2 to 120 characters) and `profiles.avatar_path` (only `<own id>/avatar.jpg`) by update. Everything else through the RPCs below.
**Storage.** Private bucket `avatars`, object `<user id>/avatar.jpg`, JPEG only, 2 MB maximum. The app resizes to 512 px wide and JPEG quality 80 before upload, then uses `createSignedUrl(path, 3600)` and keeps a local copy for offline.

| RPC or function (signed-in caller) | Arguments | Result and errors |
|---|---|---|
| `sfg_start_enrolment()` | none | Records consent. `profile_not_ready_for_enrolment` |
| `sfg_complete_face_enrolment()` **new** | none | Moves `pending_face` to `pending_pin` (or to `active` on re-enrolment). `face_enrolment_incomplete` = fewer than three stored poses, show the face retry screen. `enrolment_not_ready` = treat as success if the profile is already `pending_pin` or `active` |
| `sfg_set_registration_pin(p_pin)` | 6-digit string | `invalid_pin`, `pin_not_ready` |
| `sfg_activate_profile()` | none | `profile_not_ready` |
| `sfg_change_pin(p_current_pin, p_new_pin, p_new_pin_confirm)` | strings | `wrong_pin`, `invalid_pin`, `pin_mismatch`, `pin_blocklisted`, `pin_unchanged`, `profile_not_active` |
| `sfg_start_face_reenrolment()` | none | `profile_not_ready_for_reenrolment` |
| `sfg_user_topup_wallet(p_amount, p_idempotency_key)` | MYR 1.00 to 5,000.00, two decimals; a fresh UUID key per tap | `transaction_id, balance_after`. `invalid_amount` |
| `sfg_list_kiosks()` **new** | none | `id, kiosk_name, merchant_name, merchant_location, latitude, longitude, is_active` for kiosks with coordinates |
| Edge function `register-citizen` | `ic, full_name, email, password, password_confirm` (JSON POST) | 201, or 4xx with `message`. Password 8 to 72 characters |
| `sfg_admin_dashboard_counts`, `sfg_admin_list_profiles(p_state, p_search, p_limit, p_offset)`, `sfg_admin_set_profile_state(p_id, p_state)`, `sfg_admin_list_kiosks`, `sfg_admin_upsert_kiosk(p_id, p_kiosk_name, p_merchant_name, p_merchant_location, p_latitude, p_longitude, p_is_active)`, `sfg_admin_list_transactions(p_from, p_to, p_type, p_status, p_limit, p_offset)`, `sfg_admin_list_audit(p_limit, p_offset)` **new** | as listed | `admin_required` for non-admins. Users return the IC masked to the last four digits and never `pin_hash`. Audit returns no `detail` column |

**Login.** The login name is the IC number turned into `ic-<12 digits>@login.sfg.example` (same rule as the web app). **Admin account.** An ordinary Supabase user whose id is in `public.admin_users`. Aleef creates it once in the dashboard and runs the one-line insert shown in `20270101090200_mad_003_admin_role.sql`. No admin credential goes in any file.
**Offline cache.** SQLite `sfg_receipts.db`, table `receipts(id, user_id, reference, type, status, amount, balance_after, merchant_name, kiosk_id, merchant_location, latitude, longitude, created_at)`, filled after each successful online load. Cache the kiosk list the same way (`kiosks_cache`). Payment location = the kiosk's coordinates, joined by `kiosk_id`. No GPS column is added to `transactions`.
**Notifications.** While the app is in the foreground, poll `transactions` newer than the last seen `created_at` every 20 seconds and on resume. Local notifications only, no server push.
**Error display.** Show the `message` returned by the server or RPC. Network failure: "No connection. Showing saved data." Never show a stack trace.

## 6. Face scan (top priority)

**What runs where.** The phone sends live camera frames to the face service, which runs the frozen core (YuNet detection, Silent Face liveness, SFace template). The core code and thresholds are not touched. Only `/biometric/*` is used. **Never** call `/enrol/*` (a simulator driven by the `X-SFG-Simulation` header) or send that header.

### 6.1 Registration calls (phone to face service)
All calls carry `Authorization: Bearer <Supabase access token>`. Face base URL comes from the build setting `FACE_API_BASE_URL`.

| Step | Call | Notes |
|---|---|---|
| 1 | `POST /biometric/session` JSON `{"purpose":"enrol"}` (`"reenrol"` for re-enrolment) | Returns `session_id, nonce, required_positions ["front","right","left"], expires_at`. Session life 15 minutes. A new session cancels the old one |
| 2 | `POST /biometric/capture`, multipart fields `session_id`, `nonce`, `pose` (`front`/`right`/`left`), `frame` (file, `image/jpeg`) | One call per pose. Returns `capture_status`, `liveness_status`, `positions_complete`, `templates_accepted` |
| 3 | `POST /biometric/complete` JSON `{"session_id":"…"}` | Needs all three poses. Returns `next_step`. Seals and uploads the templates |
| 4 | RPC `sfg_complete_face_enrolment()` | Moves the profile on. Only succeeds if three poses are stored |
| – | `POST /biometric/cancel` `{"session_id"}` (204), `GET /biometric/status` | Cancel on back-out. Status for resume |

**Image format.** JPEG, `Content-Type: image/jpeg`, real JPEG bytes (PNG also accepted). Send 640 × 480 or similar at quality 80, **at most 400 KB and never above 1 MB** (see 6.4). Server hard limits: 5 MiB, 20 million pixels.

**Refusals are mostly HTTP 200 with a status, not an error code.** Show the text in the right-hand column.

| Answer | Message to the user |
|---|---|
| `capture_status: NO_FACE` | "No face found. Centre your face in the frame and try again." |
| `MULTIPLE_FACES` | "More than one face found. Only you should be in the picture." |
| `INVALID_CAPTURE` | "That picture could not be used. Improve the light and try again." |
| `CAMERA_ERROR` | "Camera problem. Check camera permission and try again." |
| `liveness_status: PAD_REJECT` | "We could not confirm a live face. Use your own face, not a photo or a screen." |
| `PAD_UNCERTAIN` | "Not sure this is a live face. Hold still in good light and try again." |
| `PAD_ERROR` | "The liveness check failed. Try again." |
| HTTP 401 `authentication_required` | "Sign in again to continue." |
| HTTP 404 `session_not_found` | "This enrolment session ended. Start again." (new session) |
| HTTP 413 / 415 / 422 `invalid_capture`, `invalid_media_type` | "That picture could not be used. Try again." (app bug if repeated) |
| HTTP 422 `insufficient_templates` | "Record all three positions first." |
| HTTP 500 `capture_not_stored`, `capture_not_secured` | "Your capture could not be secured. Try again." |
| HTTP 503 `models_unavailable`, `template_upload_failed`, `template_persistence_unavailable`, `identity_verification_unavailable` | "Face service is unavailable. Nothing was saved. Try again later." |
| Network failure or timeout (10 s) | "Face service could not be reached. Check the connection and the server address." |

A refused capture is not counted. The screen stays on the same pose. The app does not retry automatically.

### 6.2 Kiosk identification and payment (existing kiosk page, for the demo and the tests)
All calls carry `X-Kiosk-Key` (value from `api/.runtime/kiosk.key`, entered on the kiosk setup field, never committed).

| Step | Call | Answers |
|---|---|---|
| 1 | `POST /pay/session` `{"kiosk_id":"SFG-KIOSK-001","amount":"12.50"}` | `session_id`, `nonce` |
| 2 | `POST /pay/identify` multipart `session_id`, `nonce`, `frame` | 200 `MATCH_CONFIRMED` with a masked name and masked IC. 200 `{capture_status}` for NO_FACE, MULTIPLE_FACES, INVALID_CAPTURE, CAMERA_ERROR. 403 `liveness_rejected`. 404 `identity_not_confirmed` (NO_MATCH). 409 `identity_not_confirmed` (AMBIGUOUS_MATCH). 503 `identity_not_confirmed` (MATCH_ERROR) or `real_kiosk_unavailable`. 429 `identify_limit_reached` after 10 frames |
| 3 | `POST /pay/identity/confirm` `{"session_id","nonce","confirmed":true}` | Person says "Yes, that is me". `false` ends the session |
| 4 | `POST /pay/confirm` `{"session_id","nonce","pin":"<6 digits>"}` | 200 with `transaction_id`. 401 `wrong_pin` with `attempts_left`. 423 `pin_locked` (3 wrong PINs, session ends). 409 `identity_confirmation_required`. 409 `insufficient_funds`. 409 `account_unavailable` (for example a suspended user). 409 `kiosk_unavailable` |

The PIN is asked only after the person confirms the identity. No wallet change happens before step 4 succeeds.

### 6.3 Face acceptance tests (none has been run; see `FACE_TEST_SHEET.md`)
T1 a live person registers front, right and left and can finish. T2 a printed photo and a phone screen are refused at capture. T3 two faces, or no face, are refused and not counted. T4 the right user is identified at the kiosk. T5 a stranger is not identified (NO_MATCH or AMBIGUOUS, never a charge). T6 the PIN is asked before any charge, and a wrong PIN charges nothing. T7 a user who never scanned a face cannot reach `pending_pin` (database test, passed on a scratch copy, not yet live). **What the code cannot guarantee:** it does not check that the head actually turns for right and left. The pose label is a string the phone sends. The kiosk later matches only the `front` template. Three captures of the same pose would pass. The app's screen must tell the person to turn, and the test sheet checks it by eye. No accuracy, false-accept or false-reject claim is made. Thresholds stay as coded (SFace match 0.40, ambiguity margin 0.05).

### 6.4 "No picture is stored or logged": checked against the code
**True:** the frame is decoded in memory, passed to the core and dropped (`biometric_core.py`, `biometric.py`). The code writes no image file. Logs carry status words only. The API never returns a template, score or embedding. What is stored is an **encrypted numeric template** (AES-GCM, key in a local file), in a private database table and a local SQLite file on the face-service machine.
**One mismatch to report.** Starlette keeps an upload in memory only up to 1 MB. A larger upload is written to the server's temporary folder until the request closes. The server allows up to 5 MiB. So "no image is written to disk" is true only for frames of 1 MB or less. The contract therefore caps the phone at 400 KB. A server-side cap is a change to frozen code and is left to the group.
**Consent text (shown before the first capture, must be accepted):** "SFG uses your camera to turn your face into an encrypted numeric template used to recognise you at SFG kiosks. The camera picture itself is not saved. It is checked in memory and then discarded. The template is stored encrypted. Re-enrolling replaces it. This is a university prototype."

### 6.5 Where the face service runs for the demo (pick: A)
The phone's address comes from `--dart-define=FACE_API_BASE_URL=https://…` at build time. Because v2 hard-coded a free ngrok address that changes, the app also has a hidden "Server address" field under Profile (long-press the version label), stored in secure storage, so a wrong address never needs a new APK.

| Option | Needs | Risk |
|---|---|---|
| **A. Demo laptop runs `run-sfg` and exposes port 8000 through one stable tunnel** (ngrok free static domain, or a Cloudflare named tunnel) | Laptop with Python 3.13, Node 22, about 300 MB of models; ngrok account; laptop awake and online at 6 PM. **Pick**, because the kiosk page and the key files already live on that laptop | Single point of failure. Fall back to the laptop's hotspot and the same tunnel |
| B. Same laptop, phone on the same Wi-Fi by LAN address | Change the launcher's bind from 127.0.0.1 (frozen code); Android blocks plain HTTP by default | Needs an edit to frozen code. Not recommended |
| C. Cloud container (Render, Railway, Fly, or a Hugging Face Space) | A Dockerfile (none in the repo), CPU torch 2.6, models, the sealing key, secrets set as host secrets | About a day of work, free tiers sleep, face frames pass through a third party. Only if A proves unreliable |

**What the face service needs (names only).** Server env: `SUPABASE_URL`, `SUPABASE_PUBLISHABLE_KEY` (lets it verify the phone's token), `SUPABASE_BACKEND_SECRET` (server-side Supabase access, never on a phone), `CORECV_ROOT`, `APP_ENV`, `CORS_ALLOWED_ORIGINS`. Files: the four pinned model files, fetched by `scripts/fetch_models.py` into `biometric/`; the sealing key file `api/.runtime/biometric-template.key` (created on first run); the kiosk key file `api/.runtime/kiosk.key`. `GET /health` must show `biometric_core.state = loaded`, `template_persistence = configured`, `real_kiosk_payment = configured` before any test.
**One service can do both registration and kiosk identification, on one condition.** The kiosk path loads the sealed templates from Supabase and opens them with the same key file. The key file is a local file. A new machine or a deleted `.runtime` folder creates a new key, and every earlier enrolment then stops matching. So register (or re-register) the demo users on the demo laptop, back up the key file outside git, and never delete `.runtime`.

### 6.6 The shortcut functions must not be reachable from the app
The three functions `sfg_complete_dev_enrolment`, `sfg_complete_dev_family_enrolment`, `sfg_record_dev_family_capture` are not called anywhere in `mobile/` or `admin/`. `docs/mad/checks/check_no_dev_shortcuts.sh` fails a build if those names, `/enrol/`, or `X-SFG-Simulation` appear in those folders. It runs before every merge. The phone uses `sfg_complete_face_enrolment` instead. Restricting the old functions in the live database is a separate decision for Aleef: `DEV_ENROLMENT_PROPOSAL.md`.

## 7. Environment variable names (values never in the repo)
Mobile, `--dart-define`: `SUPABASE_URL`, `SUPABASE_PUBLISHABLE_KEY`, `FACE_API_BASE_URL`. Admin, Vite: `VITE_SUPABASE_URL`, `VITE_SUPABASE_PUBLISHABLE_KEY`. Face service: as in 6.5. Each folder ships an `.env.example` with placeholders only.

## 8. Error cases the builders must handle
Offline on launch (use cache), expired session (back to Login), location permission denied or off (F4 fallback), camera permission denied (F2 and F6 show a settings hint), face service unreachable (6.1), suspended account, empty kiosk list ("No kiosks have coordinates yet"), upload over 2 MB (resize first), admin not an admin (A1).

## 9. Database changes and approval
Four new migration files, none applied to live. Applying them, and any change to live rows or policies, needs Aleef's own yes. Each file has its undo in a comment. `DB_COMPARISON.md` lists every table, column and function in this contract against live and against the migrations. The live kiosk row has no coordinates and is `is_active = true` (the repo seed says inactive). It is left as it is. Coordinates are entered in the admin (A4).

## 10. Definition of done (per item)
Acceptance test passes on a real Android device or an emulator. `flutter analyze` and `flutter test` (mobile), `npm run build` (admin) pass. No forbidden names (6.6). No secrets. PR approved by someone else. Traceability row updated in `TRACEABILITY.md`.
