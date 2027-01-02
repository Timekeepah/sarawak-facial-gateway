-- MAD migration 003: admin role and the admin-only RPCs for the web admin panel.
-- Additive only. Changes no existing table row, policy or function.
-- Requires migrations mad_001 (kiosk coordinates) and mad_002 (avatar_path).
-- Not applied to the live project until Aleef approves (docs/mad/CONTRACT.md section 9).
--
-- Model: the web admin signs in as an ordinary Supabase Auth user with the publishable
-- key. That user is an admin only if their id is in public.admin_users. Every admin RPC
-- checks public.is_admin() first. No service-role key is used anywhere in the admin app.
-- Bootstrap (done once by Aleef in the SQL editor, never committed):
--   insert into public.admin_users (user_id) select id from auth.users where email = '<admin email>';
--
-- UNDO (reverse all later MAD migrations first):
--   drop policy if exists avatars_select_admin on storage.objects;
--   drop function if exists public.sfg_admin_list_audit(integer, integer);
--   drop function if exists public.sfg_admin_list_transactions(timestamptz, timestamptz, text, text, integer, integer);
--   drop function if exists public.sfg_admin_upsert_kiosk(text, text, text, text, double precision, double precision, boolean);
--   drop function if exists public.sfg_admin_list_kiosks();
--   drop function if exists public.sfg_admin_set_profile_state(uuid, text);
--   drop function if exists public.sfg_admin_list_profiles(text, text, integer, integer);
--   drop function if exists public.sfg_admin_dashboard_counts();
--   drop function if exists public.is_admin();
--   drop table if exists public.admin_users;

create table if not exists public.admin_users (
  user_id uuid primary key references auth.users (id) on delete cascade,
  created_at timestamptz not null default now()
);
alter table public.admin_users enable row level security;
-- No policies on purpose: nobody reads or writes this table through the Data API.
revoke all on public.admin_users from anon, authenticated;

create or replace function public.is_admin()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.admin_users a where a.user_id = (select auth.uid())
  );
$$;
revoke all on function public.is_admin() from public, anon;
grant execute on function public.is_admin() to authenticated;

