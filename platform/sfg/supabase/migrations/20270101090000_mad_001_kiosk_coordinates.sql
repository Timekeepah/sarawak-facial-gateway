-- MAD contract migration 1 of 3: kiosk coordinates and the kiosk list for the mobile app.
-- Additive only. Touches no existing row, no existing policy, no existing function.
-- Not applied to the live project until Aleef approves (docs/mad/CONTRACT.md section 9).
--
-- UNDO (run manually, in this order):
-- (If mad_003 is also applied, undo 004, 003, 002, then this file: the admin kiosk RPCs use these columns.)
--   drop function if exists public.sfg_list_kiosks();
--   alter table public.kiosks drop constraint if exists kiosks_coordinates_valid;
--   alter table public.kiosks drop column if exists longitude, drop column if exists latitude;

set local lock_timeout = '5s';

alter table public.kiosks
  add column if not exists latitude  double precision,
  add column if not exists longitude double precision;

-- Both or neither, and inside the real ranges. Null/null (today's row) passes.
alter table public.kiosks drop constraint if exists kiosks_coordinates_valid;
alter table public.kiosks
  add constraint kiosks_coordinates_valid check (
    (latitude is null and longitude is null)
    or (latitude between -90 and 90 and longitude between -180 and 180)
  );

-- Signed-in users get the public-safe columns only. api_key_hash is never returned.
-- Inactive kiosks are included (with is_active) so old receipts can still show where
-- a payment was made. The app filters on is_active for "nearest kiosk".
create or replace function public.sfg_list_kiosks()
returns table (
  id text,
  kiosk_name text,
  merchant_name text,
  merchant_location text,
  latitude double precision,
  longitude double precision,
  is_active boolean
)
language sql
stable
security definer
set search_path = ''
as $$
  select k.id, k.kiosk_name, k.merchant_name, k.merchant_location,
         k.latitude, k.longitude, k.is_active
  from public.kiosks k
  where k.latitude is not null and k.longitude is not null
  order by k.kiosk_name, k.id;
$$;

revoke all on function public.sfg_list_kiosks() from public, anon;
grant execute on function public.sfg_list_kiosks() to authenticated;
