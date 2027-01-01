#!/bin/bash
# Rebuild the scratch database before each test file, so the files do not disturb each other.
# Output is plain psql output. Expected refusals appear as ERROR lines. Read them against the comments in each file.
HERE="$(cd "$(dirname "$0")" && pwd)"
for t in t_behaviour t4 t5; do
  bash "$HERE/build.sh" >/dev/null 2>&1 || { echo "build failed"; exit 1; }
  echo "######## $t"
  psql -h /tmp -p 5544 -U pgt -d t1 -f "$HERE/$t.sql" 2>&1 | grep -vE '^(SET|RESET|CONTEXT|$)'
done
