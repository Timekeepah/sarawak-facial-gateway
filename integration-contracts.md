# SFG Integration Contract

**Contract version:** 1.2
**Status:** Locked team integration baseline
**Product authority:** Accepted final SFG proposal; exact programming names are team integration vocabulary and are not claimed as proposal-authored terminology.

## Contract and Trust Boundary

The complete current cross-team contract contains exactly **22 shared variables**, **32 allowed status values**, and **18 canonical configuration names**. External fields are case-sensitive snake_case; statuses use the exact uppercase values below. Internal names may differ only behind an explicitly documented serializer/database mapping reviewed by affected owners.

The trusted logical boundary is kiosk/registration frontend → approved API → FastAPI/trusted backend → biometric matcher and Supabase/PostgreSQL protected persistence. Frontends render safe states and gather transient inputs but never make final face, PIN, authorization, or audit decisions and never hold privileged database credentials. FastAPI validates session/order, orchestrates server-side comparison against enrolled template data according to the final matching architecture, verifies PIN, authorizes, produces trusted IDs/timestamps, returns minimum safe data, and writes safe audit events. Supabase/PostgreSQL is selected supporting persistence behind FastAPI; the exact backend connection method and physical schema remain unresolved.

The SFG Shared Biometric Core must keep enrolment and kiosk in one compatible SFace template space: compatible model/version, preprocessing, template format, and comparison policy. PaddleOCR assists authorised-counter document capture only; its exact depth is a build decision, and it neither authenticates a citizen nor proves document authenticity.

## Shared Variables — 22 Canonical Definitions

### Variable 01: `citizen_id`

- **Source classification:** PROPOSAL-DERIVED INTEGRATION CONCEPT
- **Type/category:** Opaque unique ID. **Purpose:** Stable internal reference to one enrolled citizen/account. **Lock:** Name and meaning locked; concrete ID format unresolved.
- **Producer / consumers:** Trusted backend/database; consumed by backend, registration, matcher, authorization, and audit, with kiosk exposure only when genuinely required.
- **Frontend responsibility/exposure:** Do not display; hold transiently only if the API requires it.
- **Backend/CV responsibility:** Backend uses it as authoritative linkage for template, PIN verifier, and access decision; CV must not infer identity from the identifier.
- **Database persistence/mapping:** Persist in the protected citizen record and use as the internal relationship key; internal column names require documented mapping.
- **Security/privacy:** Personal-data identifier; keep out of public copy, URLs, screenshots, and unnecessary logs.

### Variable 02: `citizen_display_name`

- **Source classification:** TEAM-APPROVED KIOSK UI REFINEMENT
- **Type/category:** String. **Purpose:** Minimum human-readable name for the optional identity-confirmation and success greeting. **Lock:** Name/meaning locked; actual values are protected profile data.
- **Producer / consumers:** Trusted backend/database from the enrolled profile; consumed by registration UI, backend, and kiosk UI only after policy permits.
- **Frontend responsibility/exposure:** Display only when required and clear on reset, denial, cancellation, or timeout.
- **Backend/CV responsibility:** Backend releases only minimum approved identity data after the allowed match state; CV does not produce it.
- **Database persistence/mapping:** Persist once in the protected citizen profile; do not duplicate into every event absent an approved snapshot requirement.
- **Security/privacy:** Personally identifiable information; minimum disclosure only.

### Variable 03: `session_id`

- **Source classification:** TEAM-APPROVED INTEGRATION ADDITION
- **Type/category:** Opaque unique ID. **Purpose:** Identify one enrolment or kiosk verification interaction. **Lock:** Name/meaning locked; format unresolved.
- **Producer / consumers:** Trusted backend; consumed by frontend, CV orchestration, backend, and database/audit.
- **Frontend responsibility/exposure:** Transient reference only; never proof of authorization.
- **Backend/CV responsibility:** Backend enforces ordering, expiry, retry, and final state; CV associates safe processing results with the validated session.
- **Database persistence/mapping:** Persist only as needed for session/audit traceability.
- **Security/privacy:** Must be suitable and unguessable for its role and validated server-side.

### Variable 04: `correlation_id`

