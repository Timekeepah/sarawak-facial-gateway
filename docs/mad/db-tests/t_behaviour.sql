\set ON_ERROR_STOP 0
\pset pager off
insert into auth.users(id,email) values ('00000000-0000-0000-0000-0000000000a1','admin@x.test'),('00000000-0000-0000-0000-0000000000b2','u1@x.test'),('00000000-0000-0000-0000-0000000000c3','u2@x.test');
insert into public.profiles(id,ic_number,full_name,email,pin_hash,enrolment_status,consent_status,profile_state) values
 ('00000000-0000-0000-0000-0000000000b2','900101015555','User One','u1@x.test','h','ENROLMENT_COMPLETED','CONSENT_GRANTED','active'),
 ('00000000-0000-0000-0000-0000000000c3','900101016666','User Two','u2@x.test',null,'ENROLMENT_STARTED','CONSENT_GRANTED','pending_pin');
insert into public.admin_users(user_id) values ('00000000-0000-0000-0000-0000000000a1');
insert into public.kiosks(id,kiosk_name,merchant_name,api_key_hash) values ('SFG-KIOSK-001','Kiosk UTC','Mart','PROVISION_BEFORE_ACTIVATION');

\echo == T1 list_kiosks as user: empty because no coordinates
set role authenticated; set request.jwt.claim.sub='00000000-0000-0000-0000-0000000000b2';
select count(*) as kiosks_visible_no_coords from public.sfg_list_kiosks();
\echo == T2 anon cannot call list_kiosks / is_admin
reset role; set role anon; select * from public.sfg_list_kiosks();
select public.is_admin();
reset role;
\echo == T3 non-admin blocked on every admin RPC
set role authenticated; set request.jwt.claim.sub='00000000-0000-0000-0000-0000000000b2';
select public.is_admin() as non_admin;
select * from public.sfg_admin_dashboard_counts();
select * from public.sfg_admin_list_profiles();
select public.sfg_admin_set_profile_state('00000000-0000-0000-0000-0000000000b2','suspended');
select * from public.sfg_admin_list_kiosks();
select public.sfg_admin_upsert_kiosk('SFG-KIOSK-009','n','m',null,1.0,1.0,true);
select * from public.sfg_admin_list_transactions();
select * from public.sfg_admin_list_audit();
\echo == T4 non-admin cannot read admin_users or kiosks table
select * from public.admin_users;
select * from public.kiosks;
reset role;
\echo == T5 admin flow
set role authenticated; set request.jwt.claim.sub='00000000-0000-0000-0000-0000000000a1';
select public.is_admin() as admin;
select * from public.sfg_admin_dashboard_counts();
select id, ic_masked, profile_state from public.sfg_admin_list_profiles();
select public.sfg_admin_upsert_kiosk('SFG-KIOSK-001','Kiosk UTC','Sarawak Mart','Kuching',1.5533,110.3592,true);
select public.sfg_admin_upsert_kiosk('SFG-KIOSK-002','K2','M',null,null,null,true);
select public.sfg_admin_upsert_kiosk('bad id','K2','M',null,1,1,false);
select public.sfg_admin_upsert_kiosk('SFG-KIOSK-003','K3','M',null,95,1,false);
select public.sfg_admin_upsert_kiosk('SFG-KIOSK-004','K4','M',null,1,null,false);
select id,is_active,latitude from public.sfg_admin_list_kiosks();
\echo == T6 suspend/reactivate rules
select public.sfg_admin_set_profile_state('00000000-0000-0000-0000-0000000000b2','suspended');
select public.sfg_admin_set_profile_state('00000000-0000-0000-0000-0000000000b2','suspended');
select public.sfg_admin_set_profile_state('00000000-0000-0000-0000-0000000000c3','suspended');
select public.sfg_admin_set_profile_state('00000000-0000-0000-0000-0000000000b2','active');
select public.sfg_admin_set_profile_state('00000000-0000-0000-0000-0000000000b2','deleted');
select public.sfg_admin_set_profile_state('00000000-0000-0000-0000-000000000099','active');
select audit_event_type, citizen_id is not null as has_citizen, kiosk_id from public.sfg_admin_list_audit();
reset role;
update public.profiles set profile_state='suspended', pin_hash=null where id='00000000-0000-0000-0000-0000000000c3';
set role authenticated; set request.jwt.claim.sub='00000000-0000-0000-0000-0000000000a1';
select public.sfg_admin_set_profile_state('00000000-0000-0000-0000-0000000000c3','active') as reactivate_without_pin_must_fail;
reset role;
\echo == T7 user now sees kiosk, not the hash
set role authenticated; set request.jwt.claim.sub='00000000-0000-0000-0000-0000000000b2';
select * from public.sfg_list_kiosks();
\echo == T8 column grants: avatar ok, others denied
update public.profiles set avatar_path='00000000-0000-0000-0000-0000000000b2/avatar.jpg' where id='00000000-0000-0000-0000-0000000000b2';
update public.profiles set avatar_path='someoneelse/avatar.jpg' where id='00000000-0000-0000-0000-0000000000b2';
update public.profiles set profile_state='active' where id='00000000-0000-0000-0000-0000000000b2';
update public.profiles set full_name='User One Edited' where id='00000000-0000-0000-0000-0000000000b2';
select avatar_path from public.profiles;
select pin_hash from public.profiles;
reset role;
\echo == T9 storage policies
insert into storage.buckets(id,name) values ('other','other') on conflict do nothing;
set role authenticated; set request.jwt.claim.sub='00000000-0000-0000-0000-0000000000b2';
insert into storage.objects(bucket_id,name) values ('avatars','00000000-0000-0000-0000-0000000000b2/avatar.jpg');
insert into storage.objects(bucket_id,name) values ('avatars','00000000-0000-0000-0000-0000000000c3/avatar.jpg');
insert into storage.objects(bucket_id,name) values ('avatars','00000000-0000-0000-0000-0000000000b2/evil.jpg');
select name from storage.objects where bucket_id='avatars';
reset role;
set role authenticated; set request.jwt.claim.sub='00000000-0000-0000-0000-0000000000c3';
select count(*) as other_user_sees from storage.objects where bucket_id='avatars';
reset role;
set role authenticated; set request.jwt.claim.sub='00000000-0000-0000-0000-0000000000a1';
select count(*) as admin_sees from storage.objects where bucket_id='avatars';
reset role;
\echo == T10 existing profile rows unchanged by migrations (avatar null default)
select count(*) filter (where avatar_path is null) from public.profiles;
