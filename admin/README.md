# SFG web admin

A standalone staff demo for Sarawak Facial Gateway. It uses the citizen web app’s React 19.2.8, React Router 7.18.2, Vite 8.2.2, TypeScript 7.0.2, Vitest 4.1.11 and supabase-js 2.112.3 versions. Use Node 22.12+ or Node 24 with npm.

## Run locally

From the repository root, run

```sh
cd admin
npm ci
npm run dev
```

Open the local address printed by Vite. Select **Sign in as demo admin**. No account, network service or credentials are needed. This demo has no access controls suitable for deployment with real records. Use sample values only.

- **Overview** shows totals, the latest purchases, kiosk availability and a seven or fourteen day chart. Tab to a chart point for its amount. The fixed sample date is 1 January 2027 in Kuching. Payments today counts purchase attempts. Collected today and the chart include only completed purchases, summed in sen.
- **Users** shows anonymous IDs, registration dates, enrolment and account status. Search by ID or filter by status.
- **Kiosks** supports search, filters, adding, editing and activation. Provide both coordinates in decimal degrees. New kiosks start inactive. Switching off requires confirmation. Editing keeps the current state. Changes persist in session storage across reloads and sign-out. Close the tab and start a fresh one to reset. The switch changes a demo flag only. Registering a location does not provision a payment terminal.
- **Payments** supports search by reference or kiosk and filtering by status. Historical purchases retain the sample kiosk name.
- **Profile pictures** lets staff find a submission by user ID and open a larger preview. The demo draws illustrations locally.

The side menu moves into a drawer on smaller screens. Use Tab, Shift+Tab, Enter and Space to navigate and Escape to dismiss a dialog. The exit icon next to Demo admin signs out. Hash routes support direct links on static hosting.

## Verify

Run these commands from this directory.

```sh
npm run typecheck
npm test
npm run build
npm run preview
```

Stop the preview before running browser tests. Playwright starts its own production preview on port 4173. Run `npx playwright install chromium` once or set `CHROMIUM_PATH` to an installed Chromium executable. Then run `npm run e2e`. Set `CAPTURE_DIR` to an absolute folder outside the repository for full-page desktop, tablet and phone PNGs.

The tests check session boundaries, kiosk writes and validation, aggregation, privacy of sample records, keyboard flows, page layouts, search, pagination, dialogs, errors and retry. The browser suite flags unexpected external requests.

## Connecting the backend later

`src/data/types.ts` defines the **AdminData** interface. Implement that interface in a new adapter and select it at the single export in `src/data/index.ts`. The same module reads `VITE_SUPABASE_URL` and `VITE_SUPABASE_PUBLISHABLE_KEY` from Vite. Both values would be public in a browser build. Setting them alone never activates a client. Do not put credentials or privileged values in files or Vite variables.

The draft in `docs/mad/CONTRACT.md` on `mad/contract-db` describes the staff RPCs. Before using real records, replace the demo sign-in and staff label, require an authorised Supabase session, handle expiry, and enforce authorisation on the server. Keep real data out of demo storage. Map only the display fields in this interface. Never expose identity numbers, authentication secrets or biometric data.

- Map profile, kiosk and purchase reads to staff RPCs. Translate status values, convert amounts to integer sen, resolve kiosk IDs, and honour the server’s paging limits. Local filtering and pagination currently assume complete demo lists.
- Use the kiosk upsert RPC for both edits and explicit switch changes. Preserve existing activation on ordinary edits. Agree on collision-safe kiosk ID allocation before creation.
- For the overview, distinguish all transactions from purchase attempts. The chart expects fourteen daily completed purchase totals, including zero days, in Asia/Kuching.
- Use private, authorised avatar access. Confirm the source of the submission timestamp and a way to page through only accounts with pictures. Account creation time is not a submission timestamp.

## Credits

The brand treatment and favicon come from the citizen web app. The Kuching illustration is generated artwork. Sample portraits use DiceBear Big Smile, a remix of [Custom Avatar by Ashley Seo](https://www.figma.com/community/file/881358461963645496) under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). Icons are from Lucide and Inter is bundled through Fontsource.
