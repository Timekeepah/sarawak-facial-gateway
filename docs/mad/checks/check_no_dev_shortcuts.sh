#!/usr/bin/env bash
# Fails if the app or the admin refers to the face-skipping shortcuts or the simulator.
# Run from the repository root before every merge: bash docs/mad/checks/check_no_dev_shortcuts.sh
set -u
cd "$(dirname "$0")/../../.." || exit 2
pattern='sfg_complete_dev_enrolment|sfg_complete_dev_family_enrolment|sfg_record_dev_family_capture|/enrol/|X-SFG-Simulation|x-sfg-simulation'
found=0
for dir in mobile admin; do
  [ -d "$dir" ] || continue
  if grep -rInE --exclude-dir=node_modules --exclude-dir=build --exclude-dir=.dart_tool --exclude-dir=.git "$pattern" "$dir"; then
    found=1
  fi
done
if [ "$found" -ne 0 ]; then
  echo "FAIL: forbidden shortcut or simulator reference found (see docs/mad/CONTRACT.md section 6.6)."
  exit 1
fi
echo "OK: no shortcut or simulator references in mobile/ or admin/."