-- Admins may read any avatar object so the users table can show thumbnails.
drop policy if exists avatars_select_admin on storage.objects;
create policy avatars_select_admin on storage.objects for select to authenticated
  using (bucket_id = 'avatars' and (select public.is_admin())
         and name ~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/avatar[.]jpg$');

-- ---------------------------------------------------------------- dashboard
create or replace function public.sfg_admin_dashboard_counts()
returns table (
  users_total bigint,
  users_active bigint,
  users_suspended bigint,
  users_pending bigint,
  wallets_total bigint,
  transactions_total bigint,
  transactions_today bigint,
  purchase_volume_today numeric
)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_day_start timestamptz := date_trunc('day', now() at time zone 'Asia/Kuching') at time zone 'Asia/Kuching';
begin
  if not public.is_admin() then
    raise exception 'admin_required' using errcode = '42501';
  end if;
  return query
  select
    (select count(*) from public.profiles),
    (select count(*) from public.profiles p where p.profile_state = 'active'),
    (select count(*) from public.profiles p where p.profile_state = 'suspended'),
    (select count(*) from public.profiles p where p.profile_state in ('pending_face', 'pending_pin', 'pending_review')),
    (select count(*) from public.wallets),
    (select count(*) from public.transactions),
    (select count(*) from public.transactions t where t.created_at >= v_day_start),
    (select coalesce(sum(t.amount), 0) from public.transactions t
       where t.created_at >= v_day_start and t.type = 'purchase' and t.status = 'completed');
end $$;

-- ------------------------------------------------------------------ users
-- Never returns pin_hash, face data or the full IC number (last four digits only).
create or replace function public.sfg_admin_list_profiles(
  p_state text default null,
  p_search text default null,
  p_limit integer default 50,
  p_offset integer default 0
)
returns table (
  id uuid,
  full_name text,
  ic_masked text,
  email text,
  profile_state text,
  enrolment_status text,
  consent_status text,
  avatar_path text,
  created_at timestamptz
)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if not public.is_admin() then
    raise exception 'admin_required' using errcode = '42501';
  end if;
  return query
  select p.id, p.full_name, repeat('*', 8) || right(p.ic_number, 4), p.email,
         p.profile_state, p.enrolment_status, p.consent_status, p.avatar_path, p.created_at
  from public.profiles p
  where (p_state is null or p.profile_state = p_state)
    and (p_search is null or position(lower(p_search) in lower(p.full_name)) > 0)
  order by p.created_at desc, p.id
  limit greatest(1, least(coalesce(p_limit, 50), 200))
  offset greatest(coalesce(p_offset, 0), 0);
end $$;

-- Suspend only an active profile. Reactivate only a suspended profile that already
-- finished face + PIN set-up. This cannot be used to skip enrolment.
create or replace function public.sfg_admin_set_profile_state(p_id uuid, p_state text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_current text;
  v_pin_hash text;
  v_enrol text;
  v_consent text;
begin
  if not public.is_admin() then
    raise exception 'admin_required' using errcode = '42501';
  end if;
  if p_state is null or p_state not in ('active', 'suspended') then
    raise exception 'invalid_state' using errcode = '22023';
  end if;

  select p.profile_state, p.pin_hash, p.enrolment_status, p.consent_status
    into v_current, v_pin_hash, v_enrol, v_consent
  from public.profiles p where p.id = p_id for update;
  if not found then
    raise exception 'profile_not_found' using errcode = 'P0002';
  end if;

  if p_state = 'suspended' and v_current <> 'active' then
    raise exception 'profile_not_active' using errcode = 'P0001';
  end if;
  if p_state = 'active' and not (
       v_current = 'suspended' and v_pin_hash is not null and v_enrol = 'ENROLMENT_COMPLETED'
       and v_consent = 'CONSENT_GRANTED'
       and exists (
         select 1 from private.sfg_biometric_templates t
         where t.citizen_id = p_id and t.template_status = 'TEMPLATE_ACTIVE'
           and t.capture_pose in ('front', 'right', 'left') and t.generation_id is not null
         group by t.generation_id
         having count(distinct t.capture_pose) = 3
       )
     ) then
    raise exception 'profile_not_reactivatable' using errcode = 'P0001';
  end if;

  update public.profiles set profile_state = p_state, updated_at = now() where id = p_id;

  insert into public.audit_log (audit_event_type, citizen_id, detail)
  values ('ADMIN_PROFILE_STATE_CHANGED', p_id,
          jsonb_build_object('from', v_current, 'to', p_state, 'admin_user_id', (select auth.uid())));
end $$;

-- ----------------------------------------------------------------- kiosks
create or replace function public.sfg_admin_list_kiosks()
returns table (
  id text,
  kiosk_name text,
  merchant_name text,
  merchant_location text,
  latitude double precision,
  longitude double precision,
  is_active boolean,
  created_at timestamptz
)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if not public.is_admin() then
    raise exception 'admin_required' using errcode = '42501';
  end if;
  return query
  select k.id, k.kiosk_name, k.merchant_name, k.merchant_location,
         k.latitude, k.longitude, k.is_active, k.created_at
  from public.kiosks k order by k.kiosk_name, k.id;
end $$;

-- Add or edit a kiosk's public details. Never reads or writes api_key_hash on edit.
-- On edit, a null p_is_active / p_latitude / p_longitude means "leave as it is", so a form
-- that omits a field cannot switch a kiosk off or wipe its coordinates by accident.
-- A new kiosk gets the same non-usable placeholder hash the original seed row used. The API
-- authenticates kiosks from its own key file, not from this column, so an admin-created kiosk
-- cannot authenticate a real kiosk; it only becomes a valid target inside payment RPCs.
create or replace function public.sfg_admin_upsert_kiosk(
  p_id text,
  p_kiosk_name text,
  p_merchant_name text,
  p_merchant_location text,
  p_latitude double precision,
  p_longitude double precision,
  p_is_active boolean
)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_stored_lat double precision;
  v_stored_lng double precision;
  v_stored_active boolean;
  v_lat double precision;
  v_lng double precision;
  v_active boolean;
begin
  if not public.is_admin() then
    raise exception 'admin_required' using errcode = '42501';
  end if;
  if p_id is null or p_id !~ '^[A-Z0-9][A-Z0-9-]{2,31}$' then
    raise exception 'invalid_kiosk_id' using errcode = '22023';
  end if;
  if coalesce(length(btrim(p_kiosk_name)), 0) not between 1 and 80
     or coalesce(length(btrim(p_merchant_name)), 0) not between 1 and 80
     or coalesce(length(p_merchant_location), 0) > 160 then
    raise exception 'invalid_kiosk_text' using errcode = '22023';
  end if;
  if (p_latitude is null) <> (p_longitude is null) then
    raise exception 'coordinates_incomplete' using errcode = '22023';
  end if;
  if p_latitude is not null and (p_latitude not between -90 and 90 or p_longitude not between -180 and 180) then
    raise exception 'coordinates_out_of_range' using errcode = '22023';
  end if;

  select k.latitude, k.longitude, k.is_active
    into v_stored_lat, v_stored_lng, v_stored_active
  from public.kiosks k where k.id = p_id for update;

  v_lat := coalesce(p_latitude, v_stored_lat);
  v_lng := coalesce(p_longitude, v_stored_lng);
  v_active := coalesce(p_is_active, v_stored_active, false);
  if v_active and v_lat is null then
    raise exception 'coordinates_required_for_active' using errcode = '22023';
  end if;

  insert into public.kiosks (id, kiosk_name, merchant_name, merchant_location,
                             latitude, longitude, is_active, api_key_hash)
  values (p_id, btrim(p_kiosk_name), btrim(p_merchant_name), nullif(btrim(p_merchant_location), ''),
          v_lat, v_lng, v_active, 'PROVISION_BEFORE_ACTIVATION')
  on conflict (id) do update
    set kiosk_name = excluded.kiosk_name,
        merchant_name = excluded.merchant_name,
        merchant_location = excluded.merchant_location,
        latitude = excluded.latitude,
        longitude = excluded.longitude,
        is_active = excluded.is_active;

  insert into public.audit_log (audit_event_type, kiosk_id, detail)
  values ('ADMIN_KIOSK_UPSERTED', p_id,
          jsonb_build_object('is_active', v_active, 'admin_user_id', (select auth.uid())));
  return p_id;
end $$;

-- ----------------------------------------------------------- transactions
create or replace function public.sfg_admin_list_transactions(
  p_from timestamptz default null,
  p_to timestamptz default null,
  p_type text default null,
  p_status text default null,
  p_limit integer default 100,
  p_offset integer default 0
)
returns table (
  id uuid,
  created_at timestamptz,
  type text,
  status text,
  amount numeric,
  merchant_name text,
  kiosk_id text,
  auth_method text,
  reference text,
  user_name text
)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if not public.is_admin() then
    raise exception 'admin_required' using errcode = '42501';
  end if;
  return query
  select t.id, t.created_at, t.type, t.status, t.amount, t.merchant_name, t.kiosk_id,
         t.auth_method, t.reference, p.full_name
  from public.transactions t
  left join public.profiles p on p.id = t.user_id
  where (p_from is null or t.created_at >= p_from)
    and (p_to is null or t.created_at < p_to)
    and (p_type is null or t.type = p_type)
    and (p_status is null or t.status = p_status)
  order by t.created_at desc, t.id
  limit greatest(1, least(coalesce(p_limit, 100), 500))
  offset greatest(coalesce(p_offset, 0), 0);
end $$;

-- -------------------------------------------------------------- audit log
-- The free-form detail column is not returned.
create or replace function public.sfg_admin_list_audit(
  p_limit integer default 100,
  p_offset integer default 0
)
returns table (
  audit_event_id uuid,
  created_at timestamptz,
  audit_event_type text,
  citizen_id uuid,
  kiosk_id text,
  authorization_status text,
  service_access_status text
)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if not public.is_admin() then
    raise exception 'admin_required' using errcode = '42501';
  end if;
  return query
  select a.audit_event_id, a.created_at, a.audit_event_type, a.citizen_id, a.kiosk_id,
         a.authorization_status, a.service_access_status
  from public.audit_log a
  order by a.created_at desc, a.audit_event_id
  limit greatest(1, least(coalesce(p_limit, 100), 500))
  offset greatest(coalesce(p_offset, 0), 0);
end $$;

-- Admin RPCs: signed-in callers only; each one re-checks is_admin() itself.
revoke all on function public.sfg_admin_dashboard_counts() from public, anon;
revoke all on function public.sfg_admin_list_profiles(text, text, integer, integer) from public, anon;
revoke all on function public.sfg_admin_set_profile_state(uuid, text) from public, anon;
revoke all on function public.sfg_admin_list_kiosks() from public, anon;
revoke all on function public.sfg_admin_upsert_kiosk(text, text, text, text, double precision, double precision, boolean) from public, anon;
revoke all on function public.sfg_admin_list_transactions(timestamptz, timestamptz, text, text, integer, integer) from public, anon;
revoke all on function public.sfg_admin_list_audit(integer, integer) from public, anon;
grant execute on function public.sfg_admin_dashboard_counts() to authenticated;
grant execute on function public.sfg_admin_list_profiles(text, text, integer, integer) to authenticated;
grant execute on function public.sfg_admin_set_profile_state(uuid, text) to authenticated;
grant execute on function public.sfg_admin_list_kiosks() to authenticated;
grant execute on function public.sfg_admin_upsert_kiosk(text, text, text, text, double precision, double precision, boolean) to authenticated;
grant execute on function public.sfg_admin_list_transactions(timestamptz, timestamptz, text, text, integer, integer) to authenticated;
grant execute on function public.sfg_admin_list_audit(integer, integer) to authenticated;
