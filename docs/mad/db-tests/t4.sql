\pset pager off
insert into auth.users(id,email) values ('00000000-0000-0000-0000-0000000000d4','u4@x.test'),('00000000-0000-0000-0000-0000000000e5','u5@x.test'),('00000000-0000-0000-0000-0000000000f6','u6@x.test');
insert into public.profiles(id,ic_number,full_name,email,pin_hash,enrolment_status,consent_status,profile_state) values
 ('00000000-0000-0000-0000-0000000000d4','900101017777','No Face','u4@x.test',null,'ENROLMENT_STARTED','CONSENT_GRANTED','pending_face'),
 ('00000000-0000-0000-0000-0000000000e5','900101018888','Two Poses','u5@x.test',null,'ENROLMENT_STARTED','CONSENT_GRANTED','pending_face'),
 ('00000000-0000-0000-0000-0000000000f6','900101019999','Three Poses','u6@x.test',null,'ENROLMENT_STARTED','CONSENT_GRANTED','pending_face');
insert into private.sfg_biometric_templates(citizen_id,encrypted_payload,nonce,compatibility_fingerprint,encryption_version,capture_pose,generation_id)
select u, decode(repeat('ab',600),'hex'), decode(repeat('cd',12),'hex'), '{}'::jsonb, 'sfg-aesgcm-v1', p, case u when '00000000-0000-0000-0000-0000000000e5'::uuid then 'e5e5e5e5-0000-0000-0000-000000000001'::uuid else 'f6f6f6f6-0000-0000-0000-000000000001'::uuid end
from (values ('00000000-0000-0000-0000-0000000000e5'::uuid,'front'),('00000000-0000-0000-0000-0000000000e5','right'),
             ('00000000-0000-0000-0000-0000000000f6','front'),('00000000-0000-0000-0000-0000000000f6','right'),('00000000-0000-0000-0000-0000000000f6','left')) v(u,p);
\set ON_ERROR_STOP 0
set role authenticated;
set request.jwt.claim.sub='00000000-0000-0000-0000-0000000000d4'; select public.sfg_complete_face_enrolment() as no_face_must_fail;
set request.jwt.claim.sub='00000000-0000-0000-0000-0000000000e5'; select public.sfg_complete_face_enrolment() as two_poses_must_fail;
set request.jwt.claim.sub='00000000-0000-0000-0000-0000000000f6'; select public.sfg_complete_face_enrolment() as three_poses_ok;
select public.sfg_complete_face_enrolment() as second_call_must_fail;
reset role; set role anon; select public.sfg_complete_face_enrolment();
reset role;
select full_name, profile_state, enrolment_status from public.profiles where id in ('00000000-0000-0000-0000-0000000000d4','00000000-0000-0000-0000-0000000000e5','00000000-0000-0000-0000-0000000000f6') order by full_name;