- **Source classification:** TEAM-APPROVED INTEGRATION ADDITION
- **Type/category:** Opaque unique ID. **Purpose:** Link API, CV, database, and error activity without sensitive payload logging. **Lock:** Name/meaning locked; format unresolved.
- **Producer / consumers:** Trusted backend; consumed by backend, CV wrapper, safe operational logs, audit, and integration troubleshooting.
- **Frontend responsibility/exposure:** May be returned as a support reference; never authorization.
- **Backend/CV responsibility:** Use only for safe cross-component tracing.
- **Database persistence/mapping:** Optional safe audit/log metadata; never the citizen identity.
- **Security/privacy:** Never attach raw face, template, PIN, candidate, score, or secret data.

### Variable 05: `template_id`

- **Source classification:** TEAM-APPROVED INTEGRATION ADDITION
- **Type/category:** Opaque unique ID. **Purpose:** Reference one stored encrypted enrolled-template record. **Lock:** Name/meaning locked; format unresolved.
- **Producer / consumers:** Trusted backend/database; consumed by biometric backend and database, with registration normally receiving only completion status.
- **Frontend responsibility/exposure:** Normally absent and never displayed.
- **Backend/CV responsibility:** Backend resolves eligible protected templates; CV/core supplies compatibility metadata required for validation.
- **Database persistence/mapping:** Persist with citizen linkage, template state, and approved compatibility metadata.
- **Security/privacy:** Backend-only biometric-record reference.

### Variable 06: `enrolment_status`

- **Source classification:** PROPOSAL-DERIVED INTEGRATION CONCEPT
- **Type/category:** Controlled enum. **Purpose:** Overall assisted-enrolment state/outcome. **Lock:** Name, meaning, and allowed values locked.
- **Producer / consumers:** Trusted enrolment backend; consumed by registration UI, backend, database, and integration checks.
- **Frontend responsibility/exposure:** Map to safe human wording without embedded document, face, or PIN data.
- **Backend/CV responsibility:** Backend owns authoritative transitions; CV returns only supporting safe statuses.
- **Database persistence/mapping:** Persist current/final state as required.
- **Security/privacy:** Never embed sensitive payloads in status or messages.

### Variable 07: `consent_status`

- **Source classification:** PROPOSAL-DERIVED INTEGRATION CONCEPT
- **Type/category:** Controlled enum. **Purpose:** Record whether biometric consent is granted, withdrawn, or required. **Lock:** Name, meaning, and values locked.
- **Producer / consumers:** Registration flow with trusted-backend confirmation; consumed by enrolment, use/matching policy, database, and audit.
- **Frontend responsibility/exposure:** Show clear wording and never fabricate consent.
- **Backend/CV responsibility:** Backend prevents enrolment/use without valid consent; CV processing must not bypass this gate.
- **Database persistence/mapping:** Persist consent lifecycle evidence under the approved schema.
- **Security/privacy:** Sensitive personal/legal metadata with minimum access.

### Variable 08: `template_status`

- **Source classification:** TEAM-APPROVED INTEGRATION ADDITION
- **Type/category:** Controlled enum. **Purpose:** State whether an enrolled template is active or revoked. **Lock:** Name, meaning, and values locked.
- **Producer / consumers:** Trusted backend/database; consumed by matcher, consent/enrolment lifecycle, and database.
- **Frontend responsibility/exposure:** Normally hidden; only safe approved wording if ever required.
- **Backend/CV responsibility:** Backend/matcher excludes revoked templates.
- **Database persistence/mapping:** Persist beside the protected encrypted template.
- **Security/privacy:** Backend-only biometric metadata.

### Variable 09: `capture_status`

- **Source classification:** PROPOSAL-DERIVED INTEGRATION CONCEPT
- **Type/category:** Controlled enum. **Purpose:** Safe result of camera/face-capture readiness or failure. **Lock:** Name, meaning, and values locked.
- **Producer / consumers:** Kiosk/registration CV capture module; consumed by frontend state and trusted backend/CV orchestration.
- **Frontend responsibility/exposure:** Map to safe guidance such as position one face or camera unavailable.
- **Backend/CV responsibility:** Never treat a non-ready or error result as success.
- **Database persistence/mapping:** Do not persist raw frames; safe status may be retained only if required for audit/diagnostics.
- **Security/privacy:** No frames, landmarks, or diagnostic images in responses/logs.

### Variable 10: `liveness_status`

- **Source classification:** PROPOSAL-DERIVED INTEGRATION CONCEPT
- **Type/category:** Controlled enum. **Purpose:** Safe Silent Face PAD/liveness assessment. **Lock:** Name, meaning, and values locked.
- **Producer / consumers:** Trusted CV/PAD module; consumed by backend authorization flow and safe frontend state.
- **Frontend responsibility/exposure:** Show generic retry/denial guidance, never model scores.
- **Backend/CV responsibility:** Only the locked live value satisfies the gate; uncertain/error/reject fail closed.
- **Database persistence/mapping:** Optional safe event/session state; spoof imagery is not stored by default.
- **Security/privacy:** Never expose raw images or PAD scores.

