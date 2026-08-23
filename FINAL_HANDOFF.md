# SFG Final Integration Handoff

Status: integration in progress on 24 August 2026 MYT. This document records
verified evidence only; it is not yet a completion claim.

## Git preservation receipt

- Frozen biometric baseline: `37bbbf64ecb79bb2d8598ea3c3a0243b33e7ef31`
- Registration integration base: `98ad03f48a337a0fda58464f498006e6ad653e6a`
- Kiosk backup: `feature/kiosk-v1` at
  `9bd47ae2761d692e1aace673373da2d4cc2ffd2c`, pushed to origin
- Final integration branch: `integration/final-demo`, created from the
  registration base and pushed to origin before integration changes
- Main remains unchanged until every final acceptance gate passes

## Fixed prototype rulings

- `PIN_MAX_ATTEMPTS=3`
- `SESSION_TIMEOUT_SECONDS=90`
- audit event type `SERVICE_ACCESS_DECISION`
- protected-template encryption version `sfg-aesgcm-v1`
- demo kiosk `SFG-KIOSK-001` / `Kiosk UTC`
- one shared Supabase project: `oxpvsblgjrvfbrbaluxp`

## Pending evidence

Platform sanitation/import, trusted registration integration, protected database
migration, shared-population enrolment and kiosk verification, live deployment,
and final end-to-end evidence remain pending.
