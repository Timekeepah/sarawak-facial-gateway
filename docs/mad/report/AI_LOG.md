# AI tool log (plain record, for report section 6)

Facts only, written at the time. Members add their own lines for tools they use. "Modified by" is left for the member who used the output.

| Date | Tool and version | Who asked | What it did | Where the output went | Modified by |
|---|---|---|---|---|---|
| 1 Jan 2027 | Claude (Claude Code, Sonnet 5.5), claude.ai project thread | Aleef | Read the MAD brief, the lecturer's report template and the course briefing; read the group repo and read-only queried the live database; drafted `docs/mad/CONTRACT.md`, `TRACEABILITY.md`, `DB_COMPARISON.md`, `DEV_ENROLMENT_PROPOSAL.md`, `FACE_TEST_SHEET.md`, the report skeleton, two check scripts and four SQL migration files; built and ran tests for the migrations on a local scratch database | Branch `mad/contract-db` | [Aleef: to state what was reviewed, changed or rejected] |
| 1 Jan 2027 | A second Claude agent (general-purpose, same session) | Claude, on the brief's instruction for an independent review | Reviewed the four migrations for security and harm to existing data and reported 11 findings, which were then fixed or listed as open | Fixes in the migration files; open findings in the report to Aleef | Findings were checked by the first agent against the SQL before acting |

## Limits of this log
- It covers this work thread only. Other AI use (the group's other chats, ChatGPT, Antigravity, design tools) is not recorded here and must be added by whoever used them.
- No AI output has been placed in the report as final prose. The skeleton contains headings and facts taken from files.
- Statements about the face scan come from reading the code, not from running it on real faces.
