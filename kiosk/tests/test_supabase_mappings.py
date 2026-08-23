from __future__ import annotations

from app.mappings import DATABASE_TO_CANONICAL, QUARANTINED_DATABASE_SURFACES
from app.supabase_repository import PIN_VERIFY_QUERY, READ_ONLY_MAPPING_PROBE


def test_internal_database_mappings_are_explicit():
    assert DATABASE_TO_CANONICAL["profiles.id"] == "citizen_id"
    assert DATABASE_TO_CANONICAL["profiles.full_name"] == "citizen_display_name"
    assert DATABASE_TO_CANONICAL["verification_sessions.matched_user"] == "citizen_id"


def test_read_only_adapter_does_not_depend_on_drifted_scope():
    combined = (READ_ONLY_MAPPING_PROBE + PIN_VERIFY_QUERY).lower()
    for forbidden in QUARANTINED_DATABASE_SURFACES:
        assert forbidden.lower() not in combined
    assert "crypt" in PIN_VERIFY_QUERY.lower()
