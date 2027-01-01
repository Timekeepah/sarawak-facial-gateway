#!/bin/bash
# Needs a running local Postgres 16 on socket /tmp port 5544 with superuser pgt (edit P and the createdb lines).
# Rebuild scratch DB t1: stubs + existing repo migrations (vector stripped) + MAD migrations
HERE="$(cd "$(dirname "$0")" && pwd)"; M="$HERE/../../../platform/sfg/supabase/migrations"; TMP=$(mktemp -d); P="psql -h /tmp -p 5544 -U pgt -v ON_ERROR_STOP=1 -q"
dropdb -h /tmp -p 5544 -U pgt --if-exists t1 2>/dev/null; createdb -h /tmp -p 5544 -U pgt t1
$P -d t1 -f "$HERE/stub.sql" || exit 1
for f in $(ls $M/2026*.sql); do b=$(basename $f)
  sed -e '/create extension if not exists vector/d' -e 's/extensions\.vector(128)/float4[]/' -e '/using hnsw/d' -e "/alter extension vector set schema/d" $f > "$TMP/$b"
  $P -d t1 -f "$TMP/$b" >/dev/null 2>&1 || { echo "BASELINE FAIL $b"; exit 1; }; done
for r in 1 2; do for f in $(ls $M/2027*.sql); do $P -d t1 -f $f 2>&1 | grep -i "error" && echo "FAIL $f pass $r"; done; echo "MAD migrations pass $r done (pass 2 = idempotency re-run)"; done
