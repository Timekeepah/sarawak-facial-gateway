# SFG face service for the 6 January demo

**For Alep's review only.** The repository still that completed registration on `mad/face-service` cannot complete it here. It still gets `PAD_LIVE` on the front capture. Reusing it for either side fails. Payment now requires two matches and a server-selected turn before revealing a masked profile. This breaks the previous single-frame client flow. Keep the demo local with test data until independent review and a consenting phone trial.

## Proposed decision

Approve a **trial** of the following changes on `mad/face-liveness-fix`. Defer merging until the app implements the second capture and the team verifies usability on target devices.

- Registration checks each requested pose against the image before staging it. Both side templates must also match the front with the existing SFace policy before anything is uploaded. Repeating an accepted pose replaces its slot.
- Payment uses a front capture, then a randomly chosen left or right turn. Both must independently pass the original detector, passive liveness and gallery match for the same subject, in the same session. Only the direction and first matched subject are needed between frames. The identity confirmation and PIN gates remain mandatory.
- Both real face upload endpoints count incoming bytes before handing each chunk to the multipart parser. The entire multipart body is limited to 1,048,576 bytes, including fields and boundaries. Exceeding this returns 413 `invalid_capture`, even without Content-Length. The original 5 MiB setting cannot raise this cap.
- No model, existing threshold, database migration or frozen core change. The API runs the same loaded detector again only on a template-producing frame because the frozen pipeline does not return landmarks. A lock protects shared detector state during both passes. Measure latency on the demo laptop.

### How much can five points prove?

The [API adapter](../../platform/sfg/api/services/biometric_core.py) projects the nose's displacement from the mean of the two eyes and two mouth corners onto the eye line, divided by eye spacing. In an upright, unmirrored photo, negative means the subject's right. This avoids treating uniform resizing, translation or ordinary in-plane roll as a head turn.

For the repository portrait at 280, 360 and 480 pixels wide, JPEG qualities 70, 80, 85, 90, 92, 95 and 100 gave **21 detections spanning −0.002 to +0.030 eye spacings**. The problem JPEG measured +0.012. These are variants of one still. There were zero labelled human turns. The proposed pose bands are new, provisional geometry rules. The centre band is ±0.06, side bands begin at ±0.12, and the gap asks for a retry. No angle or fairness calibration can be inferred from this sample.

A repeated identical frame cannot occupy all three bands. The signal cannot prove depth, continuous motion or freshness. A video on another phone, selected stills, a bent or tilted print, perspective distortion or synthetic frames could still pass. Natural facial asymmetry, lighting, camera mirroring and limited neck movement could cause refusals. A random two-way prompt gives only two possible responses. For stronger assurance, evaluate a short randomized movement sequence with tracking and depth where supported, plus an accessible assisted alternative. Gather consented live and replay results across target devices before choosing a production policy.

## Start here

Use `mad/face-liveness-fix`, based on `mad/face-service` at `8f2f33d`. Rebuild any older image. From the repository root, open PowerShell and enter `cd platform/sfg`. Run the remaining commands there. Use a clean shell with no Supabase variables and no `api/.env` file. The API automatically reads that file. Do not put credentials in the checkout.

### Windows laptop

Use 64-bit Python 3.12 with the Windows Visual C++ runtime. One-time setup for a new environment follows. Skip creation if the project environment is ready.

```powershell
py -3.12 -m venv .venv-main
.\.venv-main\Scripts\python.exe -m pip install -r api/requirements.txt -r api/requirements-biometric.txt
.\.venv-main\Scripts\python.exe biometric/tools/acquire_biometric_models.py
```

The acquisition script checks size and SHA-256, downloads missing or invalid models from pinned sources and verifies before replacement. Require four `VERIFIED` or `ACQUIRED_AND_VERIFIED` lines. On a restricted network, stage the four approved files in the paths below and rerun verification. No OCR installation is needed.

**Start with one command.**

