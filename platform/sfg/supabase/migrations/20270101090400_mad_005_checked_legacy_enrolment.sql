-- Approval item: replace the existing sign-up and re-enrolment shortcut.
-- Clients still call the same name after successful hosted capture. No family change.
-- UNDO: run docs/mad/db-tests/undo/sfg_complete_dev_enrolment.sql
-- WARNING: that restores the no-scan shortcut. Never leave it exposed during rollback.

create or replace function public.sfg_complete_dev_enrolment()
returns void
language sql
security invoker
set search_path = ''
as $$
  select public.sfg_complete_face_enrolment()
$$;

revoke all on function public.sfg_complete_dev_enrolment() from public, anon;
grant execute on function public.sfg_complete_dev_enrolment() to authenticated;
