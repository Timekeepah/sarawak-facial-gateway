# Who can finish enrolment?

Mobile calls `sfg_complete_face_enrolment()` after the hosted three-pose capture. See [the call order](CONTRACT.md#6-face-scan-top-priority). The admin cannot activate an unfinished profile.

The August website still calls `sfg_complete_dev_enrolment()`. Migration 005 keeps that entry point and sends it through the same evidence check. Rolling back 005 would let users skip the scan.

The website also calls `sfg_record_dev_family_capture(uuid,text)` and `sfg_complete_dev_family_enrolment(uuid)`. They accept pose labels without biometric proof. Family enrolment is outside MAD. Keep this risk visible until the website and any other callers retire.

Run `bash docs/mad/checks/check_enrolment_calls.sh` with both client trees present. A source search cannot verify deployed clients or existing APKs.
