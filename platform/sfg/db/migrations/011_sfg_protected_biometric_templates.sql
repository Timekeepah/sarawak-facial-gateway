-- SFG final-demo protected biometric persistence.
-- The legacy public.face_templates.embedding path is intentionally untouched and unused.

create schema if not exists private;

revoke all on schema private from public;
revoke all on schema private from anon;
revoke all on schema private from authenticated;

create table if not exists private.sfg_biometric_templates (
  template_id uuid primary key default gen_random_uuid(),
  citizen_id uuid not null references public.profiles(id) on delete cascade,
  encrypted_payload bytea not null check (octet_length(encrypted_payload) > 512),
  nonce bytea not null check (octet_length(nonce) = 12),
  compatibility_fingerprint jsonb not null check (jsonb_typeof(compatibility_fingerprint) = 'object'),
  encryption_version text not null check (encryption_version = 'sfg-aesgcm-v1'),
  template_status text not null default 'TEMPLATE_ACTIVE'
    check (template_status in ('TEMPLATE_ACTIVE', 'TEMPLATE_REVOKED')),
  created_at timestamptz not null default now()
);

alter table private.sfg_biometric_templates enable row level security;

revoke all on private.sfg_biometric_templates from public;
revoke all on private.sfg_biometric_templates from anon;
revoke all on private.sfg_biometric_templates from authenticated;

create index if not exists sfg_biometric_templates_citizen_id_idx
  on private.sfg_biometric_templates (citizen_id);

create unique index if not exists sfg_one_active_template_per_citizen_idx
  on private.sfg_biometric_templates (citizen_id)
  where template_status = 'TEMPLATE_ACTIVE';

update public.kiosks
set is_active = true
where id = 'SFG-KIOSK-001' and kiosk_name = 'Kiosk UTC';
