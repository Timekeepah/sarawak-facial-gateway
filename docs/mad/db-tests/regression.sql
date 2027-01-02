\ir assert.sql
\set citizen '00000000-0000-0000-0000-0000000000f6'
\set admin '00000000-0000-0000-0000-0000000000a1'
insert into public.admin_users(user_id) values (:'admin');
select pg_temp.check_true((select avatar_path is null and profile_state='active' from profiles), 'existing profile');
select pg_temp.check_true((select is_active and latitude is null and longitude is null from kiosks), 'existing kiosk');
select pg_temp.check_true((select count(*)=10 and bool_and(
    proconfig @> array['search_path=""'] and prosecdef
    and not has_function_privilege('anon', oid, 'execute')
    and has_function_privilege('authenticated', oid, 'execute'))
  from pg_proc where pronamespace='public'::regnamespace
    and (proname like 'sfg_admin_%' or proname in ('is_admin','sfg_list_kiosks','sfg_complete_face_enrolment'))),
    'definer permissions and search paths');
select pg_temp.check_true((select relrowsecurity from pg_class where oid='public.admin_users'::regclass)
    and not has_table_privilege('authenticated','public.admin_users','select,insert,update,delete,truncate'),
    'admin membership protected');

select pg_temp.check_true((select not has_function_privilege('anon',oid,'execute') and not prosecdef
    and has_function_privilege('authenticated',oid,'execute') and proconfig @> array['search_path=""']
    from pg_proc where oid='public.sfg_complete_dev_enrolment()'::regprocedure), 'website wrapper grants');
select pg_temp.check_true((select count(*)=3 and bool_and(proconfig @> array['search_path=""']
    and not has_function_privilege('authenticated',oid,'execute')
    and not has_function_privilege('anon',oid,'execute'))
    from pg_proc where pronamespace='private'::regnamespace and proname like 'mad_%'), 'trigger helper grants');
select pg_temp.check_true((select not has_function_privilege('authenticated',oid,'execute')
    and not has_function_privilege('anon',oid,'execute') and has_function_privilege('service_role',oid,'execute')
    from pg_proc where oid='public.sfg_backend_charge_profile_wallet(uuid,numeric,text,text)'::regprocedure), 'payment grants');

\echo F8 incomplete coordinates fail even outside the admin form
select pg_temp.refused($q$update kiosks set latitude=1$q$, '23514');
select pg_temp.refused($q$update kiosks set longitude=1$q$, '23514');
update kiosks set latitude=90, longitude=-180;
update kiosks set latitude=null, longitude=null;

\echo F10 one main wallet even with a family wallet
set role authenticated;
set request.jwt.claim.sub=:'citizen';
select pg_temp.check_true((select count(*)=2 from wallets), 'fixture exposes ambiguity');
select pg_temp.check_true((select count(*)=1 and min(balance)=20.00 from wallets where family_member_id is null),
                         'main wallet only');

\echo F4 null and incorrect PIN inputs must leave the original hash valid
select pg_temp.refused($q$select sfg_change_pin(null,'418625','418625')$q$, '42501','wrong_pin');
select pg_temp.refused($q$select sfg_change_pin('482605','418625',null)$q$, '22023','pin_mismatch');
select pg_temp.refused($q$select sfg_change_pin('123450','418625','418625')$q$, '42501','wrong_pin');
select sfg_change_pin('482605','418625','418625');
set role service_role;
select pg_temp.check_true(sfg_backend_verify_pin(:'citizen','418625')->>'accepted'='true', 'valid change');

\echo F3 no reactivation without three poses in one active generation
set role authenticated;
set request.jwt.claim.sub=:'admin';
select sfg_admin_set_profile_state(:'citizen','suspended');
select pg_temp.refused($q$select sfg_admin_set_profile_state('00000000-0000-0000-0000-0000000000f6','active')$q$,
                       'P0001','profile_not_reactivatable');
reset role;
-- Model pre-existing incomplete accounts. No client is permitted to write this table.
update profiles set profile_state='active';
create function pg_temp.test_generation(g uuid) returns jsonb language sql as $$
  select public.sfg_backend_replace_template_generation('00000000-0000-0000-0000-0000000000f6',g,
    jsonb_agg(jsonb_build_object('capture_pose',pose,'encryption_version','sfg-aesgcm-v1',
      'compatibility_fingerprint',jsonb_build_object('fingerprint','fixture'),
      'encrypted_payload',encode(decode(repeat('ab',600),'hex'),'base64'),
      'nonce',encode(decode(repeat('cd',12),'hex'),'base64'))))
  from unnest(array['front','right','left']) pose;
