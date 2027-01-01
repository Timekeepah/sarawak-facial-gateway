\pset pager off
\set ON_ERROR_STOP 0
insert into auth.users(id,email) values ('00000000-0000-0000-0000-0000000000a1','admin@x.test'),('00000000-0000-0000-0000-0000000000f6','u6@x.test'),('00000000-0000-0000-0000-0000000000f7','u7@x.test'),('00000000-0000-0000-0000-0000000000f8','u8@x.test');
insert into public.admin_users(user_id) values ('00000000-0000-0000-0000-0000000000a1');
insert into public.kiosks(id,kiosk_name,merchant_name,api_key_hash,is_active) values ('SFG-KIOSK-001','Kiosk UTC','Mart','PROVISION_BEFORE_ACTIVATION',true) on conflict (id) do update set is_active=true;
\echo == K1 kiosk edit keeps active and coordinates when fields omitted (live-like: active, no coords)
set role authenticated; set request.jwt.claim.sub='00000000-0000-0000-0000-0000000000a1';
select public.sfg_admin_upsert_kiosk('SFG-KIOSK-001','Kiosk UTC','Mart','Kuching',null,null,null) as rename_only_must_fail_active_without_coords;
select public.sfg_admin_upsert_kiosk('SFG-KIOSK-001','Kiosk UTC','Mart','Kuching',1.55,110.35,null);
select public.sfg_admin_upsert_kiosk('SFG-KIOSK-001','Kiosk UTC renamed','Mart','Kuching',null,null,null);
select id,kiosk_name,latitude,longitude,is_active from public.sfg_admin_list_kiosks();
select public.sfg_admin_upsert_kiosk('SFG-KIOSK-001','Kiosk UTC renamed','Mart','Kuching',null,null,false);
select id,is_active from public.sfg_admin_list_kiosks();
reset role;
\echo == K2 api_key_hash untouched after edits
select api_key_hash from public.kiosks;
\echo == R1 re-enrolment needs a NEW scan
insert into public.profiles(id,ic_number,full_name,email,pin_hash,enrolment_status,consent_status,profile_state) values
 ('00000000-0000-0000-0000-0000000000f6','900101015551','Reenrol Old','u6@x.test','h','ENROLMENT_COMPLETED','CONSENT_GRANTED','active'),
 ('00000000-0000-0000-0000-0000000000f7','900101015552','Mixed Gen','u7@x.test',null,'ENROLMENT_STARTED','CONSENT_GRANTED','pending_face'),
 ('00000000-0000-0000-0000-0000000000f8','900101015553','Reenrol New','u8@x.test','h','ENROLMENT_COMPLETED','CONSENT_GRANTED','active');
insert into private.sfg_biometric_templates(citizen_id,encrypted_payload,nonce,compatibility_fingerprint,encryption_version,capture_pose,generation_id,created_at)
select u, decode(repeat('ab',600),'hex'), decode(repeat('cd',12),'hex'), '{}'::jsonb, 'sfg-aesgcm-v1', p, g, now() - interval '1 hour'
from (values ('00000000-0000-0000-0000-0000000000f6'::uuid,'front','11111111-1111-1111-1111-111111111111'::uuid),('00000000-0000-0000-0000-0000000000f6','right','11111111-1111-1111-1111-111111111111'),('00000000-0000-0000-0000-0000000000f6','left','11111111-1111-1111-1111-111111111111'),
 ('00000000-0000-0000-0000-0000000000f7','front','22222222-2222-2222-2222-222222222222'),('00000000-0000-0000-0000-0000000000f7','right','33333333-3333-3333-3333-333333333333'),('00000000-0000-0000-0000-0000000000f7','left','33333333-3333-3333-3333-333333333333'),
 ('00000000-0000-0000-0000-0000000000f8','front','44444444-4444-4444-4444-444444444444'),('00000000-0000-0000-0000-0000000000f8','right','44444444-4444-4444-4444-444444444444'),('00000000-0000-0000-0000-0000000000f8','left','44444444-4444-4444-4444-444444444444')) v(u,p,g);
-- both re-enrolling users start re-enrolment now (profile -> pending_face, updated_at = now())
update public.profiles set profile_state='pending_face', updated_at=now() where id in ('00000000-0000-0000-0000-0000000000f6','00000000-0000-0000-0000-0000000000f8');
-- user f8 then scans again: a new generation created after the start replaces the old
update private.sfg_biometric_templates set template_status='TEMPLATE_REVOKED' where citizen_id='00000000-0000-0000-0000-0000000000f8';
insert into private.sfg_biometric_templates(citizen_id,encrypted_payload,nonce,compatibility_fingerprint,encryption_version,capture_pose,generation_id)
select '00000000-0000-0000-0000-0000000000f8', decode(repeat('ab',600),'hex'), decode(repeat('cd',12),'hex'), '{}'::jsonb, 'sfg-aesgcm-v1', p, '55555555-5555-5555-5555-555555555555' from unnest(array['front','right','left']) p;
set role authenticated;
set request.jwt.claim.sub='00000000-0000-0000-0000-0000000000f6'; select public.sfg_complete_face_enrolment() as re_enrol_without_new_scan_must_fail;
set request.jwt.claim.sub='00000000-0000-0000-0000-0000000000f7'; select public.sfg_complete_face_enrolment() as mixed_generations_must_fail;
set request.jwt.claim.sub='00000000-0000-0000-0000-0000000000f8'; select public.sfg_complete_face_enrolment() as re_enrol_with_new_scan_ok;
reset role;
select full_name, profile_state from public.profiles where ic_number like '90010101555%' order by 1;
