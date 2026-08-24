from __future__ import annotations

import asyncio
from collections.abc import Callable
from datetime import datetime
from typing import Any

from .repositories import KioskRecord, ProtectedTemplateRecord
from .session_state import KioskSession
from .template_crypto import EncryptedTemplate


READ_ONLY_MAPPING_PROBE = """
select table_name, column_name
from information_schema.columns
where table_schema = 'public'
  and table_name in ('profiles','face_templates','kiosks','verification_sessions','audit_log')
order by table_name, ordinal_position
"""

ELIGIBLE_PROFILE_QUERY = """
select id, full_name, enrolment_status, consent_status
from public.profiles
where id = %s
  and enrolment_status = 'ENROLMENT_COMPLETED'
  and consent_status = 'CONSENT_GRANTED'
"""

PIN_VERIFY_QUERY = """
select coalesce(extensions.crypt(%s, pin_hash) = pin_hash, false)
from public.profiles
where id = %s
  and enrolment_status = 'ENROLMENT_COMPLETED'
  and consent_status = 'CONSENT_GRANTED'
"""

PROTECTED_TEMPLATE_TABLE_PROBE = "select to_regclass('private.sfg_biometric_templates')"

PROTECTED_TEMPLATE_QUERY = """
select
  template_id,
  citizen_id,
  encrypted_payload,
  nonce,
  compatibility_fingerprint
from private.sfg_biometric_templates as t
where template_status = 'TEMPLATE_ACTIVE'
  and encryption_version = %s
  and exists (
    select 1
    from public.profiles
    where profiles.id = t.citizen_id
      and profiles.enrolment_status = 'ENROLMENT_COMPLETED'
      and profiles.consent_status = 'CONSENT_GRANTED'
  )
order by template_id
"""

GRANT_CONSENT_QUERY = """
update public.profiles
set consent_status = 'CONSENT_GRANTED',
    enrolment_status = 'ENROLMENT_STARTED',
    profile_state = 'pending_face',
    updated_at = now()
where id = %s
returning id
"""

CONFIRM_DETAILS_QUERY = """
update public.profiles
set full_name = %s, ic_number = %s, updated_at = now()
where id = %s
returning id
"""

PROTECTED_TEMPLATE_INSERT_QUERY = """
with revoked as (
  update private.sfg_biometric_templates
  set template_status = 'TEMPLATE_REVOKED'
  where citizen_id = %s and template_status = 'TEMPLATE_ACTIVE'
)
insert into private.sfg_biometric_templates (
  citizen_id, encrypted_payload, nonce, compatibility_fingerprint,
  encryption_version, template_status
)
values (%s, %s, %s, %s, %s, 'TEMPLATE_ACTIVE')
returning template_id
"""

PIN_COMPLETE_QUERY = """
update public.profiles as p
set pin_hash = extensions.crypt(%s, extensions.gen_salt('bf')),
    enrolment_status = 'ENROLMENT_COMPLETED',
    profile_state = 'active',
    updated_at = now()
where p.id = %s
  and p.consent_status = 'CONSENT_GRANTED'
  and exists (
    select 1 from private.sfg_biometric_templates as t
    where t.citizen_id = p.id and t.template_status = 'TEMPLATE_ACTIVE'
  )
returning p.id
"""

AUDIT_DECISION_QUERY = """
insert into public.audit_log (
  audit_event_type, session_id, correlation_id, citizen_id, kiosk_id,
  verification_completed_at, authorization_status, service_access_status, detail
)
values (
  'SERVICE_ACCESS_DECISION', null, %s, %s, %s, now(),
  'AUTHORIZATION_GRANTED', 'SERVICE_ACCESS_GRANTED', '{}'::jsonb
)
returning audit_event_id, verification_completed_at
"""


