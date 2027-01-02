-- Record the start once. A consent retry while pending must not restart the clock.
-- Existing clients continue to use sfg_start_face_reenrolment().
-- UNDO (after later migrations):
--   drop function if exists public.sfg_complete_face_enrolment();
--   drop trigger if exists mad_mark_reenrolment on public.profiles;
--   drop function if exists private.mad_mark_reenrolment();
--   alter table public.profiles drop column if exists face_reenrolment_started_at;

set local lock_timeout = '5s';
alter table public.profiles add column if not exists face_reenrolment_started_at timestamptz;

create or replace function private.mad_mark_reenrolment()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  -- Also preserve the start of a replacement already pending at rollout.
  new.face_reenrolment_started_at := case when old.profile_state = 'pending_face'
    then old.updated_at else now() end;
  return new;
end $$;
revoke all on function private.mad_mark_reenrolment() from public, anon, authenticated, service_role;

drop trigger if exists mad_mark_reenrolment on public.profiles;
create trigger mad_mark_reenrolment before update on public.profiles
for each row when (new.profile_state = 'pending_face' and new.face_reenrolment_started_at is null
                   and new.pin_hash is not null)
execute function private.mad_mark_reenrolment();

create or replace function public.sfg_complete_face_enrolment()
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := (select auth.uid());
  v_profile public.profiles%rowtype;
  v_started timestamptz;
begin
  if v_user_id is null then
    raise exception 'authentication_required' using errcode = '42501';
  end if;

  -- Check state before freshness so both completed paths give the same retry answer.
  select * into v_profile from public.profiles where id = v_user_id for update;
  if not found or v_profile.profile_state <> 'pending_face'
     or v_profile.consent_status <> 'CONSENT_GRANTED' then
    raise exception 'enrolment_not_ready' using errcode = 'P0001';
  end if;

  if v_profile.pin_hash is not null then
    -- A replacement already underway at rollout predates the marker.
    v_started := coalesce(v_profile.face_reenrolment_started_at, v_profile.updated_at);
  end if;
  if not exists (
    select 1 from private.sfg_biometric_templates t
    where t.citizen_id = v_user_id and t.template_status = 'TEMPLATE_ACTIVE'
      and t.capture_pose in ('front', 'right', 'left') and t.generation_id is not null
      and (v_profile.pin_hash is null or t.created_at > v_started)
    group by t.generation_id
    having count(distinct t.capture_pose) = 3
  ) then
    raise exception 'face_enrolment_incomplete' using errcode = 'P0001';
  end if;

  update public.profiles
  set enrolment_status = case when pin_hash is null then 'ENROLMENT_STARTED' else 'ENROLMENT_COMPLETED' end,
      profile_state = case when pin_hash is null then 'pending_pin' else 'active' end,
      face_reenrolment_started_at = null,
      updated_at = now()
  where id = v_user_id;
end $$;

revoke all on function public.sfg_complete_face_enrolment() from public, anon;
grant execute on function public.sfg_complete_face_enrolment() to authenticated;
