-- Restore the definition from 20260824120000_profile_security_actions.sql. Existing owner and grants survive replacement.
create or replace function public.sfg_complete_dev_enrolment()
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := (select auth.uid());
begin
  if v_user_id is null then
    raise exception 'authentication_required' using errcode = '42501';
  end if;
  update public.profiles
  set enrolment_status = case when pin_hash is null then 'ENROLMENT_STARTED' else 'ENROLMENT_COMPLETED' end,
      profile_state = case when pin_hash is null then 'pending_pin' else 'active' end,
      updated_at = now()
  where id = v_user_id
    and profile_state = 'pending_face'
    and consent_status = 'CONSENT_GRANTED';
  if not found then
    raise exception 'enrolment_not_ready' using errcode = 'P0001';
  end if;
end $$;
