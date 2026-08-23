# Personal Vercel deployment handoff

This folder is deployment preparation, not evidence of a live deployment. The
registration workstream is intentionally absent from this isolated kiosk branch.
See `DEPLOYMENT_EVIDENCE.md` for the current authenticated-scope and packaging
probe result, and `requirements-attempt-a.txt` for the reviewable native stack.

## One-entry layout

The thin integration branch will use one personal-Hobby Vercel project:

- `/` — lightweight launcher from `landing/`
- `/registration` — stabilized teammate registration/platform
- `/kiosk` — this kiosk web app as a top-level camera page
- `/api/*` — trusted FastAPI, either local to Vercel (Attempt A) or proxied to an
  external trusted Python host (Attempt B)

Do not embed either camera flow in an iframe. Do not run `vercel link` or deploy
until `vercel whoami` and scope selection positively identify the user's personal
Hobby scope. Never select or bind `TheRookiesUTS`; `.vercel/` is ignored.

## Attempt A gate

Use the exact dependency input in `requirements-attempt-a.txt`, run
`compatibility_probe.py` in the actual deployment environment, then create a
personal-scope preview. Pass only if all frozen model hashes load, the exact
OpenCV/PyTorch/core stack starts, repeated cold/warm captures finish within the
platform limits, and no protected response/log data is exposed. A local import or
build alone is not proof.

If bundle size, native wheels, memory, model loading, cold start, or request time
fails the preview, record the evidence and stop Attempt A. Never shrink, replace,
fork, or alter the frozen mother to fit serverless.

## Attempt B

Deploy the landing and both frontends under the personal Vercel origin. Deploy the
unchanged trusted FastAPI/core to a suitable external Python host. Add a Vercel
rewrite from `/api/*` to that HTTPS backend so judges retain one primary URL. Keep
`DATABASE_URL`, service credentials, template encryption key, PIN verifiers,
templates, candidates, and scores exclusively server-side. Configure CORS to the
exact public origin; wildcard CORS is rejected.

## Required real integration proof

1. Register a consented demo citizen through the teammate platform.
2. Confirm the trusted backend maps the citizen, compatible encrypted template,
   and approved PIN verifier into Supabase project `oxpvsblgjrvfbrbaluxp`.
3. Open `/kiosk` on the public HTTPS origin and grant camera permission.
4. Capture the same participant; prove the exact frozen core matches the same
   enrolled population and advances to PIN only.
5. Prove correct PIN -> authorization -> audited simulated access -> reset.
6. Prove wrong PIN, unknown face, multiple faces, spoof/replay, expired session,
   and backend/database failure never authorize.
7. Verify hard refreshes for `/`, `/registration`, and `/kiosk`, and inspect
   browser/network/log output for protected-data leakage.

This proof is blocked until the registration workstream, protected shared template
schema, approved PIN policy, and allowed `audit_event_type` values are available.
