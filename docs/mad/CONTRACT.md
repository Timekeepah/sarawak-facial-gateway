# G15 MAD build contract (v0.2, proposed for approval)

One contract for the Flutter app, the web admin and the report. If this file and any other file disagree, this file wins until the disagreement is changed here by pull request.

**Scope.** MAD coursework and simulated MYR only. This revision follows the assignment brief, the team's decisions and the frozen API at `29cf0b3`. Database statements describe the proposed 2027 migrations. Earlier live observations are historical. No deployment is implied. The conditional face changes in section 6 are separate.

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

**Branch rules.** The corrections branch `mad/contract-fixes` starts at `mad/contract-db`. Other MAD branches start at `main_MAD`. Open a pull request into `main_MAD`. A person who did not write it approves it before merge. No force-push to `main_MAD`. No merge to `main`. Every PR states what was run and what was not. No secrets, passwords, keys or real personal data in any file, commit message or screenshot (the repo is public).

## 3. Features and acceptance tests

| ID | Feature (brief item) | Acceptance test (one each) |
|---|---|---|
| F1 | Register, login, token (3a) | Register a new account, close and reopen the app: still signed in. A wrong password shows "IC number or password is incorrect." and stays on login. |
| F2 | Face enrolment, PIN, activation (3a, lecturer: face scan must work) | A new user records front, right and left captures, sets a PIN and reaches the dashboard with `profile_state = active`. Section 6 has the face tests. |
| F3 | BLoC dashboard (3b) | Top up MYR 10 in the app: balance and the activity list update without a manual refresh. |
| F4 | Browse kiosks and nearest kiosk on a map (3c, "browsing") | With location on, the kiosk list is sorted by distance, a search box filters by name, and tapping a kiosk shows it on an in-app map with distance. With location off the list still shows, unsorted, with a hint. |
| F5 | Receipts with where the payment was made, offline cache (3e, lecturer: GPS where payment was made, offline receipts) | After one online load, switch the phone to flight mode: receipts still list with the banner "You are offline. Showing receipts saved on this phone." Move the kiosk in admin and reload. The receipt pin stays at the original coordinates. Older purchases without a snapshot show “location not recorded”. |
| F6 | Profile: edit name, profile picture from gallery or camera, "Where my data lives" (3d, lecturer: media, image stored and retrieved, profile editable, show how data is stored) | Change the name and the picture. Sign out, sign in on another phone or reinstall: the new name and the picture come back. The object is visible in Supabase Storage under `avatars/<user id>/avatar.jpg`. |
| F7 | Notifications (3f, lecturer: pop-ups) | With the app open, a kiosk payment for the signed-in user raises a system notification "Payment of MYR x at <merchant>" within 30 seconds. A top-up raises "Wallet topped up". |
| F8 | Help video (lecturer: video; optional, build last) | The Help screen plays a 30 to 60 second bundled clip with play, pause and a visible progress bar. |
| A1 | Admin sign-in | A signed-in non-admin sees "This account is not an admin." and no data. An admin reaches the dashboard. |
| A2 | Admin dashboard counts | Counts match `select count(*)` from the tables. |
| A3 | Users table, suspend and reactivate, avatar thumbnail | Suspend an active user: that user's next kiosk payment is refused and the row shows `suspended`. Reactivate restores `active` only with consent, completed enrolment, a PIN and three active poses in one generation. Otherwise show “Reactivation requires completed face and PIN setup.” |
| A4 | Kiosks add or edit with coordinates | Add a kiosk with coordinates: it appears in the app's kiosk list after refresh. |
| A5 | Transactions with filters and CSV export | Filter by type and date. The exported CSV row count equals the filtered count. |
| A6 | Audit log viewer | Suspending a user in A3 appears as `ADMIN_PROFILE_STATE_CHANGED`. |

The kiosk list shows every kiosk that has coordinates. Only an active `SFG-KIOSK-001` can take a demo payment. The API registers that ID from its local kiosk key. Kiosks added in the admin are for the locator and map. Say this in the report.

## 4. Screens and flow

