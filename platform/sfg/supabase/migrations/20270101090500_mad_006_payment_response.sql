-- Replace the existing service-role RPC. Keep the profile and kiosk stable through
-- charging. P0001 maps to the HTTP 400 the adapter translates to 409. JSON
-- decimal strings preserve cents and match the existing Python money parser.
-- UNDO: run docs/mad/db-tests/undo/sfg_backend_charge_profile_wallet.sql
-- This restores the old response bug. It does not reverse completed purchases.

create or replace function public.sfg_backend_charge_profile_wallet(
  p_citizen_id uuid,
  p_amount numeric,
  p_kiosk_id text,
  p_idempotency_key text
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_wallet_id uuid;
  v_merchant_name text;
  v_transaction_id uuid;
  v_balance_after numeric(12,2);
  v_reference text;
  v_recorded_amount numeric(12,2);
begin
  if p_idempotency_key is null or length(p_idempotency_key) < 8 then
    raise exception 'invalid_idempotency_key' using errcode = '22023';
  end if;

  select w.id
  into v_wallet_id
  from public.wallets w
  join public.profiles p on p.id = w.user_id
  where w.user_id = p_citizen_id
    and w.family_member_id is null
    and p.profile_state = 'active'
    and p.enrolment_status = 'ENROLMENT_COMPLETED'
    and p.consent_status = 'CONSENT_GRANTED'
  for share of p;

  if v_wallet_id is null then
    raise exception 'account_unavailable' using errcode = 'P0001';
  end if;

  select k.merchant_name
  into v_merchant_name
  from public.kiosks k
  where k.id = p_kiosk_id
    and k.is_active
  for share;

  if v_merchant_name is null then
    raise exception 'kiosk_unavailable' using errcode = 'P0001';
  end if;

  select charged.transaction_id, charged.balance_after
  into v_transaction_id, v_balance_after
  from public.sfg_charge_wallet(
    v_wallet_id,
    p_amount,
    p_kiosk_id,
    v_merchant_name,
    'face_pin',
    p_idempotency_key
  ) charged;

  select t.reference, t.amount, t.balance_after
  into v_reference, v_recorded_amount, v_balance_after
  from public.transactions t
  where t.id = v_transaction_id
    and t.user_id = p_citizen_id
    and t.wallet_id = v_wallet_id
    and t.family_member_id is null
    and t.kiosk_id = p_kiosk_id
    and t.auth_method = 'face_pin'
    and t.idempotency_key = p_idempotency_key
    and t.amount = p_amount
    and t.status = 'completed';

  if v_reference is null then
    raise exception 'idempotency_conflict' using errcode = '23505';
  end if;

  return jsonb_build_object(
    'transaction_id', v_transaction_id,
    'reference', v_reference,
    'amount', v_recorded_amount::text,
    'merchant_name', v_merchant_name,
    'balance_after', v_balance_after::text
  );
end;
$function$;

revoke all on function public.sfg_backend_charge_profile_wallet(uuid,numeric,text,text) from public, anon, authenticated;
grant execute on function public.sfg_backend_charge_profile_wallet(uuid,numeric,text,text) to service_role;