class ReadOnlySupabaseAdapter:
    """Read-only reconciliation adapter. It never applies schema or writes live state."""

    def __init__(
        self,
        database_url: str,
        connection_factory: Callable[[str], Any] | None = None,
        *,
        approved_encryption_version: str | None = None,
    ):
        self.database_url = database_url
        self._connection_factory = connection_factory
        self._approved_encryption_version = approved_encryption_version

    def _connect(self) -> Any:
        if self._connection_factory is not None:
            return self._connection_factory(self.database_url)
        import psycopg
        return psycopg.connect(self.database_url)

    async def probe_contract_mappings(self) -> tuple[tuple[str, str], ...]:
        def run() -> tuple[tuple[str, str], ...]:
            with self._connect() as connection, connection.cursor() as cursor:
                cursor.execute("set transaction read only")
                cursor.execute(READ_ONLY_MAPPING_PROBE)
                return tuple((str(row[0]), str(row[1])) for row in cursor.fetchall())
        return await asyncio.to_thread(run)

    async def get_kiosk(self, kiosk_id: str) -> KioskRecord | None:
        def run() -> KioskRecord | None:
            with self._connect() as connection, connection.cursor() as cursor:
                cursor.execute("set transaction read only")
                cursor.execute("select id, kiosk_name from public.kiosks where id = %s and is_active", (kiosk_id,))
                row = cursor.fetchone()
                return KioskRecord(str(row[0]), str(row[1])) if row else None
        return await asyncio.to_thread(run)

    async def verify_shared_pin(self, citizen_id: str, pin: str) -> bool:
        def run() -> bool:
            with self._connect() as connection, connection.cursor() as cursor:
                cursor.execute("set transaction read only")
                cursor.execute(PIN_VERIFY_QUERY, (pin, citizen_id))
                row = cursor.fetchone()
                return bool(row and row[0])
        try:
            return await asyncio.to_thread(run)
        finally:
            pin = ""

    async def verify(self, citizen_id: str, pin: str) -> bool:
        return await self.verify_shared_pin(citizen_id, pin)

    async def grant_consent(self, citizen_id: str) -> None:
        def run() -> None:
            with self._connect() as connection, connection.cursor() as cursor:
                cursor.execute(GRANT_CONSENT_QUERY, (citizen_id,))
                if cursor.fetchone() is None:
                    raise RuntimeError("CITIZEN_PROFILE_UNAVAILABLE")
        await asyncio.to_thread(run)

    async def confirm_identity_details(self, citizen_id: str, full_name: str, ic: str) -> None:
        def run() -> None:
            with self._connect() as connection, connection.cursor() as cursor:
                cursor.execute(CONFIRM_DETAILS_QUERY, (full_name, ic, citizen_id))
                if cursor.fetchone() is None:
                    raise RuntimeError("CITIZEN_PROFILE_UNAVAILABLE")
        await asyncio.to_thread(run)

    async def save_protected_template(
        self,
        citizen_id: str,
        encrypted: EncryptedTemplate,
        encryption_version: str,
    ) -> str:
        def run() -> str:
            from psycopg.types.json import Jsonb

            with self._connect() as connection, connection.cursor() as cursor:
                cursor.execute(
                    PROTECTED_TEMPLATE_INSERT_QUERY,
                    (
                        citizen_id,
                        citizen_id,
                        encrypted.ciphertext,
                        encrypted.nonce,
                        Jsonb(encrypted.fingerprint),
                        encryption_version,
                    ),
                )
                row = cursor.fetchone()
                if row is None:
                    raise RuntimeError("PROTECTED_TEMPLATE_WRITE_FAILED")
                cursor.execute(
                    "update public.profiles set profile_state = 'pending_pin', updated_at = now() where id = %s",
                    (citizen_id,),
                )
                return str(row[0])
        return await asyncio.to_thread(run)

    async def set_pin_and_complete(self, citizen_id: str, pin: str) -> None:
        def run() -> None:
            with self._connect() as connection, connection.cursor() as cursor:
                cursor.execute(PIN_COMPLETE_QUERY, (pin, citizen_id))
                if cursor.fetchone() is None:
                    raise RuntimeError("ENROLMENT_NOT_READY")
        try:
            await asyncio.to_thread(run)
        finally:
            pin = ""

    async def record_access_decision(self, session: KioskSession, citizen_id: str) -> tuple[str, datetime]:
        def run() -> tuple[str, datetime]:
            with self._connect() as connection, connection.cursor() as cursor:
                cursor.execute(
                    AUDIT_DECISION_QUERY,
                    (session.correlation_id, citizen_id, session.kiosk_id),
                )
                row = cursor.fetchone()
                if row is None:
                    raise RuntimeError("AUDIT_WRITE_FAILED")
                return str(row[0]), row[1]
        return await asyncio.to_thread(run)

    async def load_eligible_templates(self) -> tuple[ProtectedTemplateRecord, ...]:
        if not self._approved_encryption_version:
            raise RuntimeError("PROTECTED_TEMPLATE_POLICY_UNRESOLVED")

        def run() -> tuple[ProtectedTemplateRecord, ...]:
            with self._connect() as connection, connection.cursor() as cursor:
                cursor.execute("set transaction read only")
                cursor.execute(PROTECTED_TEMPLATE_TABLE_PROBE)
                if not (row := cursor.fetchone()) or row[0] is None:
                    raise RuntimeError("PROTECTED_TEMPLATE_SCHEMA_UNAVAILABLE")
                cursor.execute(PROTECTED_TEMPLATE_QUERY, (self._approved_encryption_version,))
                records: list[ProtectedTemplateRecord] = []
                for template_id, citizen_id, ciphertext, nonce, fingerprint in cursor.fetchall():
                    if not isinstance(fingerprint, dict):
                        raise RuntimeError("PROTECTED_TEMPLATE_RECORD_INVALID")
                    records.append(
                        ProtectedTemplateRecord(
                            template_id=str(template_id),
                            citizen_id=str(citizen_id),
                            ciphertext=bytes(ciphertext),
                            nonce=bytes(nonce),
                            fingerprint=fingerprint,
                        )
                    )
                return tuple(records)
        return await asyncio.to_thread(run)


__all__ = [
    "AUDIT_DECISION_QUERY",
    "CONFIRM_DETAILS_QUERY",
    "ELIGIBLE_PROFILE_QUERY",
    "GRANT_CONSENT_QUERY",
    "PIN_VERIFY_QUERY",
    "PIN_COMPLETE_QUERY",
    "PROTECTED_TEMPLATE_INSERT_QUERY",
    "PROTECTED_TEMPLATE_QUERY",
    "PROTECTED_TEMPLATE_TABLE_PROBE",
    "READ_ONLY_MAPPING_PROBE",
    "ReadOnlySupabaseAdapter",
]