### Variable 11: `match_status`

- **Source classification:** PROPOSAL-DERIVED INTEGRATION CONCEPT
- **Type/category:** Controlled enum. **Purpose:** Safe server-side SFace comparison result. **Lock:** Name, meaning, and values locked.
- **Producer / consumers:** Trusted backend biometric matcher; consumed by backend state and kiosk safe-response state.
- **Frontend responsibility/exposure:** Receive status and approved display fields only; never candidates or scores.
- **Backend/CV responsibility:** A confirmed match identifies an eligible account but never authorizes; apply final approved matching architecture and compatibility checks.
- **Database persistence/mapping:** Optional session/audit state; similarity internals are not public/shared fields.
- **Security/privacy:** No rankings, candidate lists, templates, or similarity scores in UI/logs.

### Variable 12: `identity_confirmation_status`

- **Source classification:** TEAM-APPROVED KIOSK UI REFINEMENT
- **Type/category:** Controlled enum. **Purpose:** Optional post-match “Is this you?” refinement. **Lock:** Name, meaning, and values locked; feature activation remains secondary.
- **Producer / consumers:** Kiosk user action validated by backend/session logic; consumed by kiosk state and authorization flow.
- **Frontend responsibility/exposure:** Required shows prompt, confirmed enables PIN, rejected clears identity/capture and resets.
- **Backend/CV responsibility:** When enabled, backend must not treat missing/rejected confirmation as authorization; CV is cleared/reset as directed.
- **Database persistence/mapping:** Session/audit metadata only if required; never a biometric score.
- **Security/privacy:** Clear display name and temporary capture on rejection/reset; it never replaces PIN.

### Variable 13: `pin_status`

- **Source classification:** PROPOSAL-DERIVED INTEGRATION CONCEPT
- **Type/category:** Controlled enum. **Purpose:** Safe result of mandatory PIN second-factor verification. **Lock:** Name, meaning, and values locked.
- **Producer / consumers:** Trusted backend PIN-verification service; consumed by safe kiosk response, authorization, and audit.
- **Frontend responsibility/exposure:** Show generic accepted/retry/locked wording; never echo PIN.
- **Backend/CV responsibility:** Only the accepted status satisfies the PIN gate; enforce attempt/lock policy server-side; CV has no PIN access.
- **Database persistence/mapping:** Persist protected verifier/lock state only, never plaintext.
- **Security/privacy:** Never log the PIN or expose verification internals.

### Variable 14: `authorization_status`

- **Source classification:** PROPOSAL-DERIVED INTEGRATION CONCEPT
- **Type/category:** Controlled enum. **Purpose:** Final trusted decision that the complete authentication policy passed or failed. **Lock:** Name, meaning, and values locked.
- **Producer / consumers:** Trusted backend authorization logic; consumed by kiosk UI, audit/database, and simulated access service.
- **Frontend responsibility/exposure:** Display only the safe final decision; never derive or override it.
- **Backend/CV responsibility:** Grant only after every active gate, including mandatory PIN, passes in the same valid session.
- **Database persistence/mapping:** Persist in the access/audit record.
- **Security/privacy:** Face match alone is insufficient and frontend decisions are untrusted.

### Variable 15: `service_access_status`

- **Source classification:** PROPOSAL-DERIVED INTEGRATION CONCEPT
- **Type/category:** Controlled enum. **Purpose:** Outcome of the single simulated public-service/facility access event. **Lock:** Name, meaning, and values locked.
- **Producer / consumers:** Trusted backend after authorization; consumed by kiosk UI and audit/database.
- **Frontend responsibility/exposure:** Display only a safe access result.
- **Backend/CV responsibility:** Grant requires the locked authorization-granted state; CV cannot produce access decisions.
- **Database persistence/mapping:** Persist as the auditable simulated outcome.
- **Security/privacy:** A specific access event, not continuous tracking.

### Variable 16: `kiosk_id`