```powershell
.\.venv-main\Scripts\python.exe -m uvicorn api.main:app --host 127.0.0.1 --port 8765 --workers 1 --no-access-log
```

### Container

Use Docker Desktop in Linux container mode on x86-64. Acquire the models as above. The acquisition script only needs Python's standard library. Build once with `docker build -f deploy/Dockerfile -t sfg-face .` from `platform/sfg`. The image copies only the required source, config and dependency lists. Keep the four model binaries outside the image.

On Linux with owner-only model files, build as a non-root user with `docker build --build-arg SFG_UID=$(id -u) -f deploy/Dockerfile -t sfg-face .` so the container can read the bind mount. Use a fresh empty demo volume on the first run and keep the same UID and volume on subsequent runs.

**Start with one command** after stopping the native server.

```powershell
docker run --rm -p 127.0.0.1:8765:8765 --mount "type=bind,src=$PWD/biometric/internal/biometric-core/models,dst=/sfg/biometric/internal/biometric-core/models,readonly" -v mad-face-runtime:/sfg/api/.runtime sfg-face
```

Use Ctrl+C to stop. The named volume retains the local template key and encrypted database. Windows and Docker have separate runtime directories. Switching between them does not transfer the key. Use one worker without reload because sessions, PIN attempts and receipt caching are in process.

### Read health

Open <http://127.0.0.1:8765/health> or run `Invoke-RestMethod http://127.0.0.1:8765/health | ConvertTo-Json -Depth 4` in another PowerShell window. Native Linux and Docker both returned these fields with no Supabase configuration.

```text
status                   ok
biometric_core.state     loaded
biometric_core.adapter   corecv_in_process
yunet / sface / antispoof (inside biometric_core)    loaded / loaded / loaded
biometric_core.compatibility_fingerprint            a18bbbd47a57d14d
identity_verification    unconfigured
template_persistence     unconfigured
real_kiosk_payment       unconfigured
```

`status` only says the API is up. If `biometric_core.state` is `unavailable`, check the model mount, permissions, dependencies and hashes. `models` describes the simulator. Ignore it for this check. Despite the comment in [main.py](../../platform/sfg/api/main.py), [pay.py](../../platform/sfg/api/routers/pay.py) uses the real matcher when the simulation header is absent. Do not send `X-SFG-Simulation` or use `/enrol/face`. The payment route rejects simulation outside test mode.

The commands above start a model-ready API. The three `unconfigured` fields mean the Supabase flow is unavailable. Even three `configured` fields only show that clients were constructed. They do not check upstream access, kiosk authentication, gallery eligibility or decryption. Use the offline rehearsal below to exercise the whole chain without a project.

## Offline rehearsal and evidence

Run from `platform/sfg` with dependencies and models installed. The [tests](../../platform/sfg/api/tests/test_mad_face_service.py) start the real API and intercept only outbound Supabase transport for the still replay checks. They supply an eligible test profile and local wallet. No running service or secrets are needed. Use `.venv-main/bin/python` on Linux.

```powershell
.\.venv-main\Scripts\python.exe -m pytest -q -s api/tests/test_mad_face_service.py -k "repository_still or same_still or temporary or chunked"
.\.venv-main\Scripts\python.exe -m pytest -q api/tests/test_mad_face_service.py --tb=short --show-capture=no
```

The first eight new or revised checks failed on the original API before implementation. A second test pass caught missing pose data and mixed identities. Selected output after the fix follows.

```text
front PAD_LIVE accepted slots 1
right 422 pose_mismatch
left 422 pose_mismatch
complete 422 insufficient_templates uploaded 0
6 passed, 20 deselected, 1 warning in 5.96s

26 passed, 1 warning in 23.15s
```

The rebuilt container with networking disabled also ended with `26 passed, 1 warning in 25.46s`.

