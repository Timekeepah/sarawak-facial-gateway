-- Deliberately run on the 2026 schema. All data is synthetic.
insert into auth.users(id,email) values
 ('00000000-0000-0000-0000-0000000000a1','admin@example.test'),
 ('00000000-0000-0000-0000-0000000000f6','citizen@example.test');
insert into public.profiles(id,ic_number,full_name,email,pin_hash,profile_state,enrolment_status,consent_status)
select id,'900101010001','Test Citizen',email,extensions.crypt('482605',extensions.gen_salt('bf',4)),
       'active','ENROLMENT_COMPLETED','CONSENT_GRANTED'
from auth.users where email='citizen@example.test';
update public.kiosks set is_active=true where id='SFG-KIOSK-001';
set role authenticated;
set request.jwt.claim.sub='00000000-0000-0000-0000-0000000000f6';
select sfg_user_topup_wallet(21.00,'baseline-topup');
select sfg_create_family_member('900101010002','Test Member','Sibling','test-family');
set role service_role;
select sfg_backend_charge_profile_wallet('00000000-0000-0000-0000-0000000000f6',1.00,'SFG-KIOSK-001','baseline-purchase');
