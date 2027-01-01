-- Snapshot the purchase location in the same transaction as the wallet debit.
-- Existing receipts retain NULLs. There is no safe way to reconstruct their locations.
-- UNDO (export snapshots first if needed):
--   drop trigger if exists mad_snapshot_purchase on public.transactions;
--   drop function if exists private.mad_snapshot_purchase();
--   alter table public.transactions drop column if exists merchant_location, drop column if exists latitude, drop column if exists longitude;

set local lock_timeout = '5s';
alter table public.transactions
  add column if not exists merchant_location text,
  add column if not exists latitude double precision,
  add column if not exists longitude double precision;

create or replace function private.mad_snapshot_purchase()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  select k.merchant_location, k.latitude, k.longitude
    into new.merchant_location, new.latitude, new.longitude
    from public.kiosks k where k.id = new.kiosk_id for share;
  return new;
end $$;
revoke all on function private.mad_snapshot_purchase() from public, anon, authenticated, service_role;

drop trigger if exists mad_snapshot_purchase on public.transactions;
create trigger mad_snapshot_purchase before insert on public.transactions
for each row when (new.type = 'purchase')
execute function private.mad_snapshot_purchase();
