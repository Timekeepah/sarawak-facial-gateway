-- Reject new hosted templates and wallet activity for a suspended citizen.
-- Existing charge/top-up RPCs check state already. Recheck under a shared row
-- lock at insertion so a concurrent suspension cannot slip past that check.
-- A refusal rolls back the whole RPC, including any template revocation or debit.
-- UNDO:
--   drop trigger if exists mad_guard_templates on private.sfg_biometric_templates;
--   drop trigger if exists mad_guard_wallet on public.transactions;
--   drop function if exists private.mad_guard_suspension();

set local lock_timeout = '5s';
create or replace function private.mad_guard_suspension()
returns trigger
language plpgsql
set search_path = ''
as $$
declare
  v_user uuid;
  v_state text;
begin
  if tg_table_schema = 'private' then
    v_user := new.citizen_id;
  else
    v_user := new.user_id;
  end if;
  select profile_state into v_state from public.profiles where id = v_user for share;
  if v_state = 'suspended' then
    raise exception 'account_unavailable' using errcode = 'P0001';
  end if;
  return new;
end $$;
revoke all on function private.mad_guard_suspension() from public, anon, authenticated, service_role;

drop trigger if exists mad_guard_templates on private.sfg_biometric_templates;
create trigger mad_guard_templates before insert on private.sfg_biometric_templates
for each row execute function private.mad_guard_suspension();

drop trigger if exists mad_guard_wallet on public.transactions;
create trigger mad_guard_wallet before insert on public.transactions
for each row when (new.type in ('purchase', 'topup'))
execute function private.mad_guard_suspension();
