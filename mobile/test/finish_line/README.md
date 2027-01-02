# Mobile regression checks

Run from `mobile/` after `flutter pub get --enforce-lockfile`. Use a scratch checkout and copy the indicated directories under `test/finish_line/`. All accounts, frames and service replies are synthetic.

| Target | Directories | Failing cases at the pinned revision |
| --- | --- | ---: |
| Plain app `3e544d2` | `shared/` and `mobile/` | 15 |
| Motion app `c946694` | All three | 27 |

```sh
flutter analyze --no-pub test/finish_line
flutter test --no-pub -r expanded test/finish_line
```

**Both apps** share finding 1 (only count poses the service lists) and finding 3 (no paid receipt or positive credit for a pending or failed transaction). These account for seven cases.

**Motion only** adds twelve cases. Finding 2 covers a failed enrolment save, 4 covers switching off six running effects, 5 checks the Settings tap target, 6 stops the hidden scan line and 7 checks door listeners after removal. The tap target and reduced motion checks are accessibility criteria.

**Plain app and the next motion build** need the eight cases in `mobile/`. A covers online and offline token expiry, B a late receipt during logout, C non-JSON 502 and 504 retries, D auth stream errors, E the top-up label and F offline notification startup. Use `3e544d2` to reproduce these leads. The earlier motion build can fail differently, especially D because it lacks the sign-out listener, and E because it prints the raw method.
