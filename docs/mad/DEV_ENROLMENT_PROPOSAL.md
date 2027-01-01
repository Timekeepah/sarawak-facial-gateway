# Proposal: the three shortcut functions (for Aleef to decide, nothing carried out)

**Functions.** `sfg_complete_dev_enrolment`, `sfg_complete_dev_family_enrolment`, `sfg_record_dev_family_capture`.
**Problem.** Live, any signed-in user can execute them (`authenticated` and `service_role` can, `anon` cannot). `sfg_complete_dev_enrolment` moves `pending_face` to `pending_pin` without checking that a face was scanned. Live evidence: 3 of 9 active profiles have no face template. With these functions reachable, "the face scan must work" is not enforced by the database.
**A second finding that changes the advice.** The real registration path (`/biometric/complete` on the face service) stores the templates but does not advance `profile_state`. Only the dev function does that today. The repo's web app calls it right after `/biometric/complete`. So revoking it now would stop the web app and any old APK from finishing registration. The new `sfg_complete_face_enrolment` (migration `mad_004`) is the face-checked replacement. The Flutter app uses it.

| Option | What it does | Cost and risk |
|---|---|---|
| **1. Revoke after the demo is proven (pick)** | Apply `mad_004`. Build the app on the new function. Once the demo backend is proven on a real device, revoke `execute` on the three from `authenticated` (draft SQL below) | Web app and `SFG-app-v2.apk` can no longer finish registration. Acceptable if the hand-in uses only the new app. The family functions stay unused because the new app has no family feature |
| 2. Revoke now | Same revoke, today | Breaks registration for the existing web app and v2 at once, before the replacement is proven. Not advised this close to a demo |
| 3. Leave as is, document | Nothing changes live | The brief's "face scan must work" can be bypassed by any signed-in user. Weakest. The report would have to say so |

**Side decision: existing rows.** Three active profiles have no face template, and seven are `pending_face`. Suggested handling, not done: leave them, and have demo users re-enrol on the demo laptop anyway (the sealing key lives on that machine, see contract 6.5).

**Draft SQL, not in the migrations folder, not run. Needs Aleef's yes.**
```sql
-- Revoke (after the demo is proven)
revoke execute on function public.sfg_complete_dev_enrolment()            from authenticated;
revoke execute on function public.sfg_complete_dev_family_enrolment(uuid) from authenticated;
revoke execute on function public.sfg_record_dev_family_capture(uuid, text) from authenticated;
-- UNDO
-- grant execute on the same three functions to authenticated;
```
The argument lists were read from live on 1 Jan 2027 (`pg_get_function_identity_arguments`): `()`, `(p_family_member_id uuid)`, `(p_family_member_id uuid, p_pose text)`. Recheck them just before running.

**What the build does meanwhile.** The contract (6.6) forbids the three names, `/enrol/` and `X-SFG-Simulation` in `mobile/` and `admin/`, and `checks/check_no_dev_shortcuts.sh` enforces it before every merge.
