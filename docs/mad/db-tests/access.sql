\set ON_ERROR_STOP on
\ir assert.sql
\pset pager off
insert into auth.users(id,email) values ('00000000-0000-0000-0000-0000000000a1','admin@x.test'),('00000000-0000-0000-0000-0000000000b2','u1@x.test'),('00000000-0000-0000-0000-0000000000c3','u2@x.test');
insert into public.profiles(id,ic_number,full_name,email,pin_hash,enrolment_status,consent_status,profile_state) values
 ('00000000-0000-0000-0000-0000000000b2','900101015555','User One','u1@x.test','h','ENROLMENT_COMPLETED','CONSENT_GRANTED','active'),
 ('00000000-0000-0000-0000-0000000000c3','900101016666','User Two','u2@x.test',null,'ENROLMENT_STARTED','CONSENT_GRANTED','pending_pin');
insert into public.admin_users(user_id) values ('00000000-0000-0000-0000-0000000000a1');
-- Reuse the existing kiosk seed. The active account needs three synthetic pose rows.
insert into private.sfg_biometric_templates(citizen_id,encrypted_payload,nonce,compatibility_fingerprint,encryption_version,capture_pose,generation_id)
select '00000000-0000-0000-0000-0000000000b2', decode(repeat('ab',600),'hex'), decode(repeat('cd',12),'hex'),
       '{}'::jsonb,'sfg-aesgcm-v1',pose,'11111111-1111-1111-1111-111111111111'
from unnest(array['front','right','left']) pose;

\echo == T1 list_kiosks as user: empty because no coordinates
set role authenticated; set request.jwt.claim.sub='00000000-0000-0000-0000-0000000000b2';
select pg_temp.check_true(not exists(select from sfg_list_kiosks()), 'unlocated kiosk hidden');
\echo == T2 anon cannot call list_kiosks / is_admin
set role anon; select pg_temp.refused($q$select * from public.sfg_list_kiosks()$q$, '42501');
select pg_temp.refused($q$select public.is_admin()$q$, '42501');
reset role;
\echo == T3 non-admin blocked on every admin RPC
set role authenticated; set request.jwt.claim.sub='00000000-0000-0000-0000-0000000000b2';
select pg_temp.check_true(not is_admin(), 'regular user');
select pg_temp.refused($q$select * from public.sfg_admin_dashboard_counts()$q$, '42501', 'admin_required');
select pg_temp.refused($q$select * from public.sfg_admin_list_profiles()$q$, '42501', 'admin_required');
select pg_temp.refused($q$select public.sfg_admin_set_profile_state('00000000-0000-0000-0000-0000000000b2','suspended')$q$, '42501', 'admin_required');
select pg_temp.refused($q$select * from public.sfg_admin_list_kiosks()$q$, '42501', 'admin_required');
select pg_temp.refused($q$select public.sfg_admin_upsert_kiosk('SFG-KIOSK-009','n','m',null,1.0,1.0,true)$q$, '42501', 'admin_required');
select pg_temp.refused($q$select * from public.sfg_admin_list_transactions()$q$, '42501', 'admin_required');
select pg_temp.refused($q$select * from public.sfg_admin_list_audit()$q$, '42501', 'admin_required');
\echo == T4 non-admin cannot read admin_users or kiosks table
select pg_temp.refused($q$select * from public.admin_users$q$, '42501');
select pg_temp.refused($q$select * from public.kiosks$q$, '42501');
reset role;
\echo == T5 admin flow
set role authenticated; set request.jwt.claim.sub='00000000-0000-0000-0000-0000000000a1';
select pg_temp.check_true(is_admin(), 'admin membership');
select * from public.sfg_admin_dashboard_counts();
select pg_temp.check_true((select bool_and(ic_masked ~ '^[*]{8}[0-9]{4}$') from sfg_admin_list_profiles()), 'masked IC');
select public.sfg_admin_upsert_kiosk('SFG-KIOSK-001','Kiosk UTC','Sarawak Mart','Kuching',1.5533,110.3592,true);
select pg_temp.refused($q$select public.sfg_admin_upsert_kiosk('SFG-KIOSK-002','K2','M',null,null,null,true)$q$, '22023', 'coordinates_required_for_active');
select pg_temp.refused($q$select public.sfg_admin_upsert_kiosk('bad id','K2','M',null,1,1,false)$q$, '22023', 'invalid_kiosk_id');
select pg_temp.refused($q$select public.sfg_admin_upsert_kiosk('SFG-KIOSK-003','K3','M',null,95,1,false)$q$, '22023', 'coordinates_out_of_range');
select pg_temp.refused($q$select public.sfg_admin_upsert_kiosk('SFG-KIOSK-004','K4','M',null,1,null,false)$q$, '22023', 'coordinates_incomplete');
select id,is_active,latitude from public.sfg_admin_list_kiosks();
\echo == T6 suspend/reactivate rules
select public.sfg_admin_set_profile_state('00000000-0000-0000-0000-0000000000b2','suspended');
select pg_temp.refused($q$select public.sfg_admin_set_profile_state('00000000-0000-0000-0000-0000000000b2','suspended')$q$, 'P0001', 'profile_not_active');
select pg_temp.refused($q$select public.sfg_admin_set_profile_state('00000000-0000-0000-0000-0000000000c3','suspended')$q$, 'P0001', 'profile_not_active');
select public.sfg_admin_set_profile_state('00000000-0000-0000-0000-0000000000b2','active');
select pg_temp.refused($q$select public.sfg_admin_set_profile_state('00000000-0000-0000-0000-0000000000b2','deleted')$q$, '22023', 'invalid_state');
select pg_temp.refused($q$select public.sfg_admin_set_profile_state('00000000-0000-0000-0000-000000000099','active')$q$, 'P0002', 'profile_not_found');
select audit_event_type, citizen_id is not null as has_citizen, kiosk_id from public.sfg_admin_list_audit();
reset role;
update public.profiles set profile_state='suspended', pin_hash=null where id='00000000-0000-0000-0000-0000000000c3';
set role authenticated; set request.jwt.claim.sub='00000000-0000-0000-0000-0000000000a1';
select pg_temp.refused($q$select public.sfg_admin_set_profile_state('00000000-0000-0000-0000-0000000000c3','active') as reactivate_without_pin_must_fail$q$, 'P0001', 'profile_not_reactivatable');
reset role;
\echo == T7 user now sees kiosk, not the hash
set role authenticated; set request.jwt.claim.sub='00000000-0000-0000-0000-0000000000b2';
select pg_temp.check_true((select count(*)=1 and bool_and(not (to_jsonb(k) ? 'api_key_hash'))
                           from sfg_list_kiosks() k), 'safe kiosk projection');