The positive registration and payment test **scripts the pose reading** while still exercising the real model pipeline, sealing, gallery, matching and authorization. The payment replay test seeds one eligible gallery entry from a front capture and uses genuine pose readings. No test shows that a real person's turn passes. The Windows startup command was checked via its Linux equivalent. Cloud needed a session CA mounted as a build secret for pip. Windows and Android hardware were unavailable.

| Check | Observed result |
| --- | --- |
| Blank and two faces on both routes | 200 `NO_FACE` and 200 `MULTIPLE_FACES`. No gallery lookup. |
| WebP and WebP declared as JPEG | 415 `invalid_media_type` and 422 `invalid_capture` on both routes. |
| 5,242,881 bytes | 413 `invalid_capture` on both routes. The request limit applies before a chunk can cross the spool boundary. |
| 4000 × 3000 blank JPEG and 5000 × 4001 blank JPEG | 200 `NO_FACE` and 422 `invalid_capture`. The pixel cap is checked after decoding. |
| Upright and EXIF orientation 6 JPEG from the 360-wide repository still | Decoded pixels matched the expected rotation. Face detected, liveness refused, zero staged. Completion 422, payment 403 `liveness_rejected`. |
| 480-wide repository still | Front accepted. Both sides returned 422. Completion refused. The matched payment front returned only a direction, then the repeated still returned 422. Zero profile reads, PIN checks or charges. |
| Scripted positive poses | Counts 1, 1, 2, 3. Both sides matched front. Three sealed templates uploaded. Removing the backend gallery produced `NO_MATCH` despite three local records. |
| Invalid or substituted captures | Indeterminate pose refused. A synthetic nonmatching side blocked upload. A different second payment subject failed the session. |
| Forced expiry | Capture 404 `session_not_found`. Identify 410 `session_expired`. |
| PIN before Yes, then wrong PINs | 409 before Yes. After Yes, 401 twice then 423 `pin_locked`. Zero charge calls and unchanged balance. Correct PIN on the failed session returned 409. The lock is per session. |
| Fresh match, Yes and correct PIN | One local charge for the matched profile. Retrying returned the same receipt with no second charge. |
| Logs, answers and local storage | No image, template or score observed in the inspected INFO logs or API responses. Small round-trip images stayed in memory. Both routes rejected the previous 1,863,269-byte JPEG and a chunked oversized form without temporary-file rollover. |

The test checks response fields, bodies, headers and captured logs against input bytes, encoded images, template payloads, long encoded strings and score-related names. It scans test runtime files for exact image bytes and watches multipart rollover using the underlying file descriptor. It does not cover reverse proxies, device storage, external logs, crash dumps, or every possible encoding. The SQLite store intentionally persists encrypted templates. Expiry prunes the in-memory session without deleting its staged SQLite rows.

### Regression counts

The base was `origin/main_MAD` at `29cf0b3`. The initial API and top-level core run ended with `196 passed, 1 warning in 15.49s`. Counts below include separate read-only checks of the kiosk and web suites to reproduce the earlier total.

| Original suite and command | Before | After |
| --- | ---: | ---: |
| From platform/sfg, `python -m pytest -q api/tests` excluding the new file on rerun | 147 | 147 |
| From platform/sfg, `python -m pytest -q ../../biometric-core/tests` | 49 | 49 |
| From kiosk, `service/.venv/bin/python -m pytest -q tests` | 40 | 40 |
| From platform/sfg/web, `npm test -- --run` | 4 | 4 |
| From kiosk/web, `npm test` | 12 | 12 |
| **Original passes** | **252** | **252** |

To isolate the old API tests add `--ignore=api/tests/test_mad_face_service.py`. The FastAPI warning concerns Starlette TestClient's HTTPX deprecation. The 26 face-service tests give **278 passes overall** with no expected failures.

## What the service needs

[Settings](../../platform/sfg/api/config.py), [startup](../../platform/sfg/api/main.py) and the [registration facade](../../platform/sfg/biometric/src/sfg_registration_core/registration_core.py) determine the effective paths. The [manifest](../../biometric-core/MODEL_MANIFEST.md) supplies hashes and roles. The API loads the vendored package under `platform/sfg/biometric`. Installing only the top-level `biometric-core/models` leaves that package empty. The older `scripts/fetch_models.py` has an empty manifest. Use the acquisition tool above.

