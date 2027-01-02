#!/usr/bin/env bash
# Fails if the app or the admin refers to the face-skipping shortcuts or the simulator.
# Run from the repository root before every merge: bash docs/mad/checks/check_enrolment_calls.sh
set -u
cd "$(dirname "$0")/../../.." || exit 2
pattern='sfg_complete_dev_enrolment|sfg_complete_dev_family_enrolment|sfg_record_dev_family_capture|/enrol/|X-SFG-Simulation|x-sfg-simulation'
found=0
for dir in mobile admin; do
  [ -d "$dir" ] || { echo "SKIP: $dir/ absent"; continue; }
  if grep -rInE --exclude-dir=node_modules --exclude-dir=build --exclude-dir=.dart_tool --exclude-dir=.git "$pattern" "$dir"; then
    found=1
  else
    status=$?
    [ "$status" -eq 1 ] || exit "$status"
    echo "OK: $dir/ contains no website or simulator calls"
  fi
done
if [ "$found" -ne 0 ]; then
  echo "FAIL: forbidden shortcut or simulator reference found (see docs/mad/CONTRACT.md section 6.6)."
  exit 1
fi
