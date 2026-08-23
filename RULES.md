# SFG Non-Negotiable Rules

1. Preserve the accepted proposal scope. SFG is a standalone, optional identity-and-access layer; do not import predecessor-project scope or invent functionality.
2. Use one compatible SFG Shared Biometric Core and one compatible SFace template space across assisted enrolment and kiosk verification. Preserve model/version, preprocessing, template format, and comparison-policy compatibility.
3. Face match alone never authorizes. A mandatory correct PIN remains a separate factor before authorization and simulated access.
4. Fail closed. Missing, uncertain, rejected, ambiguous, or error biometric/security states never become success.
5. Keep SFG opt-in and authentication-limited. Store protected templates rather than raw face photographs; perform no continuous identification, surveillance, or tracking; preserve assisted alternatives.
6. Never place secrets, raw face data, actual `facial_template` values/payloads, plaintext `pin` values, PIN verifiers, candidate identities, similarity/PAD scores, or protected credentials in Git, frontend output, normal logs, docs, screenshots, public errors, or prompts.
7. Do not silently rename shared fields/statuses/configuration or replace proposal-named technology. Contract changes require documented impact, affected-owner approval, a version update, and verification evidence.
8. Make only truthful, evidence-based claims. A visual appearance, AI summary, copied threshold, or unobserved result is not proof.
9. Supabase/PostgreSQL remains the selected supporting persistence behind the trusted boundary; it is not a product feature.
10. FastAPI remains the proposal-named trusted backend framework and owns final matching orchestration, PIN verification, authorization, safe responses, and audit creation.
11. Vercel is team-approved deployment infrastructure, not a product feature; final topology remains unresolved until proven.
12. OpenClaw, Sol, Luna, and optional Ox Alpha are kiosk-workstream tooling only, never SFG runtime features or an automatic team-wide requirement.