`Splash → Welcome → Register (form + consent text) → Face enrolment (3 captures) → Set PIN → Review and activate → Home`
`Login → Home`. Bottom tabs on Home: **Home** (balance, activity, top-up) · **Kiosks** (list, search, map) · **Receipts** (list, type filter, detail with map) · **Profile** (picture, edit name, Data and storage, Change PIN, Re-enrol face, Help video, Sign out).
On sign-in, refresh and resume, read `profile_state`. Route `pending_face` to capture, `pending_pin` to Set PIN, `pending_review` to Review and `active` to Home. For `suspended`, show **“Your account is suspended. Contact the SFG administrator.”** Stop payment, top-up, enrolment and notification actions. Offer sign-out. Recheck state after a failed write, including a face upload refusal.

Suspension prevents new purchases, top-ups and hosted template inserts. It leaves Auth sessions, access to the person's own profile, picture, wallets, receipts, existing family records and the kiosk list intact. Existing grants still permit name and avatar edits. Locally cached data can remain visible to that account. A disconnected phone cannot discover a new suspension until it reconnects. The face server can still stage local captures before a hosted refusal. The frozen web app currently routes a suspended login to registration. A web owner must correct that message separately.

Design system: one theme file, Material 3, minimum tap target 48 dp, works at 360 dp and 600 dp width.

## 5. Data contract

**Phone reads.** RLS limits personal records to the signed-in user. Read `profiles(id, ic_number, full_name, email, enrolment_status, consent_status, profile_state, avatar_path, created_at, updated_at)`. Select `wallets(id, balance, currency)` with `family_member_id IS NULL`. Require exactly one main wallet. Never take the first wallet in a list.

Filter activity, receipts, caching and notifications by `transactions.wallet_id = <main wallet id>` and `family_member_id IS NULL`. Read `id, wallet_id, type, status, amount, balance_after, merchant_name, kiosk_id, merchant_location, latitude, longitude, auth_method, reference, created_at`. Types are `topup, purchase, transfer_out, transfer_in, reversal`. The user's main-wallet leg of a family transfer remains part of main-wallet history.

**Phone writes.** `profiles.full_name` (validate 2 to 120 characters in the form) and `profiles.avatar_path` (only `<own id>/avatar.jpg`) by update. Everything else through the RPCs below.
**Storage.** Private bucket `avatars`, object `<user id>/avatar.jpg`, JPEG only, 2 MiB maximum. The app resizes to 512 px wide and JPEG quality 80 before upload, then uses `createSignedUrl(path, 3600)` and keeps a local copy for offline.

| RPC or function (signed-in caller) | Arguments | Result and errors |
|---|---|---|
| `sfg_start_enrolment()` | none | Records consent. `profile_not_ready_for_enrolment` |
| `sfg_complete_face_enrolment()` | none | Moves `pending_face` to `pending_pin` (or to `active` on re-enrolment). See section 6.1 for incomplete, stale and repeated calls |
| `sfg_set_registration_pin(p_pin)` | 6-digit string | `invalid_pin`, `pin_not_ready` |
| `sfg_activate_profile()` | none | `profile_not_ready` |
| `sfg_change_pin(p_current_pin, p_new_pin, p_new_pin_confirm)` | strings | `wrong_pin`, `invalid_pin`, `pin_mismatch`, `pin_blocklisted`, `pin_unchanged`, `profile_not_active` |
| `sfg_start_face_reenrolment()` | none | `profile_not_ready_for_reenrolment` |
| `sfg_user_topup_wallet(p_amount, p_idempotency_key)` | MYR 1.00 to 5,000.00, up to two decimals, one UUID per intended top-up, reused on network retry | `transaction_id, balance_after`. `invalid_amount` |
| `sfg_list_kiosks()` | none | `id, kiosk_name, merchant_name, merchant_location, latitude, longitude, is_active` for kiosks with coordinates |
| Edge function `register-citizen` | `ic, full_name, email, password, password_confirm` (JSON POST) | 201 with `citizen_id, enrolment_status, next_step`, then sign in. Errors include 4xx and 503 with `message`. Password 8 to 72 characters |
| `sfg_admin_dashboard_counts`, `sfg_admin_list_profiles(p_state, p_search, p_limit, p_offset)`, `sfg_admin_set_profile_state(p_id, p_state)`, `sfg_admin_list_kiosks`, `sfg_admin_upsert_kiosk(p_id, p_kiosk_name, p_merchant_name, p_merchant_location, p_latitude, p_longitude, p_is_active)`, `sfg_admin_list_transactions(p_from, p_to, p_type, p_status, p_limit, p_offset)`, `sfg_admin_list_audit(p_limit, p_offset)` | as listed | `admin_required` for non-admins. Users return the IC masked to the last four digits and never `pin_hash`. Audit returns no `detail` column |