$$;
set role service_role;
select pg_temp.test_generation('11111111-1111-1111-1111-111111111111');
reset role;
update private.sfg_biometric_templates set generation_id=gen_random_uuid() where capture_pose='left';
update profiles set profile_state='suspended';
set role authenticated;
select pg_temp.refused($q$select sfg_admin_set_profile_state('00000000-0000-0000-0000-0000000000f6','active')$q$,
                       'P0001','profile_not_reactivatable');
reset role;
update private.sfg_biometric_templates set generation_id='11111111-1111-1111-1111-111111111111';
update profiles set consent_status='CONSENT_WITHDRAWN';
set role authenticated;
select pg_temp.refused($q$select sfg_admin_set_profile_state('00000000-0000-0000-0000-0000000000f6','active')$q$,
                       'P0001','profile_not_reactivatable');
reset role;
update profiles set consent_status='CONSENT_GRANTED';

\echo F6 suspension blocks writes and the hosted replacement rolls back intact
set role service_role;
select pg_temp.refused($q$select pg_temp.test_generation(gen_random_uuid())$q$, 'P0001','account_unavailable');
select pg_temp.refused($q$select sfg_backend_charge_profile_wallet('00000000-0000-0000-0000-0000000000f6',1,'SFG-KIOSK-001','suspended-pay')$q$,
                       'P0001','account_unavailable');
select pg_temp.check_true(jsonb_array_length(sfg_backend_load_identification_gallery('sfg-aesgcm-v1'))=0, 'suspended gallery');
reset role;
select pg_temp.check_true((select count(*)=3 from private.sfg_biometric_templates
    where generation_id='11111111-1111-1111-1111-111111111111' and template_status='TEMPLATE_ACTIVE'), 'previous generation preserved');
set role authenticated;
set request.jwt.claim.sub=:'citizen';
select pg_temp.refused($q$select sfg_user_topup_wallet(5,'suspended-topup')$q$, 'P0001','enrolment_incomplete');
select pg_temp.check_true((select balance=20 from wallets where family_member_id is null)
  and (select count(*)=2 from transactions), 'suspended reads unchanged');
set request.jwt.claim.sub=:'admin';
select sfg_admin_set_profile_state(:'citizen','active');

\echo F1 consistent inactive kiosk refusal and two exact decimal strings
select sfg_admin_upsert_kiosk('SFG-KIOSK-001','Test','Demo','Original',1.2,110.3,false);
set role service_role;
select pg_temp.refused($q$select sfg_backend_charge_profile_wallet('00000000-0000-0000-0000-0000000000f6',12.50,'SFG-KIOSK-001','wire-payment')$q$,
                       'P0001','kiosk_unavailable');
set role authenticated;
select sfg_admin_upsert_kiosk('SFG-KIOSK-001','Test','Demo','Original',null,null,true);
set role service_role;
select sfg_backend_charge_profile_wallet(:'citizen',12.50,'SFG-KIOSK-001','wire-payment') bill \gset
select pg_temp.check_true(:'bill'::jsonb @> '{"amount":"12.50","balance_after":"7.50"}', 'money strings');
select pg_temp.check_true(sfg_backend_charge_profile_wallet(:'citizen',12.50,'SFG-KIOSK-001','wire-payment')=:'bill'::jsonb,
                         'idempotent receipt');

\echo F9 old receipt stays unknown and new receipt stays at the original kiosk
set role authenticated;
select sfg_admin_upsert_kiosk('SFG-KIOSK-001','Test','Demo','Moved',2.5,111.6,true);
select pg_temp.check_true((select count(*)=3 from sfg_admin_list_transactions()), 'one new charge');
set request.jwt.claim.sub=:'citizen';
select pg_temp.check_true((select merchant_location='Original' and latitude=1.2 and longitude=110.3
  from transactions where idempotency_key='wire-payment'), 'snapshot survived move');
select pg_temp.check_true((select merchant_location is null and latitude is null and longitude is null
  from transactions where idempotency_key='baseline-purchase'), 'historical receipt has no inferred location');
select pg_temp.check_true((select balance=7.50 from wallets where family_member_id is null), 'charged once');
