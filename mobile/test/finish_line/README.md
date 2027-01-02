# Mobile regression checks

Run from `mobile/` after `flutter pub get --enforce-lockfile`. Use a scratch checkout and copy the indicated directories under `test/finish_line/`. All accounts, frames and service replies are synthetic.

| Target | Directories | Failing cases at the pinned revision |
| --- | --- | ---: |
| Plain app `3e544d2` | `shared/` and `mobile/` | 15 |
| Motion app `c946694` | `shared/`, `mobile/` and `motion/` | 27 |
| Motion app `018bc20` | `last_round/` | 10 |

```sh
flutter analyze --no-pub test/finish_line
flutter test --no-pub -r expanded test/finish_line
```

**Both apps** share finding 1 (only count poses the service lists) and finding 3 (no paid receipt or positive credit for a pending or failed transaction). These account for seven cases.

**Motion only** adds twelve cases. Finding 2 covers a failed enrolment save, 4 covers switching off six running effects, 5 checks the Settings tap target, 6 stops the hidden scan line and 7 checks door listeners after removal. The tap target and reduced motion checks are accessibility criteria.

**Plain app and the next motion build** need the eight cases in `mobile/`. A covers online and offline token expiry, B a late receipt during logout, C non-JSON 502 and 504 retries, D auth stream errors, E the top-up label and F offline notification startup. Use `3e544d2` to reproduce these leads. The earlier motion build can fail differently, especially D because it lacks the sign-out listener, and E because it prints the raw method.

## Last round

Copy just `last_round/` into `mobile/test/finish_line/` on the app checkout. Run from `mobile/`. The numbers refer to the original account and wallet review.

```sh
flutter analyze --no-pub test/finish_line/last_round
flutter test --no-pub -r expanded test/finish_line/last_round
```

| Finding | Test file | Expected result |
|---|---|---|
| 1 | dashboard_stream_test.dart | B receives balance updates even if A's refresh never finishes. |
| 2 | logout_sdk_test.dart | SDK sign-out clears the SQLite profile and receipts. |
| 2 | logout_hanging_test.dart | Profile, receipts and alerts disappear within two seconds while the logout reply is held. |
| 3 | face_address_test.dart | An HTTP build address receives no authorization header. |
| 4 | alert_write_test.dart | An alert queued before logout cannot reappear afterward. |
| 5 | avatar_download_test.dart | A delayed download cannot recreate a deleted avatar. |
| 6 | kiosk_reload_test.dart | The signed-in kiosk list survives a late startup response. |
| 7 | topup_overlap_test.dart | Only one top-up reaches the server at a time. A retry keeps its ID. |
| 8 | receipt_reload_test.dart | A reply from a previous login cannot overwrite fresh receipts. |
| 12 | profile_upgrade_test.dart | Reopening a version 4 cache removes the full IC and email. |

The top-up check permits rejecting or queuing a concurrent tap. It leaves the same person's unresolved retry ID intact across sign-ins. The tests use mock HTTP, temporary storage and synthetic records.