**Login.** The login name is the IC number turned into `ic-<12 digits>@login.sfg.example` (same rule as the web app). **Admin account.** An ordinary Supabase user whose id is in `public.admin_users`. Aleef creates it once in the dashboard and runs the one-line insert shown in `20270101090200_mad_003_admin_role.sql`. No admin credential goes in any file.
**Offline cache.** SQLite `sfg_receipts.db` stores the section 5 receipt fields plus `user_id` and a separate `kiosks_cache` for the locator. Populate after successful loads. Use only the transaction snapshot for receipt maps. If the coordinates are missing, show “location not recorded”. Never infer historical coordinates from the current kiosk. Keep cached receipts, photos and polling cursors separate by user ID. Clear them on sign-out and prevent display before resolving the account.

**Notifications.** Request notification permission. While foregrounded, poll every 20 seconds and on resume for completed purchases and top-ups on the main wallet. Include the last timestamp and deduplicate by transaction ID. Initialise the cursor on first load to avoid alerting on old receipts. No background delivery is promised.

**Errors.** Prefer the state-specific guidance below. For a failed read show “No connection. Showing saved data.” only if this account has saved data. Do not show stack traces or repeat an uncertain payment.

## 6. Face scan (top priority)

**What runs where.** The phone sends live camera frames to the face service, which runs the frozen core (YuNet detection, Silent Face liveness, SFace template). The core code and thresholds are not touched. Only `/biometric/*` is used. **Never** call `/enrol/*` (a simulator driven by the `X-SFG-Simulation` header) or send that header.

### 6.1 Registration and replacement in call order

Use the approved HTTPS face origin and `Authorization: Bearer <Supabase access token>` on every biometric call. JSON requests are strict. Errors use `error`, `message` and sometimes extra status fields.

1. For a new account, POST to the `register-citizen` Edge Function, then sign in with the IC-derived login and password. Registration itself returns no access token. Restore an existing valid session on resume.
2. Record explicit consent. **Call `sfg_start_enrolment()` before the first face session.** For replacement from an active account, call `sfg_start_face_reenrolment()` once instead. This sets `pending_face` and temporarily prevents payment. Reopening a pending replacement must not restart it. Do not call either start RPC after successful upload.
3. POST `/biometric/session` with `{"purpose":"enrol"}` or `{"purpose":"reenrol"}`. Returns `session_id, correlation_id, nonce, expires_at, purpose, enrolment_status, required_positions, positions_complete, templates_accepted`. Default expiry is 900 seconds. Use the returned expiry. A new session supersedes the previous open one.
4. POST `/biometric/capture` with multipart `session_id`, `nonce`, `pose` and file `frame`. Send one live capture for each of `front`, `right`, `left`. Keep exactly these three positions configured because hosted persistence requires them. Expect `capture_status`, optional `liveness_status` and `diagnostic_code`, plus `positions_complete` (list), `templates_accepted` (count) and `required_positions`. Advance only on `CAPTURE_READY` with `PAD_LIVE` and the requested pose in that list.
5. POST `/biometric/complete` with `{"session_id":"…"}`. The service uploads one encrypted generation, commits locally and consumes the session. Returns `enrolment_status, template_status, templates_stored, purpose, next_step`. The suggested next step is `set_pin` for enrolment or `dashboard` for replacement. The account transition still requires step 6.
6. Call `sfg_complete_face_enrolment()` and reload the profile. Three active poses must share a generation. Replacement requires all three to be newer than its start. On `pending_pin`, call `sfg_set_registration_pin(p_pin)` with six digits, review, then call `sfg_activate_profile()`. A completed replacement returns directly to `active` with the original PIN.
7. On a lost response, `enrolment_not_ready` or `face_enrolment_incomplete`, reload the profile first. Resume at its actual state. If still `pending_face` after an uncertain upload, try the checked completion RPC before repeating capture. Incomplete, stale or mixed evidence requires fresh capture. Never bypass a refusal.

