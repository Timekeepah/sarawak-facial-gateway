# Who can finish enrolment?

Mobile calls `sfg_complete_face_enrolment()` after the hosted three-pose capture. See [the call order](CONTRACT.md#6-face-scan-top-priority). The admin cannot activate an unfinished profile.

The August website still calls `sfg_complete_dev_enrolment()`. Migration 005 keeps that entry point and sends it through the same evidence check. Rolling back 005 would let users skip the scan.

The website also calls `sfg_record_dev_family_capture(uuid,text)` and `sfg_complete_dev_family_enrolment(uuid)`. They accept pose labels without biometric proof. Family enrolment is outside MAD. Keep this risk visible until the website and any other callers retire.

Run `bash docs/mad/checks/check_enrolment_calls.sh` with both client trees present. A source search cannot verify deployed clients or existing APKs.

## Optional website retirement

**Hold 010 while the August website is supported.** It calls all three functions in [its Supabase client](../../platform/sfg/web/src/services/supabase/index.ts). Both launchers also expect that website. Before retirement, replace the launcher dependencies, check deployed clients and jobs, and obtain Alep's separate approval. A source search alone cannot establish that a live RPC is unused.

The optional file lives outside the automatic migration directory. After 009, compare the installed objects, owners and grants with the repository and take a restorable backup. Pause writes. From the repository root, on the approved connection only, run the following as the migration owner. The setting records the operator's decision for one transaction. It cannot verify that clients have been withdrawn.

```sh
psql -X -v ON_ERROR_STOP=1 -1 -c "set local sfg.website_retired = 'on'" \
  -f platform/sfg/supabase/optional/20270101090900_mad_010_retire_website_enrolment.sql
```

010 locks both public tables and stops if either contains data. It removes the unused public template update and keeps the re-enrolment transition and freshness check. It removes only the foreign key on `audit_log.session_id`. The audit writer still supplies this nullable UUID. The protected gallery, local SQLite store, audit entries, family accounts and wallets remain untouched. Family capture and completion will be unavailable.

To restore website access after 010, keep writes paused and run once before reversing 009 or 005.

```sh
psql -X -v ON_ERROR_STOP=1 -1 -f docs/mad/db-tests/undo/restore_website_enrolment.sql
```

This recreates the empty tables, indexes, row security and grants. It restores the pre-retirement re-enrolment function, the guarded main completion from 005 and both family calls, including their pose-label risk. If any audit UUID cannot be linked, validation aborts the transaction. Stop for reconciliation and preserve the audit rows.