- **Source classification:** TEAM-APPROVED INTEGRATION ADDITION
- **Type/category:** Stable unique string/opaque ID. **Purpose:** Permanently distinguish the kiosk/device instance producing an event. Example: `SFG-KIOSK-001`. **Lock:** Name/meaning locked; real IDs unresolved.
- **Producer / consumers:** Provisioned system/backend/database configuration; consumed by kiosk requests, backend validation, and audit/database.
- **Frontend responsibility/exposure:** May be public configuration but is not a credential and need not be displayed.
- **Backend/CV responsibility:** Backend validates it against an approved active kiosk; CV does not treat it as authentication.
- **Database persistence/mapping:** Persist in the kiosk registry and event relationships.
- **Security/privacy:** Stable internal identity, distinct from the display label; never authenticate a kiosk with this alone.

### Variable 17: `kiosk_name`

- **Source classification:** TEAM-APPROVED KIOSK UI REFINEMENT
- **Type/category:** String. **Purpose:** Human-readable kiosk label. Example: `Kiosk UTC`. **Lock:** Name/meaning locked; label values may change or duplicate.
- **Producer / consumers:** Trusted system/backend/database configuration; consumed by kiosk UI, backend, and approved audit/report display.
- **Frontend responsibility/exposure:** May display on kiosk identity/success surfaces.
- **Backend/CV responsibility:** Backend returns the authoritative current label for the stable kiosk identifier; CV does not use it.
- **Database persistence/mapping:** Persist once in kiosk registry; events normally reference the stable identifier.
- **Security/privacy:** May be public; it is neither unique identity nor credential. No separate kiosk-location shared field is currently authorized.

### Variable 18: `verification_completed_at`

- **Source classification:** TEAM-APPROVED INTEGRATION ADDITION
- **Type/category:** ISO 8601 timestamp with explicit timezone. **Purpose:** Trusted backend/server time when successful verification and authorization complete. **Lock:** Name/meaning locked; actual values generated at runtime.
- **Producer / consumers:** Trusted backend/server clock; consumed by success UI, audit/database, and integration verification.
- **Frontend responsibility/exposure:** Display the returned backend value; never submit local display-clock time as truth.
- **Backend/CV responsibility:** Generate only at the approved successful verification/authorization completion point; CV/browser cannot set or override it.
- **Database persistence/mapping:** Persist in the successful access/audit event; no additional shared audit timestamp is added merely for completeness.
- **Security/privacy:** Reject backdated or client-supplied overrides.

### Variable 19: `audit_event_id`

- **Source classification:** TEAM-APPROVED INTEGRATION ADDITION
- **Type/category:** Opaque unique ID. **Purpose:** Uniquely reference one auditable SFG event. **Lock:** Name/meaning locked; format unresolved.
- **Producer / consumers:** Trusted backend/database; consumed by backend, database/audit, and safe verification/support tooling.
- **Frontend responsibility/exposure:** Optional safe reference; never authorization.
- **Backend/CV responsibility:** Backend generates it for events written under approved policy; CV does not create events.
- **Database persistence/mapping:** Primary event reference.
- **Security/privacy:** Event payload excludes raw faces, templates, plaintext PIN/PIN verifier, candidates, scores, and secrets.

### Variable 20: `audit_event_type`

- **Source classification:** TEAM-APPROVED INTEGRATION ADDITION
- **Type/category:** Controlled enum. **Purpose:** Canonical safe category of an audit event. **Lock:** Field name and meaning locked; exact allowed values are **UNRESOLVED**.
- **Producer / consumers:** Trusted backend; consumed by database/audit and integration verification.
- **Frontend responsibility/exposure:** Normally hidden; may map to approved safe copy only.
- **Backend/CV responsibility:** Backend must reject arbitrary client free text; the smallest controlled value set requires build-day contract-owner approval before implementation.
- **Database persistence/mapping:** Persist with the event ID after the allowed value set is approved.
- **Security/privacy:** Values describe safe event categories, not biometric internals. No values are invented in this contract.

### Variable 21: `facial_template`

- **Source classification:** PROPOSAL-DERIVED INTEGRATION CONCEPT
- **Type/category:** Version-compatible SFace mathematical representation. **Purpose:** Enrolled template or fresh probe for trusted comparison. **Lock:** Name/meaning locked; serialization, model/version, and metadata unresolved.
- **Producer / consumers:** Shared biometric core/SFace; consumed only by trusted biometric backend, with database receiving only the encrypted enrolled form.
- **Frontend responsibility/exposure:** Never display, inspect, log, cache, or persist beyond required protected transient processing.
- **Backend/CV responsibility:** Validate model/version/format compatibility; protect transmission; clear fresh probes after use.
- **Database persistence/mapping:** Store only encrypted enrolled form; do not persist routine fresh probes.
- **Security/privacy:** Sensitive biometric data; never Git, prompts/chat, screenshots, analytics, normal logs, public errors, or model packages.

