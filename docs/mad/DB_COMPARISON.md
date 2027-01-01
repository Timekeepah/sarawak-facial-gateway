# Database comparison: contract against live and against the new migrations

Checked 1 Jan 2027 with `checks/verify_contract_objects.sql` (read only). Live project `oxpvsblgjrvfbrbaluxp`. Scratch copy = the 16 existing migrations, then the four MAD migrations, on a local Postgres 16 with stand-in Supabase roles and storage tables (not a real Supabase).

**Result.** 49 objects are named in the contract. 33 already exist live. 16 do not, and all 16 are created by the new migrations. On the scratch copy all 49 are present. Nothing has been applied to live.

| Object named in the contract | Live today | Created by |
|---|---|---|
| `profiles` columns `id, ic_number, full_name, email, enrolment_status, consent_status, profile_state, created_at, updated_at` | exists | existing |
| `profiles.avatar_path` | **missing** | `mad_002` |
| `wallets(id, balance, currency)`, `transactions(id, type, status, amount, balance_after, merchant_name, kiosk_id, auth_method, reference, created_at)` | exist | existing |
| `kiosks(id, kiosk_name, merchant_name, merchant_location, is_active)` | exist | existing |
| `kiosks.latitude`, `kiosks.longitude` | **missing** | `mad_001` |
| `admin_users(user_id, created_at)` | **missing** | `mad_003` |
| `sfg_start_enrolment`, `sfg_set_registration_pin`, `sfg_activate_profile`, `sfg_change_pin`, `sfg_start_face_reenrolment`, `sfg_user_topup_wallet` | exist | existing |
| `sfg_list_kiosks` | **missing** | `mad_001` |
| `sfg_complete_face_enrolment` | **missing** | `mad_004` |
| `is_admin`, `sfg_admin_dashboard_counts`, `sfg_admin_list_profiles`, `sfg_admin_set_profile_state`, `sfg_admin_list_kiosks`, `sfg_admin_upsert_kiosk`, `sfg_admin_list_transactions`, `sfg_admin_list_audit` | **missing** | `mad_003` |
| Storage bucket `avatars` and its policies | **missing** (live has no buckets) | `mad_002` (policies for admin read in `mad_003`) |

Not checked by this query: the edge function `register-citizen` (named in the contract, taken from the repo, not re-read live), and the face-service endpoints (code only, see section 6 of the contract).

## Where live and the repo differ (live wins)
- The repo seed marks `SFG-KIOSK-001` inactive. Live has it **active**, with no coordinates. The migrations leave it as it is.
- Live `authenticated` can read `profiles.ic_number`. Repo migration 003 does not grant that. It is not changed here. Admin lists mask the IC.
- Row counts have grown since the 17 Dec review: 18 profiles (9 active, 2 pending_pin, 7 pending_face), 25 transactions, 23 wallets, 5 family members, 1 kiosk.
- Of the 9 active profiles, 3 have no active face template. Of the 7 in `pending_face`, none has one. Six active and two pending_pin profiles have all three poses. Those three active profiles were activated through the shortcut functions.

## What each migration would change live
| File | Changes | Existing data touched |
|---|---|---|
| `mad_001` | 2 nullable columns and a check on `kiosks`; new function `sfg_list_kiosks` | none (existing kiosk row keeps null coordinates) |
| `mad_002` | nullable column and check on `profiles`; column grants for `avatar_path`; private bucket `avatars`; 4 storage policies | none (all `avatar_path` null) |
| `mad_003` | table `admin_users` (no access for app roles); `is_admin`; 7 admin functions; 1 storage policy | none. Nobody is an admin until Aleef inserts a row |
| `mad_004` | new function `sfg_complete_face_enrolment` | none |

Untested on real Supabase: creating the storage policies (a refusal would roll back `mad_002` whole, leaving nothing half-done). Test on a Supabase branch or in the dashboard SQL editor first.