**Cancel and resume.** POST `/biometric/cancel` with `{"session_id":"…"}` while the session is open. HTTP 204 discards its local staged templates. It does not undo a database state change. GET `/biometric/status` returns `templates_stored, template_status, enrolment_status, positions_complete, required_positions` for locally committed templates. A previous generation may still appear during replacement. Retain the current session's progress in memory or restart if lost.

**Frames.** Send a real JPEG as `image/jpeg`, around 640 × 480 at quality 80, at most 400 KB. The baseline also accepts PNG with matching MIME. The upload default is 5 MiB per frame and the decoded limit is 20 million pixels. Never send a large image to test the limit with personal data.

| Response | App action |
|---|---|
| 200 `NO_FACE`, `MULTIPLE_FACES` | Centre your face, with only one person in view. Stay on this pose. |
| 200 `INVALID_CAPTURE`, `CAMERA_ERROR` | Check lighting or camera permission and try again. |
| 200 `PAD_REJECT` | “We could not confirm a live face. Use your own face, not a photo or a screen.” |
| 200 `PAD_UNCERTAIN`, `PAD_ERROR` | Hold still in good light and retry. Never count a refusal. |
| 401 `authentication_required` or `invalid_session` | Refresh or sign in again. |
| 404 `session_not_found` | Expired, superseded or mismatched session. Start a new face session. |
| 413 / 422 `invalid_capture`, 415 `invalid_media_type` | Check pose, bytes, size and MIME. |
| 422 `invalid_request` or `insufficient_templates` | Correct the fields or finish every required pose. |
| 500 `capture_not_stored`, `capture_not_secured` | The capture could not be secured. Retry manually. |
| 503 `models_unavailable`, `identity_verification_unavailable`, `template_persistence_unavailable`, `template_upload_failed`, or network timeout | “We could not confirm enrolment. Check your account before trying again.” A 10 s client timeout is a local policy. Check suspension and use step 7. |

**Conditional behaviour — only if Alep approves the face fix** (`mad/face-liveness-fix`, reviewed at `d3c7b2b`). Capture can return 422 `pose_mismatch`. Prompt for the requested direction and retry that pose. Completion can return 422 `identity_not_confirmed`. Retake all three with the same person. The entire multipart request, including overhead, must fit within 1 MiB or the smaller parser spool limit. Over-limit requests return 413 `invalid_capture`. This also applies to payment frames.

### 6.2 Kiosk identification and payment

Use `X-Kiosk-Key` on every call, supplied at kiosk setup. Keep it off the phone. Use the same media rules for identification. The default payment session lifetime is 90 seconds.

| Order | Request | Successful response |
|---|---|---|
| 1 | POST `/pay/session` with `{"kiosk_id":"SFG-KIOSK-001","amount":"12.50"}`. Positive amount, at most 12 digits and two decimal places. | `session_id, correlation_id, nonce, expires_at, kiosk_id, kiosk_name` |
| 2 | POST `/pay/identify` multipart `session_id, nonce, frame` | `capture_status, liveness_status, match_status, citizen_display_name, masked_ic, subject_type, amount, identity_confirmation_status`. Show the masked name and IC only after `MATCH_CONFIRMED` and `IDENTITY_CONFIRMATION_REQUIRED`. |
| 3 | POST `/pay/identity/confirm` with `{"session_id":"…","nonce":"…","confirmed":true}` | `identity_confirmation_status = IDENTITY_CONFIRMED`. A false answer returns `IDENTITY_REJECTED` and `authorization_status = AUTHORIZATION_DENIED`, ending the session. |
| 4 | POST `/pay/confirm` with `{"session_id":"…","nonce":"…","pin":"<six digits>"}` only after confirmation | `pin_status, authorization_status, verification_completed_at, transaction_id, reference, amount, merchant_name, balance_after`. Money is decimal text. Repeating a successful confirmation during the same valid session returns its cached receipt. |
| Cancel | POST `/pay/cancel` with `{"session_id":"…"}` before payment | HTTP 204. Session ends. |

