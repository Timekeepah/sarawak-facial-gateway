# MAD scratch database tests

Run as an unprivileged user from the repository root. Put PostgreSQL server and client tools on PATH and install pgvector and pgcrypto for that server. Verified with PostgreSQL 17.12 and pgvector 0.8.0. Nothing connects to hosted Supabase.

```sh
bash docs/mad/db-tests/run_all.sh
```

The runner creates its own temporary PostgreSQL cluster on a private Unix socket with TCP disabled. It removes that cluster on exit. It never drops a pre-existing database. The schema fixtures implement roles, a test user ID, an object key and row security. All identities and template payloads are synthetic. Never run these test fixtures or the test bucket deletion on Supabase.

- `build.sh` alone builds two clean databases. Each gets the 16 unchanged baseline files once, including the vector index, and 001–009 twice. The 2026 files are initial installers, so their second run starts on a fresh database.
- `run_all.sh` also checks website and current completion, retry behaviour, grants, admin calls and Storage isolation. Expected refusals must match their SQLSTATE and, where specified, the exact message. Any other error fails the run.
- `before_upgrade.sql` seeds an active kiosk, a family wallet and a purchase before any proposed changes. `regression.sql` checks the upgraded database. The runner separately tests incompatible buckets and reverse-order rollback with normalised schema dumps. A fixture deletion stands in for the manual Storage API operation.
- The full suite applies [optional 010](../ENROLMENT_ACCESS.md#optional-website-retirement) twice on each of two copies. It checks refusal without opt-in or with either table populated, audit writing, fresh scans and rollback to 009.
- `undo/` includes the earlier definitions for 005–007 and the restoration script for 010. See [the approval table](../DB_COMPARISON.md) before considering rollback.

## Optional real API and PostgREST check

Activate the Python environment with the frozen API's test dependencies, put PostgREST on PATH (verified with 12.2.3), and run the following in a Git checkout.

```sh
SFG_TEST_API=1 bash docs/mad/db-tests/run_all.sh
```

The runner copies the committed API into its temporary directory, without local settings, and starts PostgREST on a private socket. Only that disposable instance uses a stand-in service role. The test scripts identification and checks the real identity lookup, PIN verification, charge, duplicate confirmation and inactive kiosk response. No camera or real user is involved. This is separate from the full API test suite.

## Regression map

| Review item | Check | Failure on the original proposal |
|---|---|---|
| 1 | `regression.sql`, `payment_api.py` | Numeric JSON led to a 503 after debit. An inactive kiosk also gave 503. |
| 2 | `enrolment.sql`, `reenrolment.sql` | The website RPC accepted missing evidence. |
| 3 | `regression.sql`, `access.sql` | A suspended account with completed flags but no templates could reactivate. |
| 4 | `regression.sql` | Missing current PIN or confirmation was accepted. |
| 5 | `build.sh`, `access.sql` | A public or unrestricted existing bucket survived the migration. |
| 6 | `regression.sql` | A suspended user's stored generation could be replaced. |
| 7 | `reenrolment.sql` | Consent retry invalidated a fresh generation. Completion replay returned the wrong refusal. |
| 8 | `regression.sql` | Either coordinate could be missing. |
| 9 | `before_upgrade.sql`, `regression.sql` | Joining the current kiosk moved an old receipt. |
| 10 | `regression.sql` | The unfiltered query returns two wallets. The corrected query selects the main one. |
