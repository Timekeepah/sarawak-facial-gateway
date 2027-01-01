-- Replace only the citizen PIN change RPC. Reject missing input explicitly.
-- UNDO: run docs/mad/db-tests/undo/sfg_change_pin.sql
-- This restores the old missing-input bug. It does not restore any previous PIN.

create or replace function public.sfg_change_pin(
  p_current_pin text,
  p_new_pin text,
  p_new_pin_confirm text
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := (select auth.uid());
  v_profile public.profiles%rowtype;
begin
  if v_user_id is null then
    raise exception 'authentication_required' using errcode = '42501';
  end if;
  select * into v_profile from public.profiles where id = v_user_id for update;
  if not found or v_profile.profile_state <> 'active' then
    raise exception 'profile_not_active' using errcode = 'P0001';
  end if;
  if p_current_pin is null or p_current_pin !~ '^[0-9]{6}$'
     or v_profile.pin_hash is null
     or extensions.crypt(p_current_pin, v_profile.pin_hash) is distinct from v_profile.pin_hash then
    raise exception 'wrong_pin' using errcode = '42501';
  end if;
  if p_new_pin is null or p_new_pin !~ '^[0-9]{6}$' then
    raise exception 'invalid_pin' using errcode = '22023';
  end if;
  if p_new_pin is distinct from p_new_pin_confirm then
    raise exception 'pin_mismatch' using errcode = '22023';
  end if;
  if p_new_pin in ('000000','111111','222222','333333','444444','555555','666666','777777','888888','999999','123456','654321','121212','123123')
     or p_new_pin = substring(v_profile.ic_number from 1 for 6)
     or p_new_pin = substring(v_profile.ic_number from 5 for 2) || substring(v_profile.ic_number from 3 for 2) || substring(v_profile.ic_number from 1 for 2) then
    raise exception 'pin_blocklisted' using errcode = '22023';
  end if;
  if extensions.crypt(p_new_pin, v_profile.pin_hash) = v_profile.pin_hash then
    raise exception 'pin_unchanged' using errcode = '22023';
  end if;

  update public.profiles
  set pin_hash = extensions.crypt(p_new_pin, extensions.gen_salt('bf', 12)), updated_at = now()
  where id = v_user_id;
end $$;

revoke all on function public.sfg_change_pin(text,text,text) from public, anon;
grant execute on function public.sfg_change_pin(text,text,text) to authenticated;