**Conditional behaviour — only if Alep approves the face fix.** Step 2 starts facing forward. HTTP 200 with `{"required_pose":"right"}` or `{"required_pose":"left"}` asks for a second frame in the same session. Show the requested turn and repeat identification using the same nonce. Do not ask for confirmation or a PIN yet. A 422 `pose_mismatch` allows another frame. A different person on the second match gives 403 `identity_not_confirmed` and ends the session. This requires a compatible kiosk client before enabling the face fix.

| Response | Interpretation |
|---|---|
| 401 `invalid_kiosk`, `invalid_nonce`, 404 `session_not_found`, 410 `session_expired`, 409 `invalid_session_order`, 422 `invalid_request` | Check setup, expiry, call order and request fields. Use a new session if expired. |
| 200 with only `capture_status` | Retry `NO_FACE`, `MULTIPLE_FACES`, `INVALID_CAPTURE` or `CAMERA_ERROR`. Media errors can also return 413, 415 or 422. |
| 403 `liveness_rejected` or 429 `identify_limit_reached` | Session ends. Default allowance is ten identification frames, including retries. Frame eleven fails. |
| `identity_not_confirmed` | 404 `NO_MATCH`, 409 `AMBIGUOUS_MATCH`, or 503 `MATCH_ERROR`. Do not proceed to payment. |
| 409 `identity_confirmation_required`, 403 `authorization_denied` | Complete the confirmation step or stop on denial. |
| 401 `wrong_pin` with `attempts_left`, 423 `pin_locked` | Three wrong PINs by default end this session. |
| 409 `insufficient_funds`, `account_unavailable`, `kiosk_unavailable` | Charge refused. Inactive kiosk mapping requires migration 006. Suspension usually removes the account from matching and can appear as a PIN refusal if suspended mid-session. Do not disclose account status to an unidentified person. |
| 503 `real_kiosk_unavailable` or timeout | After submitting the PIN the outcome may be unknown. Check the wallet and receipt history before any new charge. The frozen API's “No wallet was charged” text is unsafe for a lost response. |

No debit is requested before identity confirmation and PIN verification. The database can commit before the client receives a response. Do not automatically repeat a payment in a new session.

### 6.3 Human acceptance tests remain open
Use the human tests in `FACE_TEST_SHEET.md`. Test registration, spoof refusal, multiple or missing faces, known and unknown kiosk users, mandatory PIN and no charge on refusal. T7 must check both the new and legacy main-account RPCs. Local SQL tests cover stored evidence only.

The baseline trusts client pose labels. The kiosk compares against front templates. At the default 0.40 threshold, zero qualifying candidates means no match, exactly one confirms and two or more are ambiguous. The configured 0.05 margin is unused in the frozen matcher. This corrects the older test sheet. No accuracy or spoof-resistance guarantee is made.

### 6.4 Storage and consent

The baseline processes frames in memory after multipart parsing. Starlette can spool uploads larger than 1 MiB to temporary disk. The app's 400 KB cap reduces this risk. No raw picture belongs in logs or permanent storage. Encrypted numeric templates are staged in local SQLite, then uploaded to private database storage before local activation. Superseding or expiring a session invalidates it but can leave staged data behind. Explicit cancellation removes open staging. Replacement revokes earlier templates from use and can retain revoked records.

**Consent before capture.** “This university prototype sends camera frames to the SFG face service to identify you at participating kiosks. We use an encrypted numeric face template. It can be stored on the service computer and in the database, including incomplete attempts on the computer. Re-enrolment replaces the active template. Earlier versions may remain stored. We do not keep a permanent camera picture.”

### 6.5 Where the face service runs for the demo (pick: A)
Set `FACE_API_BASE_URL` at build time. Use an approved HTTPS origin. Any demo override must be restricted to approved hosts in a development build and must reject redirects to other origins before sending credentials or frames. A tunnel provider may process traffic. Use test accounts and disclose the route before capture.