| Model under biometric/internal/biometric-core/models | Function | Optional path override |
| --- | --- | --- |
| `face_detection_yunet_2023mar.onnx` | Face count and landmarks | `YUNET_MODEL_PATH` |
| `face_recognition_sface_2021dec.onnx` | Template extraction and comparison | `SFACE_MODEL_PATH` |
| `silent_face/2.7_80x80_MiniFASNetV2.pth` | Passive liveness | `PAD_MODEL_DIR` |
| `silent_face/4_0_0_80x80_MiniFASNetV1SE.pth` | Passive liveness | `PAD_MODEL_DIR` |

Missing overrides use `biometric/config/registration-core.example.json`. Relative overrides resolve from the facade root. `CORECV_ROOT` defaults to that package, which must contain both source trees and the config. A missing package, invalid path, missing or mismatched asset disables the core. Authenticated enrolment start returns 503 `models_unavailable`, and authenticated payment identification returns 503 `real_kiosk_unavailable`. The tests check all three bad path overrides. Use both requirements files because some dependencies are imported before health can start. The manifest records an older Python baseline. The API uses Python 3.11+ `StrEnum`. This run used Python 3.12, OpenCV 4.10.0.84, NumPy 2.2.6 and CPU Torch 2.6.0.

### Identity, persistence and payment

Use only a separately provisioned local test backend. Supply environment variables to the process through private runtime injection. Docker can inherit each by adding `-e NAME` before the image name. Never copy credentials into an image, build argument, document or Flutter binary. Do not use a hosted project for this exercise.

| Name or input | Missing behavior |
| --- | --- |
| `SUPABASE_URL` | All three backend flags unconfigured. Native in-memory tokens can still start capture. A Supabase bearer cannot be verified. The RPC clients require HTTPS or the local port 54321 exception. Container loopback points inside the container. |
| `SUPABASE_PUBLISHABLE_KEY` | No upstream token verifier. A non-native bearer gets 503 `identity_verification_unavailable`. Missing bearer gets 401. |
| `SUPABASE_BACKEND_SECRET` | No trusted generation writer or payment backend. Complete with all poses gets 503 `template_persistence_unavailable`. Identify gets 503 `real_kiosk_unavailable`. A configured but refused generation write gets 503 `template_upload_failed`. |
| `api/.runtime/kiosk.key` and `X-Kiosk-Key` | Without a provisioned matching kiosk credential, payment session creation gets 401 `invalid_kiosk` even with configured health. The test injects an ephemeral key in memory. Keep this credential on a trusted tier, never in the distributed app. |
| `api/.runtime/biometric-template.key` | API generates a local key when absent. A malformed key can prevent startup. Losing it makes existing sealed records unreadable even on the same machine. `BIOMETRIC_TEMPLATE_ENCRYPTION_KEY` is parsed but unused by this flow. |
| `BIOMETRIC_TEMPLATE_DB` | Defaults to `api/.runtime/biometric/templates.sqlite3`. Writable private runtime storage is required. A new DB loses local progress. Payment loads the backend gallery. `DATABASE_URL` does not replace the RPCs. |

Absent `ENROL_REQUIRED_POSITIONS` gives front/right/left. The generation writer requires exactly that set. `ENROL_FRAMES_REQUIRED` does not drive these routes. The defaults are 900 seconds for `ENROL_SESSION_TIMEOUT_SECONDS`, 90 for `SESSION_TIMEOUT_SECONDS`, ten for `MAX_IDENTIFY_FRAMES` and three for `PIN_MAX_ATTEMPTS`. `MAX_UPLOAD_BYTES` defaults to 5 MiB. Leave policy settings unchanged. The API supplies `SFACE_MATCH_THRESHOLD` to matching, overriding the example config's different number. `SFACE_AMBIGUITY_MARGIN`, `PAD_ACCEPT_THRESHOLD` and `PAD_REJECT_THRESHOLD` do not tune this real path. `FACE_ONLY_MODE` cannot remove its PIN requirement. `APP_ENV` defaults to development. CORS governs browsers and cannot fix native Android transport.

