"""Explicit contract-to-database mapping. Database-local names never escape this module."""

DATABASE_TO_CANONICAL = {
    "profiles.id": "citizen_id",
    "profiles.full_name": "citizen_display_name",
    "kiosks.id": "kiosk_id",
    "kiosks.kiosk_name": "kiosk_name",
    "face_templates.id": "template_id",
    "verification_sessions.matched_user": "citizen_id",
}

QUARANTINED_DATABASE_SURFACES = frozenset(
    {
        "family_members", "wallets", "transactions", "merchant_name", "merchant_location",
        "face_only", "sfg_charge_wallet", "sfg_user_transfer_to_family", "embedding", "capture_pose",
    }
)
