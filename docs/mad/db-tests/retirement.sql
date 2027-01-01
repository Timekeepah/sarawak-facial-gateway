\ir assert.sql
select pg_temp.check_true(
  to_regclass('public.face_templates') is null and
  to_regclass('public.verification_sessions') is null and
  to_regprocedure('public.sfg_complete_dev_enrolment()') is null and
  to_regprocedure('public.sfg_complete_dev_family_enrolment(uuid)') is null and
  to_regprocedure('public.sfg_record_dev_family_capture(uuid,text)') is null,
  'two empty tables and three website calls removed');
select pg_temp.check_true((select prosecdef and proconfig @> array['search_path=""']
  and has_function_privilege('authenticated',oid,'execute')
  and not has_function_privilege('anon',oid,'execute')
  from pg_proc where oid='public.sfg_start_face_reenrolment()'::regprocedure),
  'replacement access preserved');
set role service_role;
select sfg_backend_record_audit(gen_random_uuid(), null, null);
reset role;
select pg_temp.check_true(exists (select from public.audit_log
  where session_id is null and audit_event_type='SERVICE_ACCESS_DECISION'), 'audit writer');