The local stand-in handles Auth `/auth/v1/user` and the RPCs `sfg_backend_replace_template_generation`, `sfg_backend_load_identification_gallery`, `sfg_backend_profile_identity`, `sfg_backend_verify_pin` and `sfg_backend_charge_profile_wallet`. A real local stack also needs permissions, a consented profile, PIN, active kiosk and funded main wallet. The [gallery SQL](../../platform/sfg/supabase/migrations/20260824013625_real_kiosk_face_payment.sql) filters for active, completed, consented profiles and current front records. First-time registration must finish [PIN setup and activation](../../platform/sfg/supabase/migrations/20260824122000_sfg_fix_first_time_pin_chain.sql) separately. The API's `/biometric/complete` does not activate that profile. The test starts with an already eligible identity.

## Flutter and phone checklist

1. Set the server address in the Flutter build settings. For a disposable health check, bind native Uvicorn to `0.0.0.0` or publish Docker with `-p 8765:8765`. Use the laptop's Wi-Fi IPv4 from `ipconfig` in `http://<laptop-ip>:8765/health`. Use the same private network, disable client isolation and allow inbound TCP 8765 only from the test device on the private firewall profile. Phone localhost is the phone. Restore loopback binding afterwards.
2. Android needs Internet and camera permissions and a runtime camera grant. Modern Android apps targeting API 28+ block plain HTTP by default. Prefer a trusted HTTPS endpoint with a certificate matching the host. Restrict any cleartext exception to a debug build and a non-sensitive health check. Never transmit faces, bearer tokens, kiosk credentials or PINs over cleartext.
3. Send one upright, unmirrored JPEG per multipart `frame`, declared `image/jpeg`. Start around 960 pixels on the long side and quality 85–90. Normalize rotation once, strip metadata and target an encoded size of **900 KiB or less** before sending. PNG is accepted. Convert HEIC and WebP. The whole request must fit in 1 MiB. The decoded pixel limit is 20,000,000. Client resizing cannot enforce server privacy.
4. With a bearer, POST JSON `{}` to `/biometric/session`. Send `session_id`, `nonce`, `pose` and `frame` to `/biometric/capture` for each requested position. Check liveness and `positions_complete` even on HTTP 200. On 422 `pose_mismatch`, repeat the prompt and recapture. Complete with JSON containing only `session_id` at `/biometric/complete`. Follow `next_step` for PIN and activation.
5. On the trusted payment path send `X-Kiosk-Key` on every call. POST `kiosk_id` (`SFG-KIOSK-001`) and decimal `amount` to `/pay/session`. POST multipart `session_id`, `nonce` and `frame` to `/pay/identify`. Start facing forward. When HTTP 200 contains only `required_pose`, prompt the user to turn to their own indicated side. POST a fresh `frame` to the same endpoint with the same session and nonce. On 422 `pose_mismatch`, repeat the current prompt within the session and frame limits. Both frames count. Only after `MATCH_CONFIRMED` show the masked identity and amount. POST both session fields and Boolean `confirmed` to `/pay/identity/confirm`. Only after Yes send both fields and the six-digit PIN string to `/pay/confirm`. A device-safe way for Flutter to invoke this trusted path still needs agreement.

## Decisions before a live demo

- **Human gate.** After privacy and transport approval, have a consenting tester use the target phone for distinct poses, finish activation, then use a fresh live capture and check the masked identity. Confirm Yes, wrong-PIN zero debit and one test-wallet debit on a fresh successful session. Check receipt retry against the local ledger. Repeat with a second consenting person and a replay control. Do not retain frames. Require an independent review before merging.
