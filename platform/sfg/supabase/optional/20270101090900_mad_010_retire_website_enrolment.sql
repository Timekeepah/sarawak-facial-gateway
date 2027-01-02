-- Separate decision after 009. Keep out of automatic migration discovery.
-- Requires Alep's approval, website retirement and verification of all callers.
-- See docs/mad/ENROLMENT_ACCESS.md for the transaction and preflight.
-- UNDO: run docs/mad/db-tests/undo/restore_website_enrolment.sql

-- One statement so a failed precondition cannot leave partial changes.
do $retire$
begin
  if current_setting('sfg.website_retired', true) is distinct from 'on' then
    raise exception 'website_retirement_not_confirmed';
  end if;
  set local lock_timeout = '5s';
  set local row_security = off;
  if to_regprocedure('public.sfg_complete_face_enrolment()') is null then
    raise exception 'checked_enrolment_required';
  end if;

  -- Never trust an earlier row count. Hold each lock through the drops.
  if to_regclass('public.face_templates') is not null then
    lock table public.face_templates in access exclusive mode;
    if exists (select from public.face_templates) then
      raise exception 'face_templates_not_empty';
    end if;
  end if;
  if to_regclass('public.verification_sessions') is not null then
    lock table public.verification_sessions in access exclusive mode;
    if exists (select from public.verification_sessions) then
      raise exception 'verification_sessions_not_empty';
    end if;
  end if;

  -- Migration 004 timestamps the transition. The private gallery stays intact.
  create or replace function public.sfg_start_face_reenrolment()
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
    set enrolment_status = 'ENROLMENT_STARTED',
        consent_status = 'CONSENT_GRANTED',
        profile_state = 'pending_face',
        updated_at = now()
    where id = v_user_id
      and profile_state = 'active'
      and pin_hash is not null;
    if not found then
      raise exception 'profile_not_ready_for_reenrolment' using errcode = 'P0001';
    end if;
  end $$;

  -- Trusted audit writers still supply the nullable UUID field.
  alter table public.audit_log drop constraint if exists audit_log_session_id_fkey;
  drop function if exists public.sfg_complete_dev_enrolment();
  drop function if exists public.sfg_record_dev_family_capture(uuid,text);
  drop function if exists public.sfg_complete_dev_family_enrolment(uuid);
  drop table if exists public.face_templates, public.verification_sessions;
end
$retire$;
