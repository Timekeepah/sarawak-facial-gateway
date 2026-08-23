from __future__ import annotations

import asyncio
from collections.abc import Callable
from typing import Any

from .repositories import KioskRecord, ProtectedTemplateRecord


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


class ReadOnlySupabaseAdapter:
    """Read-only reconciliation adapter. It never applies schema or writes live state."""

    def __init__(self, database_url: str, connection_factory: Callable[[str], Any] | None = None):
        self.database_url = database_url
        self._connection_factory = connection_factory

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

    async def load_eligible_templates(self) -> tuple[ProtectedTemplateRecord, ...]:
        raise RuntimeError("PROTECTED_TEMPLATE_SCHEMA_UNRESOLVED")


__all__ = ["ELIGIBLE_PROFILE_QUERY", "PIN_VERIFY_QUERY", "READ_ONLY_MAPPING_PROBE", "ReadOnlySupabaseAdapter"]
