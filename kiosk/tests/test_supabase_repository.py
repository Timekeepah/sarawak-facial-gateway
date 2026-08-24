from __future__ import annotations

import pytest

from app.supabase_repository import PROTECTED_TEMPLATE_QUERY, ReadOnlySupabaseAdapter


class FakeCursor:
    def __init__(self, *, table_exists: bool, rows: list[tuple[object, ...]]):
        self.table_exists = table_exists
        self.rows = rows
        self.executed: list[str] = []

    def __enter__(self):
        return self

    def __exit__(self, *_):
        return None

    def execute(self, query: str, parameters=None):
        del parameters
        self.executed.append(query)

    def fetchone(self):
        return ("private.sfg_biometric_templates",) if self.table_exists else (None,)

    def fetchall(self):
        return self.rows


class FakeConnection:
    def __init__(self, cursor: FakeCursor):
        self._cursor = cursor

    def __enter__(self):
        return self

    def __exit__(self, *_):
        return None

    def cursor(self):
        return self._cursor


@pytest.mark.asyncio
async def test_protected_template_mapping_reads_only_eligible_contract_state():
    fingerprint = {
        "detector_model_sha256": "d",
        "pad_model_sha256": "p",
        "recognizer_model_sha256": "r",
        "landmark_order": ["right_eye", "left_eye", "nose", "right_mouth", "left_mouth"],
        "alignment_version": "sface-v1",
        "template_shape": [128],
        "template_dtype": "float32",
        "serialization_version": "sfg-template-v1",
        "comparison_metric": "cosine",
    }
    cursor = FakeCursor(table_exists=True, rows=[("template-1", "citizen-1", b"cipher", b"123456789012", fingerprint)])
    adapter = ReadOnlySupabaseAdapter(
        "unused",
        lambda _: FakeConnection(cursor),
        approved_encryption_version="test-approved-v1",
    )

    records = await adapter.load_eligible_templates()

    assert records[0].template_id == "template-1"
    assert records[0].citizen_id == "citizen-1"
    assert records[0].ciphertext == b"cipher"
    assert "TEMPLATE_ACTIVE" in PROTECTED_TEMPLATE_QUERY
    assert "ENROLMENT_COMPLETED" in PROTECTED_TEMPLATE_QUERY
    assert "CONSENT_GRANTED" in PROTECTED_TEMPLATE_QUERY
    assert "embedding" not in PROTECTED_TEMPLATE_QUERY


@pytest.mark.asyncio
async def test_missing_protected_template_schema_fails_closed():
    adapter = ReadOnlySupabaseAdapter(
        "unused",
        lambda _: FakeConnection(FakeCursor(table_exists=False, rows=[])),
        approved_encryption_version="test-approved-v1",
    )

    with pytest.raises(RuntimeError, match="PROTECTED_TEMPLATE_SCHEMA_UNAVAILABLE"):
        await adapter.load_eligible_templates()


@pytest.mark.asyncio
async def test_unapproved_encryption_version_fails_before_database_access():
    connected = False

    def connect(_: str):
        nonlocal connected
        connected = True
        raise AssertionError("database must not be reached")

    adapter = ReadOnlySupabaseAdapter("unused", connect)

    with pytest.raises(RuntimeError, match="PROTECTED_TEMPLATE_POLICY_UNRESOLVED"):
        await adapter.load_eligible_templates()
    assert connected is False
