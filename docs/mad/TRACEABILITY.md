# Traceability: brief and lecturer comments to build and demo

Sources: `MAD Group Assignment 2026.pdf` (sections 3, 4, 5) and the lecturer's comments as recorded in the 17 Dec review and the 15 Dec group chat notes. Lecturer comments are paraphrased, not quoted. The mobile and admin screens are planned. Database tests run locally. Device and hosted acceptance remain open. "Built in" uses contract IDs (`CONTRACT.md` section 3). Demo slot: Wed 6 Jan 2027, 6 PM.

## A. Compulsory brief items
| Brief item | Built in | How the demo shows it |
|---|---|---|
| 3a Secure authentication (token management, login/registration API) | F1. Supabase Auth session in secure storage; edge function `register-citizen`; RLS on every table | Register live, kill the app, reopen: still signed in. Wrong password message. Show the token is not in plain preferences |
| 3b MVVM/BLoC dashboard, reactive UI from API | F3. Cubit/BLoC per screen, state from Supabase reads and RPCs | Test an account with a family wallet. Top up MYR 10 and check that only the main wallet and its activity refresh |
| 3c Location-aware feature (GPS mapping, nearest facility locator) | F4. `sfg_list_kiosks()`, geolocator, in-app map, distance sort | Open Kiosks tab, list sorted by distance, tap for map. Turn location off: list still shows with a hint |
| 3d Interactive data submission (camera/gallery upload, form validation) | F6 (profile picture, camera or gallery, upload to `avatars`), F1 registration form validation, F2 face capture, top-up amount validation | Change the picture, show it in Storage, sign in elsewhere and it returns. Submit an invalid IC or short password and show the messages |
| 3e Local offline caching (SQLite) | F5. `sfg_receipts.db`, `kiosks_cache` | Flight mode, receipts still list with the offline banner |
| 3f Asynchronous notifications | F7. Foreground local notifications from a 20 s poll with permission and per-user deduplication | Make a kiosk payment or top-up, a notification appears |
| Web Admin backend (compulsory, 10%) | A1 to A6, folder `admin/`, admin RPCs in `mad_003` | Sign in as admin, show counts, suspend and reactivate a user, add a kiosk with coordinates, filter and export transactions, open audit log |
| Flutter Android app | `mobile/` | APK installed on a real phone at the demo |
| 4 UI/UX and front end (10%): layout decomposition, multi-device, design system | Section 4 of the contract: one theme file, Material 3, 360 and 600 dp | Show a phone and a tablet-width emulator; point to the theme file |
| 4 Production readiness and backend (10%): REST integration, offline/online, bug-free | F1 to F7, section 8 error cases, definition of done | Walk the offline and error cases; `flutter analyze` and tests green |
| 4 Technical report (10%) | `report/REPORT_SKELETON.md`, `report/AI_LOG.md` | Report PDF with the GitHub link |
| 4 Weekly progress updates (5%, 3 check-ins) | Branch and PR history on GitHub, one PR per item | Show merged PR list with reviewers |
| 4 Peer evaluation (5%) | Each member's own commits and reviews | Not a build item. Members fill their own |
| 4 Bonus: store publication | Not planned | Out of scope, say so |
| 5 Public GitHub repo (Flutter app and web admin) | `mobile/`, `admin/` | **Open decision** for Aleef: this repo is the existing public SFG repo. See report to Aleef. |
| 5 Installable APK | Built from `mobile/` with the three `--dart-define` values | APK file in the hand-in folder |
| 5 Technical report PDF with the GitHub link | `report/` skeleton, Appendix A links | PDF in the hand-in folder |
| 5 Upload to the designated drive folder | Group 15 folder in the lecturer's Drive (currently empty) | Screenshot of the folder listing |

## B. Lecturer comments (15 Dec chat, as recorded in the 17 Dec review)
| Comment (paraphrased) | Built in | How the demo shows it |
|---|---|---|
| Browsing | F4 kiosk browse and search, F5 receipt list with filter | Search a kiosk by name, filter receipts by type |
| GPS for where the payment was made | F5. Use the purchase snapshot on `transactions`. Show “location not recorded” when coordinates are absent | Edit the kiosk location and confirm the original receipt pin stays fixed |
| Offline receipts | F5 | Flight-mode test above |
| Pop-up notifications | F7 | Notification test above |
| Face scan must work | F2 and contract section 6; tests T1 to T9 in `FACE_TEST_SHEET.md` | Live three-pose registration, then a kiosk identification and PIN payment. **Not yet tested**; the sheet must be filled in first |
| Payment may stay a prototype | Use the platform kiosk on 5501 and a demo wallet. The presentation on 5173 does not debit it | Say so on screen: "prototype wallet, no real money" |
| Media (video) | F8 help video (optional, built last) | Play it from Help |
| Image uploaded and retrieved; profile image storage; profile editable | F6, migration `mad_002` | As 3d above |
| Show how data is stored | "Where my data lives" screen in Profile, and Storage plus tables shown in the Supabase dashboard | Open the screen, then the dashboard |
| Admin panel | A1 to A6 | As Web Admin row |

## C. Open items that block a row
- Face rows stay "planned, untested" until `FACE_TEST_SHEET.md` is filled in by people.
- A4 and F4/F5 map rows need kiosk coordinates entered through the admin (live kiosk has none).
- The full demo depends on approval of migrations 001 to 009. See [the approval table](DB_COMPARISON.md).
- Items 5 (repo) depends on Aleef's decision about which public repository is handed in.

## D. Acceptance checks after the database review

| Area | Local evidence | Still to demonstrate |
|---|---|---|
| F1, F2, A3 | Both main completion names require stored evidence. Missing PIN inputs and incomplete reactivation are refused. Suspended writes fail. | Test sign-up and replacement on devices. Show the suspension message in the phone app. The existing web app needs a separate update. |
| F3, F5, F7 | The API and local PostgREST returned a receipt and made one debit on repeated confirmation. The main wallet filter and snapshot passed. | Check a real kiosk session with demo money, offline receipts, account switching and notification permission. |
| F4, A4 | Both nullable coordinates must be supplied together. | Show the distance sort, permission fallback and a real configured location. |
| F6, A1–A6 | Local owner rules, non-admin refusals and admin reads passed. | Real Storage upload, overwrite and signed URLs. Manually verify admin screens and CSV totals. |

The baseline trusts pose labels. Only if Alep approves the face fix, test pose refusal, same-person enrolment and the kiosk turn request in section 6. The family's label-only shortcut remains an open risk outside mobile scope.


**Payment integration check.** Both kiosk scripts expect `capture_status` immediately after identification. The separate face branch can return only `required_pose`. Before combining them for a demo, handle that reply first, prompt for the requested turn and send a second frame with the same session and nonce. Confirm identity only after the match response. Verify one debit and one receipt on the device.