### Variable 22: `pin`

- **Source classification:** PROPOSAL-DERIVED INTEGRATION CONCEPT
- **Type/category:** Citizen-entered string. **Purpose:** Mandatory personal second-factor input during setup or verification. **Lock:** Name/meaning locked; policy values unresolved.
- **Producer / consumers:** Citizen through authorised registration UI or kiosk UI; consumed only by trusted backend PIN setup/verification.
- **Frontend responsibility/exposure:** Mask, hold transiently, and clear immediately after use/reset/error; never echo.
- **Backend/CV responsibility:** Receive over protected transport, create/verify an approved one-way verifier, never log or return; CV has no access.
- **Database persistence/mapping:** Never store plaintext; persist only an approved one-way verifier and required lock state.
- **Security/privacy:** Secret authentication data; never logs, analytics, screenshots, prompts/chat, Git, debug traces, or public errors.

## Allowed Status Values — 32 Exact Values

These uppercase values are locked; they must not be renamed, lowercased, merged, or reinterpreted.

- **`enrolment_status` (4):** `ENROLMENT_STARTED`, `ENROLMENT_COMPLETED`, `ENROLMENT_FAILED`, `ENROLMENT_CANCELLED`
- **`consent_status` (3):** `CONSENT_GRANTED`, `CONSENT_WITHDRAWN`, `CONSENT_REQUIRED`
- **`template_status` (2):** `TEMPLATE_ACTIVE`, `TEMPLATE_REVOKED`
- **`capture_status` (5):** `CAPTURE_READY`, `NO_FACE`, `MULTIPLE_FACES`, `INVALID_CAPTURE`, `CAMERA_ERROR`
- **`liveness_status` (4):** `PAD_LIVE`, `PAD_REJECT`, `PAD_UNCERTAIN`, `PAD_ERROR`
- **`match_status` (4):** `MATCH_CONFIRMED`, `NO_MATCH`, `AMBIGUOUS_MATCH`, `MATCH_ERROR`
- **`identity_confirmation_status` (3):** `IDENTITY_CONFIRMATION_REQUIRED`, `IDENTITY_CONFIRMED`, `IDENTITY_REJECTED`
- **`pin_status` (3):** `PIN_ACCEPTED`, `PIN_REJECTED`, `PIN_LOCKED`
- **`authorization_status` (2):** `AUTHORIZATION_GRANTED`, `AUTHORIZATION_DENIED`
- **`service_access_status` (2):** `SERVICE_ACCESS_GRANTED`, `SERVICE_ACCESS_DENIED`

Critical semantics: PAD uncertainty/error/rejection fails closed. A confirmed face match identifies an account but is not authorization. Optional identity confirmation never replaces the mandatory accepted PIN. Authorization requires every active gate in the same valid session, and service access can be granted only after authorization is granted. Exact values for the audit-event category remain unresolved and are not part of these 32 values.

## Canonical Configuration Names — 18 Exact Names

Names are locked; real values must not be fabricated. No environment file is authorized by this contract materialization.

