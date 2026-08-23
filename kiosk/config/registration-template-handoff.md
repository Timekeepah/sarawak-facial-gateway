# Registration-to-kiosk protected template handoff

This is an internal trusted-backend handoff, not an expansion of Integration
Contract v1.2. It requires registration-owner approval before the review-only SQL
draft is applied.

Registration must use the exact frozen `SFGRegistrationCore.biometric` pipeline,
serialize its compatible SFace template with the frozen core primitive, and pass
the plaintext 512-byte payload only within trusted backend memory. The trusted
backend encrypts it with `BIOMETRIC_TEMPLATE_ENCRYPTION_KEY` and writes:

- canonical `template_id`, `citizen_id`, and `template_status`;
- internal `encrypted_payload`, AES-GCM `nonce`, `encryption_version`, and the
  unchanged frozen compatibility fingerprint.

The kiosk read adapter joins the same `profiles.id -> citizen_id` population and
loads only `ENROLMENT_COMPLETED`, `CONSENT_GRANTED`, `TEMPLATE_ACTIVE` records.
It never reads the legacy plaintext/vector `face_templates.embedding` path. The
browser never receives any template, candidate identity, fingerprint, or score.

The current registration-core workstream exposes the compatible biometric
pipeline but does not yet implement this writer, shared PIN setup, or persistence.
The current live Supabase project does not contain the proposed private table.
The encryption-version identifier is also not yet approved; the adapter requires
that value by trusted constructor injection and fails before database access when
it is absent. These facts are integration blockers, not permission to create a
kiosk-only population or silently fall back to legacy embeddings.
