# Face scan test sheet for Aleef and the group

**Status of every row: NOT YET TESTED.** No real face, photo or screen has been tried against this code. The database rule (T7) passed only on a scratch copy. Nobody may write "passed" in the report until a person has filled in the result column.
No accuracy, false-accept or false-reject figure is claimed or measured. Thresholds are left as coded (SFace match 0.40, ambiguity margin 0.05). Calls and messages are in `CONTRACT.md` section 6.

## Before any test (demo laptop)
1. `run-sfg` is running. `GET /health` shows `biometric_core.state = loaded`, `template_persistence = configured`, `real_kiosk_payment = configured`. If not, stop: the tests below would fail for setup reasons.
2. The phone build's `FACE_API_BASE_URL` (or the hidden Server address field) points at the tunnel. Open `<address>/health` in the phone browser first.
3. Use test accounts only. Good light, one person at a time, phone held at arm's length.

## Tests
| # | Test | Steps | Pass when | Result, who, date |
|---|---|---|---|---|
| T1 | Live person registers in three poses | New account. Accept consent. Record front, turn right, turn left (phone tells you which). Finish | All three accepted, app reaches Set PIN. Supabase shows three active templates for the user | |
| T1b | Head turn is really done (code does **not** check it) | Watch the person during T1 | Person actually turned for right and left. If a tester records three straight-on frames and it still passes, note it as a known limitation | |
| T2a | Printed photo refused | Hold a printed photo of an enrolled person at the camera during a capture | Message "We could not confirm a live face…" (or the uncertain message). Capture not counted | |
| T2b | Phone or laptop screen refused | Show the person's face on a second screen | Same as T2a | |
| T3a | Two faces refused | Two people in the frame | "More than one face found…". Not counted | |
| T3b | No face refused | Point the camera at a wall, or cover it | "No face found…". Not counted | |
| T4 | Right user is found | Enrolled, activated user stands at the kiosk page and scans | Masked name and IC shown, user confirms "Yes, that is me" | |
| T5 | Stranger is not found | A person who never enrolled scans at the kiosk | Not identified (no match or ambiguous). No payment is possible | |
| T6a | PIN asked before any charge | Complete T4, read the balance, go on | PIN prompt appears after identity confirmation, and the balance is unchanged until the PIN succeeds | |
| T6b | Wrong PIN charges nothing | Enter a wrong PIN once or twice | "wrong PIN" with attempts left, balance and transaction list unchanged. Three wrong PINs lock the session | |
| T7 | No face, no activation | Database test, repeat on a Supabase branch after migrations are approved | `sfg_complete_face_enrolment` refuses a user with fewer than three stored poses (`face_enrolment_incomplete`) | Scratch copy only: passed. Live: not run |
| T8 | No picture kept | After T1 look at the face machine's `api/.runtime` folder and the temporary folder | No image files from the captures (frames are 400 KB or less by the app's rule). Only `templates.sqlite3` and the key files | |
| T9 | Face service down | Stop the service, start a capture | "Face service could not be reached…". Nothing saved | |

## If something fails
Write down the exact message and the time. Do not change thresholds or the core code. Tell Aleef. A failure in T2 or T5 is a finding for the report, not something to hide.