1. **`APP_ENV`** — backend runtime mode; non-secret; value TBD at environment setup.
2. **`API_BASE_URL`** — frontend-safe base URL for the approved FastAPI boundary; value TBD at integration/deployment.
3. **`PUBLIC_APP_URL`** — public/demo application origin where required; value TBD at deployment.
4. **`CORS_ALLOWED_ORIGINS`** — backend-only exact allowed browser origins; value TBD from actual origins; unrestricted wildcard requires explicit security approval.
5. **`LOG_LEVEL`** — backend/runtime log verbosity; value TBD; sensitive payload logging remains forbidden at every level.
6. **`DATABASE_URL`** — backend/database secret for the selected Supabase/PostgreSQL persistence route; value TBD after connection-method approval.
7. **`YUNET_MODEL_PATH`** — shared-core YuNet asset path; value TBD on the target environment.
8. **`SFACE_MODEL_PATH`** — shared-core SFace asset path; value TBD on the target environment.
9. **`PAD_MODEL_DIR`** — Silent Face PAD model-assets directory; value TBD on the target environment.
10. **`SFACE_MATCH_THRESHOLD`** — trusted matcher acceptance threshold; TBD from prototype evidence, never copied and claimed as validated.
11. **`SFACE_AMBIGUITY_MARGIN`** — conditionally applicable only if the final matching architecture uses 1:N ambiguity handling; reserving the name does not force 1:N; value TBD from evidence only if selected.
12. **`PAD_ACCEPT_THRESHOLD`** — conditionally applicable only if the selected PAD implementation exposes compatible scalar-threshold semantics; value TBD from target-camera evidence if supported; the name does not force a scalar model.
13. **`PAD_REJECT_THRESHOLD`** — same scalar-semantics condition; if both thresholds apply, intermediate/uncertain results fail closed; value TBD from evidence if supported.
14. **`BIOMETRIC_TEMPLATE_ENCRYPTION_KEY`** — trusted backend/biometric secret protecting enrolled templates at rest; generated/managed outside Git, frontend, docs, screenshots, logs, and prompts/chat.
15. **`PIN_MAX_ATTEMPTS`** — trusted backend attempt/lock policy; value requires human/security decision.
16. **`SESSION_TIMEOUT_SECONDS`** — trusted backend maximum session duration; value requires an accessibility/security decision.
17. **`PADDLEOCR_LANG`** — authorised-registration OCR language/model setting; TBD from the actual demo document and supported model.
18. **`PADDLEOCR_MODEL_DIR`** — authorised-registration OCR model-assets directory; value TBD on the target environment.

The exact Supabase backend connection method is unresolved. Provider-specific or deployment-specific canonical names must not be invented until a proven cross-team need passes change control. Vercel remains deployment infrastructure, not a product feature, and the final FastAPI hosting topology is unresolved.

## Database and Audit Persistence Boundary

This contract defines logical records, not SQL, physical tables, columns, migrations, indexes, or access-control implementation:

1. Protected citizen/profile record with internal citizen reference, minimum display name, and consent linkage.
2. Protected biometric-template record with template reference, citizen linkage, encrypted enrolled template, active/revoked state, and approved compatibility metadata.
3. Protected PIN-verifier record with citizen linkage, approved one-way verifier, and attempt/lock state; never plaintext PIN.
4. Kiosk registry with stable unique kiosk identity, human-readable kiosk label, and approved active state.
5. Session/attempt record as required with session/correlation references, safe status/expiry/attempt state, and no raw capture, fresh probe, or plaintext PIN.
6. Audit/service-access event with event reference, controlled event category once approved, session/correlation references, legitimate citizen linkage where identified, stable kiosk linkage, trusted completion time for successful completion, authorization result, and simulated service-access result.

The minimum successful auditable relationship links the citizen, stable kiosk, trusted completion time, granted authorization, granted service access, and event reference. Display names normally resolve from protected profile/registry records instead of being duplicated into every event. Call the record an **auditable verification/access event** or **access-history event**, never user tracking.

Every audit/log record excludes raw face images/frames, facial templates/fresh probes, plaintext PIN/PIN verifier, candidate identity lists, similarity/PAD scores unless a separate protected research record is explicitly approved, database/encryption/service-role secrets, and citizen-facing stack traces.

## Contract Change Control

No workstream may silently rename or reinterpret a shared field, add an external alias, change an enum value, alter the face-then-mandatory-PIN authorization order, change biometric/template compatibility, move trusted decisions into the frontend, expose secrets/sensitive data, replace a proposal-named technology, or add shared API/database fields for convenience.

A proposed change must record:

1. Exact change and reason.
2. Source/authority.
3. Affected producers.
4. Affected consumers.
5. Frontend impact.
6. Backend/CV impact.
7. Database/migration impact.
8. Privacy/security impact.
9. Compatibility/test impact.
10. Approval from every affected human owner.
11. Contract-version update.
12. Post-implementation verification evidence.

Until all steps are approved, the existing v1.2 contract remains authoritative.

## Explicitly Unresolved Contract Inputs

- Exact controlled values for the audit-event category field.
- Final matching architecture, calibrated match threshold, and whether 1:N ambiguity handling is used; the ambiguity-margin configuration applies only if 1:N is selected.
- Whether the selected PAD exposes compatible scalar-threshold semantics; PAD threshold configurations apply only if it does.
- Exact model assets/versions/checksums, serialization, and compatibility metadata.
- Supabase connection method, physical schema/access controls, and API shapes.
- PIN-attempt and session-timeout policies, deployment URLs/origins/topology, OCR model/language, target hardware/camera/runtime, human owners/backups, and evidence-dependent UI refinements.
