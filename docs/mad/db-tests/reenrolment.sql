\set ON_ERROR_STOP on
\ir assert.sql
\pset pager off
insert into auth.users(id,email) values ('00000000-0000-0000-0000-0000000000a1','admin@x.test'),('00000000-0000-0000-0000-0000000000f6','u6@x.test'),('00000000-0000-0000-0000-0000000000f7','u7@x.test'),('00000000-0000-0000-0000-0000000000f8','u8@x.test');
insert into public.admin_users(user_id) values ('00000000-0000-0000-0000-0000000000a1');
insert into public.kiosks(id,kiosk_name,merchant_name,api_key_hash,is_active) values ('SFG-KIOSK-001','Kiosk UTC','Mart','PROVISION_BEFORE_ACTIVATION',true) on conflict (id) do update set is_active=true;
\echo == K1 kiosk edit keeps active and coordinates when fields omitted (live-like: active, no coords)
set role authenticated; set request.jwt.claim.sub='00000000-0000-0000-0000-0000000000a1';
select pg_temp.refused($q$select public.sfg_admin_upsert_kiosk('SFG-KIOSK-001','Kiosk UTC','Mart','Kuching',null,null,null) as rename_only_must_fail_active_without_coords$q$, '22023', 'coordinates_required_for_active');
select public.sfg_admin_upsert_kiosk('SFG-KIOSK-001','Kiosk UTC','Mart','Kuching',1.55,110.35,null);
select public.sfg_admin_upsert_kiosk('SFG-KIOSK-001','Kiosk UTC renamed','Mart','Kuching',null,null,null);
select pg_temp.check_true((select is_active and latitude=1.55 and longitude=110.35 from sfg_admin_list_kiosks()), 'rename preserves status and location');
select public.sfg_admin_upsert_kiosk('SFG-KIOSK-001','Kiosk UTC renamed','Mart','Kuching',null,null,false);
select pg_temp.check_true((select not is_active from sfg_admin_list_kiosks()), 'explicit deactivation');
reset role;
\echo == K2 api_key_hash untouched after edits
select pg_temp.check_true((select api_key_hash='PROVISION_BEFORE_ACTIVATION' from kiosks), 'kiosk hash preserved');
\echo == R1 re-enrolment needs a NEW scan
insert into public.profiles(id,ic_number,full_name,email,pin_hash,enrolment_status,consent_status,profile_state) values
 ('00000000-0000-0000-0000-0000000000f6','000000005551','Reenrol Stale','u6@x.test','h','ENROLMENT_COMPLETED','CONSENT_GRANTED','active'),
 ('00000000-0000-0000-0000-0000000000f7','000000005552','Mixed Gen','u7@x.test',null,'ENROLMENT_STARTED','CONSENT_GRANTED','pending_face'),
 ('00000000-0000-0000-0000-0000000000f8','000000005553','Reenrol Fresh','u8@x.test','h','ENROLMENT_COMPLETED','CONSENT_GRANTED','active');
insert into private.sfg_biometric_templates(citizen_id,encrypted_payload,nonce,compatibility_fingerprint,encryption_version,capture_pose,generation_id,created_at)
select u, decode(repeat('ab',600),'hex'), decode(repeat('cd',12),'hex'), '{}'::jsonb, 'sfg-aesgcm-v1', p, g, now() - interval '1 hour'
from (values ('00000000-0000-0000-0000-0000000000f6'::uuid,'front','11111111-1111-1111-1111-111111111111'::uuid),('00000000-0000-0000-0000-0000000000f6','right','11111111-1111-1111-1111-111111111111'),('00000000-0000-0000-0000-0000000000f6','left','11111111-1111-1111-1111-111111111111'),
 ('00000000-0000-0000-0000-0000000000f7','front','22222222-2222-2222-2222-222222222222'),('00000000-0000-0000-0000-0000000000f7','right','33333333-3333-3333-3333-333333333333'),('00000000-0000-0000-0000-0000000000f7','left','33333333-3333-3333-3333-333333333333'),
 ('00000000-0000-0000-0000-0000000000f8','front','44444444-4444-4444-4444-444444444444'),('00000000-0000-0000-0000-0000000000f8','right','44444444-4444-4444-4444-444444444444'),('00000000-0000-0000-0000-0000000000f8','left','44444444-4444-4444-4444-444444444444')) v(u,p,g);
-- both re-enrolling users start re-enrolment now (profile -> pending_face, updated_at = now())
set role authenticated;
set request.jwt.claim.sub='00000000-0000-0000-0000-0000000000f6';
select sfg_start_face_reenrolment();
set request.jwt.claim.sub='00000000-0000-0000-0000-0000000000f8';
select sfg_start_face_reenrolment();
reset role;
-- user f8 then scans again: a new generation created after the start replaces the old
update private.sfg_biometric_templates set template_status='TEMPLATE_REVOKED' where citizen_id='00000000-0000-0000-0000-0000000000f8';
insert into private.sfg_biometric_templates(citizen_id,encrypted_payload,nonce,compatibility_fingerprint,encryption_version,capture_pose,generation_id)
select '00000000-0000-0000-0000-0000000000f8', decode(repeat('ab',600),'hex'), decode(repeat('cd',12),'hex'), '{}'::jsonb, 'sfg-aesgcm-v1', p, '55555555-5555-5555-5555-555555555555' from unnest(array['front','right','left']) p;
set role authenticated;
set request.jwt.claim.sub='00000000-0000-0000-0000-0000000000f6';
select pg_temp.refused($q$select public.sfg_complete_face_enrolment() as re_enrol_without_fresh_scan_must_fail$q$, 'P0001', 'face_enrolment_incomplete');
set request.jwt.claim.sub='00000000-0000-0000-0000-0000000000f7';
select pg_temp.refused($q$select public.sfg_complete_face_enrolment() as mixed_generations_must_fail$q$, 'P0001', 'face_enrolment_incomplete');
set request.jwt.claim.sub='00000000-0000-0000-0000-0000000000f8';
select sfg_start_enrolment(); -- retrying consent must not invalidate the new generation
\if :{?retired}
select sfg_complete_face_enrolment();
\else
select sfg_complete_dev_enrolment(); -- website client
\endif
select pg_temp.check_true((select profile_state='active' from profiles), 'replacement completed');
select pg_temp.refused($q$select sfg_complete_face_enrolment()$q$, 'P0001', 'enrolment_not_ready');
reset role;
select full_name, profile_state from public.profiles where ic_number like '90010101555%' order by 1;
