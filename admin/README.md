# SFG web admin

A standalone React and TypeScript staff app. The default build uses only synthetic data. The optional Supabase build follows the admin RPCs in `docs/mad/CONTRACT.md` and the MAD migrations at `mad/contract-db` commit `0edc58d`. No migration or backend service runs as part of this app.

## Start the demo

Use Node 22.12+ or Node 24 with npm. From the repository root run

```sh
cd admin
npm ci
npm run dev
```

Open the local URL printed by Vite and choose **Sign in as demo admin**. No credentials are required. Use only fictitious input. The sign-in flag, kiosk edits, account changes and audit events stay in session storage in this tab across reloads. Sign out with the exit icon. Open a fresh tab without an opener to reset all demo changes.

## Check the assignment

| Item | Demo walkthrough |
| --- | --- |
| A1 | Select **Try non-admin account**. The page shows “This account is not an admin.” and no staff records. Then sign in as the demo admin. |
| A2 | Overview shows user counts by state, wallets, kiosk availability, transaction counts and completed purchase volume. The demo day is 1 January 2027 in Kuching. Tab to chart points for exact totals. |
| A3 | In Users, suspend USR-1248 and confirm. The row and counts update. Confirm reactivation to restore the account. Pending accounts have no state-change action. Profiles without pictures have a fallback icon. Open Profile pictures to view larger images. |
| A4 | Add a kiosk with a name, merchant and decimal latitude and longitude. Refresh and edit it. It starts inactive. Switching off requires confirmation. The map can list inactive sites with coordinates. Only an active `SFG-KIOSK-001` can take demo payments. Adding a kiosk here lists it on the map. |
| A5 | In Payments, filter Purchase from 1 through 3 January 2027. Expect 7 results, 5 if also filtering Completed. Export CSV includes every match across all pages, including text search. Dates include the entire final day in Kuching. CSV timestamps use Kuching time with a +08:00 offset. Amounts are integer sen internally and MYR in the CSV. |
| A6 | Search the audit log for USR-1248 after A3. Each confirmed change adds an ADMIN_PROFILE_STATE_CHANGED event. The viewer omits raw detail. |

Use Tab, Shift+Tab, Enter and Space to navigate and Escape to dismiss a dialog. The navigation changes from a 240 px sidebar to an icon rail below 1024 px, then a drawer below 768 px. Hash routes support direct links on static hosting.

## Tests and builds

Run from `admin/`.

```sh
npm run typecheck
npm test
npm run build
npx playwright install chromium
npm run e2e
npm run preview
```

The install step is needed once. Alternatively point `CHROMIUM_PATH` at an installed Chromium executable and skip the browser download. Playwright serves the demo build on port 4173, so stop any existing preview there first. To capture full-page PNGs and the seven-row demo export, set `CAPTURE_DIR` to an absolute directory outside the repository before running `npm run e2e`.

Vitest checks demo records, decisions simulated for kiosk payments and the mobile locator, CSV handling and mocked Supabase responses. Playwright covers sign-in, protected views, confirmations, retry, keyboard navigation, responsive layouts, filtering, downloaded CSV contents and the audit trail. These tests do not establish live policies, mobile sync or real kiosk payment enforcement.

## Optional Supabase mode

The adapter is selected in `src/data/index.ts` behind `AdminData`. Default commands always select the demo. The explicit Supabase mode requires both public build settings below. Inject them via the process environment or hosting build settings. The example file contains empty names only. Never put actual values or credentials into the repository.

| Setting | Required value |
| --- | --- |
| `VITE_SUPABASE_URL` | HTTPS project URL |
| `VITE_SUPABASE_PUBLISHABLE_KEY` | Browser publishable key only |

After the migrations and staff access are approved and provisioned, use the following commands for this mode.

```sh
npm run dev:supabase
npm run build:supabase
npm run preview -- --outDir dist-supabase
```

The builds go to `dist/` and `dist-supabase/` respectively. Rebuild after setting the environment. A missing configuration blocks staff sign-in. The staff login accepts an Auth email or the contract’s 12-digit login number, masked on screen. Auth sessions are in memory and end locally on reload. The dashboard RPC must confirm authorisation before any staff view is mounted. A rejected role or expired session clears access. The adapter uses the seven staff RPCs and signed URLs for private avatar paths. A missing upload date is omitted.

The admin does not cache private records offline. Failed reads show a retry and failed writes report an error. Check the latest server state before retrying a write after a lost connection. The list functions use offset pagination. The adapter reads every matching batch before enabling export. CSV and table share one result set, but simultaneous writes during pagination can affect the snapshot. A server-side export would be preferable at larger volumes.

## Credits

The brand treatment and favicon come from the citizen app. The Kuching illustration is generated artwork. Sample portraits use DiceBear Big Smile, a remix of [Custom Avatar by Ashley Seo](https://www.figma.com/community/file/881358461963645496) under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). Icons are from Lucide and Inter is bundled through Fontsource.
