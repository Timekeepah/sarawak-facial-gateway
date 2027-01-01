-- Reverse 010 once, in a single transaction with writes paused.
-- Reopens the website family calls. The main account keeps the 005 guard.
set local lock_timeout = '5s';
create table public.face_templates (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  family_member_id uuid,
  embedding extensions.vector(128) not null,
  capture_pose text not null check (capture_pose in ('front','right','left')),
  model_version text not null default 'sface_2021dec',
  quality_score real check (quality_score is null or quality_score between 0 and 1),
  template_status text not null default 'TEMPLATE_ACTIVE'
    check (template_status in ('TEMPLATE_ACTIVE','TEMPLATE_REVOKED')),
  created_at timestamptz not null default now(),
  constraint template_family_owner foreign key (user_id, family_member_id)
    references public.family_members(user_id, id) on delete cascade
);
create index face_templates_embedding_idx on public.face_templates using hnsw (embedding extensions.vector_cosine_ops);
create index face_templates_user_idx on public.face_templates(user_id);
create index face_templates_family_idx on public.face_templates(family_member_id) where family_member_id is not null;
create index face_templates_active_idx on public.face_templates(user_id, family_member_id)
  where template_status = 'TEMPLATE_ACTIVE';

create table public.verification_sessions (
  session_id uuid primary key default gen_random_uuid(),
  correlation_id uuid not null unique default gen_random_uuid(),
  nonce text not null unique,
  kiosk_id text references public.kiosks(id) on delete set null,
  purpose text not null check (purpose in ('enrol','family_enrol','pay')),
  amount numeric(12,2),
  status text not null default 'open' check (status in ('open','matched','consumed','expired','failed')),
  capture_status text check (capture_status in ('CAPTURE_READY','NO_FACE','MULTIPLE_FACES','INVALID_CAPTURE','CAMERA_ERROR')),
  liveness_status text check (liveness_status in ('PAD_LIVE','PAD_REJECT','PAD_UNCERTAIN','PAD_ERROR')),
  match_status text check (match_status in ('MATCH_CONFIRMED','NO_MATCH','AMBIGUOUS_MATCH','MATCH_ERROR')),
  identity_confirmation_status text check (identity_confirmation_status in ('IDENTITY_CONFIRMATION_REQUIRED','IDENTITY_CONFIRMED','IDENTITY_REJECTED')),
  pin_status text check (pin_status in ('PIN_ACCEPTED','PIN_REJECTED','PIN_LOCKED')),
  authorization_status text check (authorization_status in ('AUTHORIZATION_GRANTED','AUTHORIZATION_DENIED')),
  service_access_status text check (service_access_status in ('SERVICE_ACCESS_GRANTED','SERVICE_ACCESS_DENIED')),
  matched_user uuid references public.profiles(id) on delete set null,
  matched_family_member uuid,
  pin_attempts smallint not null default 0 check (pin_attempts >= 0),
  verification_completed_at timestamptz,
  created_at timestamptz not null default now(),
  expires_at timestamptz not null default (now() + interval '90 seconds'),
  constraint session_family_owner foreign key (matched_user, matched_family_member)
    references public.family_members(user_id, id) on delete set null,
  constraint payment_does_not_emit_service_access check (purpose <> 'pay' or service_access_status is null),
  constraint authorization_requires_pin check (authorization_status <> 'AUTHORIZATION_GRANTED' or pin_status = 'PIN_ACCEPTED'),
  constraint access_requires_authorization check (service_access_status <> 'SERVICE_ACCESS_GRANTED' or authorization_status = 'AUTHORIZATION_GRANTED')
);
create index verification_sessions_expiry_idx on public.verification_sessions(expires_at)
  where status in ('open','matched');
create index verification_sessions_kiosk_idx on public.verification_sessions(kiosk_id, created_at desc);

create index verification_sessions_matched_owner_idx
  on public.verification_sessions(matched_user, matched_family_member)
  where matched_user is not null;
alter table public.face_templates enable row level security;
alter table public.verification_sessions enable row level security;
revoke all on public.face_templates from anon, authenticated;
revoke all on public.verification_sessions from anon, authenticated;

-- Validation aborts the transaction if any audit link cannot be restored.
alter table public.audit_log add constraint audit_log_session_id_fkey
  foreign key (session_id) references public.verification_sessions(session_id) on delete set null;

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

  update public.face_templates
  set template_status = 'TEMPLATE_REVOKED'
  where user_id = v_user_id
    and family_member_id is null
    and template_status = 'TEMPLATE_ACTIVE';
end $$;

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

create or replace function public.sfg_record_dev_family_capture(
  p_family_member_id uuid,
  p_pose text
)
returns text[]
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := (select auth.uid());
  v_positions text[];
begin
  if v_user_id is null then
    raise exception 'authentication_required' using errcode = '42501';
  end if;
  if p_pose is null or p_pose not in ('front', 'right', 'left') then
    raise exception 'invalid_capture_position' using errcode = '22023';
  end if;

  update private.family_enrolment_progress
  set positions = case
    when p_pose = any(positions) then positions
    else array_append(positions, p_pose)
  end
  where user_id = v_user_id
    and family_member_id = p_family_member_id
    and expires_at > now()
  returning positions into v_positions;

  if not found then
    raise exception 'family_enrolment_session_expired' using errcode = 'P0001';
  end if;
  return v_positions;
end $$;

create or replace function public.sfg_complete_dev_family_enrolment(p_family_member_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := (select auth.uid());
  v_positions text[];
begin
  if v_user_id is null then
    raise exception 'authentication_required' using errcode = '42501';
  end if;

  select positions into v_positions
  from private.family_enrolment_progress
  where user_id = v_user_id
    and family_member_id = p_family_member_id
    and expires_at > now()
  for update;

  if not found then
    raise exception 'family_enrolment_session_expired' using errcode = 'P0001';
  end if;
  if not (array['front','right','left']::text[] <@ v_positions) then
    raise exception 'insufficient_family_captures' using errcode = 'P0001';
  end if;

  update public.family_members
  set enrolment_status = 'ENROLMENT_COMPLETED',
      profile_state = 'active',
      updated_at = now()
  where id = p_family_member_id
    and user_id = v_user_id
    and profile_state = 'pending_face'
    and consent_status = 'CONSENT_GRANTED';
  if not found then
    if not exists (
      select 1 from public.family_members where id = p_family_member_id and user_id = v_user_id
    ) then
      raise exception 'family_member_not_found' using errcode = 'P0002';
    end if;
    raise exception 'family_enrolment_not_ready' using errcode = 'P0001';
  end if;

  delete from private.family_enrolment_progress
  where user_id = v_user_id and family_member_id = p_family_member_id;
end $$;

revoke all on function public.sfg_record_dev_family_capture(uuid,text) from public, anon, authenticated;
revoke all on function public.sfg_complete_dev_family_enrolment(uuid) from public, anon, authenticated;
grant execute on function public.sfg_record_dev_family_capture(uuid,text) to authenticated;
grant execute on function public.sfg_complete_dev_family_enrolment(uuid) to authenticated;
