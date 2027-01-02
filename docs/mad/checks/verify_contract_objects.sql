-- Read-only. Lists every table, column and function named in docs/mad/CONTRACT.md
-- and says whether it exists in the database it is run against.
-- Run it on live (expect "new" items to be false until Aleef approves the migrations)
-- and again on a scratch copy after the four MAD migrations (expect all true).
with wanted_cols(tbl, col) as (values
 ('profiles','id'),('profiles','ic_number'),('profiles','full_name'),('profiles','email'),
 ('profiles','enrolment_status'),('profiles','consent_status'),('profiles','profile_state'),
 ('profiles','avatar_path'),('profiles','created_at'),('profiles','updated_at'),
 ('wallets','id'),('wallets','balance'),('wallets','currency'),
 ('transactions','id'),('transactions','type'),('transactions','status'),('transactions','amount'),
 ('transactions','balance_after'),('transactions','merchant_name'),('transactions','kiosk_id'),
 ('transactions','auth_method'),('transactions','reference'),('transactions','created_at'),
 ('kiosks','id'),('kiosks','kiosk_name'),('kiosks','merchant_name'),('kiosks','merchant_location'),
 ('kiosks','is_active'),('kiosks','latitude'),('kiosks','longitude'),
 ('admin_users','user_id'),('admin_users','created_at')),
wanted_fn(fn) as (values
 ('sfg_start_enrolment'),('sfg_complete_face_enrolment'),('sfg_set_registration_pin'),
 ('sfg_activate_profile'),('sfg_change_pin'),('sfg_start_face_reenrolment'),
 ('sfg_user_topup_wallet'),('sfg_list_kiosks'),('is_admin'),
 ('sfg_admin_dashboard_counts'),('sfg_admin_list_profiles'),('sfg_admin_set_profile_state'),
 ('sfg_admin_list_kiosks'),('sfg_admin_upsert_kiosk'),('sfg_admin_list_transactions'),
 ('sfg_admin_list_audit'))
select 'column' as kind, tbl||'.'||col as object,
       exists (select 1 from information_schema.columns c
               where c.table_schema='public' and c.table_name=tbl and c.column_name=col) as present
from wanted_cols
union all
select 'function', fn,
       exists (select 1 from pg_proc p where p.pronamespace='public'::regnamespace and p.proname=fn)
from wanted_fn
union all
select 'bucket', 'avatars', exists (select 1 from storage.buckets where id='avatars')
order by 1,2;
