from __future__ import annotations

import pytest

from app.supabase_repository import (
    AUDIT_DECISION_QUERY,
    CONFIRM_DETAILS_QUERY,
    PIN_COMPLETE_QUERY,
    PROTECTED_TEMPLATE_INSERT_QUERY,
)


def test_registration_queries_never_use_legacy_embedding_or_payment_state():
    joined = "\n".join((PROTECTED_TEMPLATE_INSERT_QUERY, PIN_COMPLETE_QUERY, AUDIT_DECISION_QUERY, CONFIRM_DETAILS_QUERY)).lower()

    assert "face_templates" not in joined
    assert "embedding" not in joined
    assert "wallet" not in joined
    assert "transaction" not in joined
    assert "face_only" not in joined
    assert "private.sfg_biometric_templates" in joined
    assert "extensions.crypt" in joined
    assert "service_access_decision" in joined
