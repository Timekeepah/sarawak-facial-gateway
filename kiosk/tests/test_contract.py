from __future__ import annotations

from app.contracts import CANONICAL_CONFIG_NAMES, CANONICAL_SHARED_FIELDS, CANONICAL_STATUS_FAMILIES
from pathlib import Path


def test_locked_contract_counts_and_unique_values():
    assert len(CANONICAL_SHARED_FIELDS) == 22
    assert len(CANONICAL_CONFIG_NAMES) == 18
    values = [value for family in CANONICAL_STATUS_FAMILIES.values() for value in family]
    assert len(values) == 32
    assert len(set(values)) == 32


def test_audit_event_types_remain_unresolved():
    assert "audit_event_type" in CANONICAL_SHARED_FIELDS
    assert "audit_event_type" not in CANONICAL_STATUS_FAMILIES


def test_inactive_thresholds_have_no_default_values():
    from app.settings import Settings

    settings = Settings()
    assert settings.sface_ambiguity_margin is None
    assert settings.pad_accept_threshold is None
    assert settings.pad_reject_threshold is None
    assert settings.sface_match_threshold == 0.363


def test_example_environment_uses_exact_locked_configuration_surface():
    root = Path(__file__).resolve().parents[2]
    names = {
        line.split("=", 1)[0]
        for line in (root / "kiosk/config/kiosk.env.example").read_text(encoding="utf-8").splitlines()
        if line and not line.startswith("#")
    }
    assert names == CANONICAL_CONFIG_NAMES