| Option | Needs | Risk |
|---|---|---|
| **A. Demo laptop runs `run-sfg` and exposes port 8000 through one stable tunnel** (ngrok free static domain, or a Cloudflare named tunnel) | Laptop with Python 3.13, Node 22, about 300 MB of models; ngrok account; laptop awake and online at 6 PM. **Pick**, because the kiosk page and the key files already live on that laptop | Single point of failure. Fall back to the laptop's hotspot and the same tunnel |
| B. Same laptop, phone on the same Wi-Fi by LAN address | Change the launcher's bind from 127.0.0.1 (frozen code); Android blocks plain HTTP by default | Needs an edit to frozen code. Not recommended |
| C. Cloud container (Render, Railway, Fly, or a Hugging Face Space) | A Dockerfile (none in the repo), CPU torch 2.6, models, the sealing key, secrets set as host secrets | About a day of work, free tiers sleep, face frames pass through a third party. Only if A proves unreliable |

**What the face service needs (names only).** Server env: `SUPABASE_URL`, `SUPABASE_PUBLISHABLE_KEY` (lets it verify the phone's token), `SUPABASE_BACKEND_SECRET` (server-side Supabase access, never on a phone), `CORECV_ROOT`, `APP_ENV`, `CORS_ALLOWED_ORIGINS`. Files: the four pinned model files, fetched by `scripts/fetch_models.py` into `biometric/`; the sealing key file `api/.runtime/biometric-template.key` (created on first run); the kiosk key file `api/.runtime/kiosk.key`. `GET /health` must show `biometric_core.state = loaded`, `identity_verification = configured`, `template_persistence = configured` and `real_kiosk_payment = configured`. Verify the kiosk key is provisioned and open and cancel an authenticated test session. Health alone does not verify credentials or connectivity.
**One service can do both registration and kiosk identification, on one condition.** The kiosk path loads the sealed templates from Supabase and opens them with the same key file. The key file is a local file. A new machine or a deleted `.runtime` folder creates a new key, and every earlier enrolment then stops matching. So register (or re-register) the demo users on the demo laptop, back up the key file outside git, and never delete `.runtime`.

### 6.6 Compatibility and family risk

Use `sfg_complete_face_enrolment()` in MAD clients. Keep the source check in `checks/check_enrolment_calls.sh`. Migration 005 supersedes the earlier main-account revocation proposal. Existing web clients retain the website RPC name and must upload real templates first. Simulator-only clients will fail. Test the previous APK before promising compatibility.

**Open risk.** The existing family development RPCs accept pose labels without verified biometric evidence. They remain available for website compatibility and are outside this app. Do not claim the main-account guard covers family enrolment. Keep [optional migration 010](ENROLMENT_ACCESS.md#optional-website-retirement) on hold until the website is retired and Alep approves it.

## 7. Environment variable names (values never in the repo)
Mobile, `--dart-define`: `SUPABASE_URL`, `SUPABASE_PUBLISHABLE_KEY`, `FACE_API_BASE_URL`. Admin, Vite: `VITE_SUPABASE_URL`, `VITE_SUPABASE_PUBLISHABLE_KEY`. Face service: as in 6.5. Each folder ships an `.env.example` with placeholders only.

## 8. Error cases the builders must handle
Offline on launch (use cache), expired session (back to Login), location permission denied or off (F4 fallback), camera permission denied (F2 and F6 show a settings hint), face service unreachable (6.1), suspended account, empty kiosk list ("No kiosks have coordinates yet"), upload over 2 MiB (resize first), admin not an admin (A1).

## 9. Database changes and approval
Migrations 001–009 require Alep's approval. Use the order, rollback notes, prerequisites and existing-client warnings in `DB_COMPARISON.md`. The face branch is a separate approval. No existing receipt location is inferred and no kiosk is activated automatically.

## 10. Definition of done (per item)
Acceptance test passes on a real Android device or an emulator. `flutter analyze` and `flutter test` (mobile), `npm run build` (admin) pass. No forbidden names (6.6). No secrets. PR approved by someone else. Traceability row updated in `TRACEABILITY.md`.