\echo == T8 column grants: avatar ok, others denied
update public.profiles set avatar_path='00000000-0000-0000-0000-0000000000b2/avatar.jpg' where id='00000000-0000-0000-0000-0000000000b2';
select pg_temp.refused($q$update public.profiles set avatar_path='someoneelse/avatar.jpg' where id='00000000-0000-0000-0000-0000000000b2'$q$, '23514');
select pg_temp.refused($q$update public.profiles set profile_state='active' where id='00000000-0000-0000-0000-0000000000b2'$q$, '42501');
update public.profiles set full_name='User One Edited' where id='00000000-0000-0000-0000-0000000000b2';
select avatar_path from public.profiles;
select pg_temp.refused($q$select pin_hash from public.profiles$q$, '42501');
reset role;
\echo == T9 storage policies
insert into storage.buckets(id,name) values ('other','other') on conflict do nothing;
set role authenticated; set request.jwt.claim.sub='00000000-0000-0000-0000-0000000000b2';
insert into storage.objects(bucket_id,name) values ('avatars','00000000-0000-0000-0000-0000000000b2/avatar.jpg');
select pg_temp.refused($q$insert into storage.objects(bucket_id,name) values ('avatars','00000000-0000-0000-0000-0000000000c3/avatar.jpg')$q$, '42501');
select pg_temp.refused($q$insert into storage.objects(bucket_id,name) values ('avatars','00000000-0000-0000-0000-0000000000b2/evil.jpg')$q$, '42501');
select name from storage.objects where bucket_id='avatars';
reset role;
set role authenticated; set request.jwt.claim.sub='00000000-0000-0000-0000-0000000000c3';
select pg_temp.check_true(not exists (select from storage.objects), 'cross-user read');
update storage.objects set owner=auth.uid();
delete from storage.objects;
update profiles set avatar_path=null where id='00000000-0000-0000-0000-0000000000b2';
select pg_temp.refused($q$insert into storage.objects(bucket_id,name)
  values ('avatars','00000000-0000-0000-0000-0000000000b2/avatar.jpg')
  on conflict(bucket_id,name) do update set owner=auth.uid()$q$, '42501');
select pg_temp.refused($q$insert into public.admin_users(user_id) values(auth.uid())$q$, '42501');
reset role;
set role authenticated; set request.jwt.claim.sub='00000000-0000-0000-0000-0000000000a1';
select pg_temp.check_true((select count(*)=1 from storage.objects), 'admin read');
update storage.objects set owner=auth.uid();
delete from storage.objects;
reset role;
select pg_temp.check_true((select count(*)=1 and bool_and(owner is null) from storage.objects), 'foreign write');
select pg_temp.check_true((select count(avatar_path)=1 from profiles), 'cross-user path change');
set role authenticated;
set request.jwt.claim.sub='00000000-0000-0000-0000-0000000000b2';
insert into storage.objects(bucket_id,name) values('avatars',auth.uid()::text||'/avatar.jpg')
on conflict(bucket_id,name) do update set owner=auth.uid();
select pg_temp.check_true((select owner=auth.uid() from storage.objects), 'owner upsert');
select pg_temp.refused($q$update storage.objects set name='00000000-0000-0000-0000-0000000000c3/avatar.jpg'$q$, '42501');
delete from storage.objects;
reset role;
select pg_temp.check_true(not exists(select from storage.objects), 'owner delete');
