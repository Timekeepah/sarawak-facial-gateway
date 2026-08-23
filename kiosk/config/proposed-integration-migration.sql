-- REVIEW DRAFT ONLY. DO NOT APPLY DURING THE KIOSK WORKSTREAM.
-- This draft exists to make the kiosk/registration handoff concrete. The later
-- joint integration phase must reconcile it with the registration owner first.

create schema if not exists private;

create table private.sfg_biometric_templates (
  template_id uuid primary key default gen_random_uuid(),
  citizen_id uuid not null references public.profiles(id) on delete cascade,
  encrypted_payload bytea not null,
  nonce bytea not null check (octet_length(nonce) = 12),
  compatibility_fingerprint jsonb not null,
  encryption_version text not null,
  template_status text not null
    check (template_status in ('TEMPLATE_ACTIVE', 'TEMPLATE_REVOKED')),
  created_at timestamptz not null default now()
);

alter table private.sfg_biometric_templates enable row level security;
revoke all on private.sfg_biometric_templates from public, anon, authenticated;

-- The existing verification_sessions.purpose constraint is unresolved for kiosk.
-- This draft deliberately does not invent or alter any purpose value and must
-- never route kiosk verification through the existing 'pay' behavior.
