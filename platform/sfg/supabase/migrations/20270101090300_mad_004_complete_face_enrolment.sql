-- MAD contract migration 4 of 4: a face-checked replacement for sfg_complete_dev_enrolment.
-- ADDITIVE ONLY: creates one new function. The three dev shortcut functions are NOT touched here.
-- What to do with them is a separate decision (docs/mad/DEV_ENROLMENT_PROPOSAL.md).
-- Not applied to the live project until Aleef approves (docs/mad/CONTRACT.md section 9).
--
-- Why: today /biometric/complete stores the sealed templates but does not move the profile
-- out of 'pending_face' (verified in migration 20260824013625). The only function that does
-- is sfg_complete_dev_enrolment(), which checks no face data at all. This function does the
-- same state change but only if the caller has all three active template poses stored by the
-- trusted face service. A user who never scanned a face cannot pass it.
--
-- Behaviour matches sfg_complete_dev_enrolment for a caller who did scan:
--   pending_face + no PIN yet  -> pending_pin, ENROLMENT_STARTED
--   pending_face + PIN set     -> active,      ENROLMENT_COMPLETED   (face re-enrolment)
--
-- Re-enrolment (PIN already set): sfg_start_face_reenrolment revokes only the legacy
-- public.face_templates, so the old private templates stay active. To make re-enrolment prove a
-- new scan, the newest active template must be newer than the profile row's updated_at, which
-- sfg_start_face_reenrolment stamps when it moves the profile to pending_face. Nothing else
-- updates that row between the start and the end of a re-enrolment.
--
-- The client must treat 'enrolment_not_ready' as success if its profile is already
-- pending_pin or active (a repeated or concurrent call).
--
-- UNDO (run manually):
--   drop function if exists public.sfg_complete_face_enrolment();

create or replace function public.sfg_complete_face_enrolment()
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := (select auth.uid());
  v_poses integer;
  v_generations integer;
  v_newest timestamptz;
  v_pin_hash text;
  v_updated timestamptz;
begin
  if v_user_id is null then
    raise exception 'authentication_required' using errcode = '42501';
  end if;

  select count(distinct t.capture_pose), count(distinct t.generation_id), max(t.created_at)
    into v_poses, v_generations, v_newest
  from private.sfg_biometric_templates t
  where t.citizen_id = v_user_id
    and t.template_status = 'TEMPLATE_ACTIVE'
    and t.capture_pose in ('front', 'right', 'left')
    and t.generation_id is not null;

  -- Three poses, all from one stored generation.
  if v_poses < 3 or v_generations <> 1 then
    raise exception 'face_enrolment_incomplete' using errcode = 'P0001';
  end if;

  select p.pin_hash, p.updated_at into v_pin_hash, v_updated
  from public.profiles p where p.id = v_user_id;
  if v_pin_hash is not null and (v_updated is null or v_newest <= v_updated) then
    raise exception 'face_enrolment_incomplete' using errcode = 'P0001';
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

revoke all on function public.sfg_complete_face_enrolment() from public, anon;
grant execute on function public.sfg_complete_face_enrolment() to authenticated;
