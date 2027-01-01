#!/usr/bin/env bash
# Always create a disposable cluster. Never drop or connect to a developer's DB.
set -euo pipefail
cd "$(dirname "$0")"
unset PGSERVICE PGHOSTADDR PGOPTIONS PGPASSWORD
work=$(mktemp -d /tmp/sfg-db.XXXXXXXX)
export PGHOST="$work" PGPORT=5544 PGUSER=pgt PGDATABASE=postgres
export PGOPTIONS='-c client_min_messages=warning'
cleanup() {
  if [[ -f "$work/data/postmaster.pid" ]]; then
    pg_ctl -D "$work/data" -m fast -w stop >/dev/null || return
  fi
  rm -rf -- "$work"
}
trap cleanup EXIT
initdb -D "$work/data" -U pgt -A trust --locale=C --encoding=UTF8 >/dev/null
pg_ctl -D "$work/data" -l "$work/log" -o "-k $work -p 5544 -c listen_addresses='' -c jit=off" -w start >/dev/null
m=../../../platform/sfg/supabase/migrations
sql() { psql -XqAt -v ON_ERROR_STOP=1 "$@"; }
apply() { sql "$1" -1 -f "$2" >/dev/null; }
schema() { pg_dump -s "$1" | sed -E '/^\\(un)?restrict /d'; }
mad=("$m"/2027*.sql)
for pass in 1 2; do
  db="clean$pass"
  createdb "$db"
  for f in supabase_fixture.sql "$m"/2026*.sql; do apply "$db" "$f"; done
  if [[ "$pass" == 1 ]]; then createdb -T "$db" baseline; fi
  for repeat in 1 2; do
    for f in "${mad[@]}"; do apply "$db" "$f"; done
    echo "$db passed all 2026 migrations and MAD pass $repeat"
  done
done
if [[ ${1:-} != --test ]]; then exit 0; fi

for t in access enrolment reenrolment; do
  createdb -T clean1 "$t"
  sql "$t" -f "$t.sql" >/dev/null
  echo "$t passed"
done

# Prove incompatible bucket settings stop the migration, with no partial changes.
createdb -T baseline drift
sql drift -c "insert into storage.buckets(id,name,public) values ('avatars','avatars',true)"
for settings in "public=true" "public=false,file_size_limit=1" "file_size_limit=2097152,allowed_mime_types=array['image/png']"; do
  sql drift -c "update storage.buckets set $settings"
  if apply drift "${mad[1]}" 2>"$work/refusal"; then
    echo "Incompatible avatars bucket accepted" >&2
    exit 1
  fi
  grep -q avatars_bucket_incompatible "$work/refusal" || { cat "$work/refusal" >&2; exit 1; }
  [[ $(sql drift -c "select count(*) from information_schema.columns where table_schema='public' and table_name='profiles' and column_name='avatar_path'") == 0 ]]
done
echo 'F5 incompatible buckets rejected atomically'

createdb -T baseline populated
sql populated -f before_upgrade.sql >/dev/null
for f in "${mad[@]}"; do apply populated "$f"; done
sql populated -f regression.sql | sed '/^$/d'
sql populated -f ../checks/wallet_balances.sql >"$work/mismatches"
[[ ! -s "$work/mismatches" ]] || { echo "Wallet balance mismatch" >&2; exit 1; }
echo 'Populated upgrade passed'
# Exercise the opt-in path on copies. Keep the standard migration chain intact.
retirement="$m/../optional/20270101090900_mad_010_retire_website_enrolment.sql"
confirm="set local sfg.website_retired = 'on'"
refuse_retirement() {
  local reason=$1
  shift
  if sql guards -1 "$@" -f "$retirement" 2>"$work/refusal"; then
    echo "Expected $reason" >&2
    exit 1
  fi
  grep -q "$reason" "$work/refusal" || { cat "$work/refusal" >&2; exit 1; }
}
createdb -T clean1 guards
sql guards -f before_upgrade.sql >/dev/null
refuse_retirement website_retirement_not_confirmed
refuse_retirement face_templates_not_empty -c "$confirm" -c "
  insert into public.face_templates(user_id,embedding,capture_pose)
  select id,array_fill(1::real,array[128])::extensions.vector,'front' from public.profiles"
refuse_retirement verification_sessions_not_empty -c "$confirm" -c "
  insert into public.verification_sessions(nonce,purpose) values ('fixture','pay')"
schema clean1 >"$work/standard"
schema guards >"$work/guarded"
diff -u "$work/standard" "$work/guarded"
echo '010 refused missing approval and each populated table'

for source in clean1 populated; do
  db="retire_$source"
  createdb -T "$source" "$db"
  schema "$db" >"$work/before"
  for repeat in 1 2; do
    sql "$db" -1 -c "$confirm" -f "$retirement"
    sql "$db" -f retirement.sql >/dev/null
  done
  if [[ $source == clean1 ]]; then
    sql "$db" -v retired=1 -f reenrolment.sql >/dev/null
  fi
  apply "$db" undo/restore_website_enrolment.sql
  schema "$db" >"$work/restored"
  diff -u "$work/before" "$work/restored"
  echo "$source passed 010 twice and restored the 009 schema and grants"
done


# Run the documented SQL in reverse. Only the stand-in bucket can be removed
# with SQL here. A real Supabase bucket requires the Storage API or dashboard.
schema baseline >"$work/baseline"
for db in clean2 populated; do
  for ((i=${#mad[@]}-1; i>=0; i--)); do
    f=${mad[i]}
    undo=$(sed -n 's|^-- UNDO: run docs/mad/db-tests/||p' "$f")
    if [[ -z "$undo" ]]; then
      undo="$work/undo.sql"
      sed -nE 's/^--   ((drop |revoke |alter table ).*;)$/\1/p' "$f" >"$undo"
    fi
    [[ -s "$undo" ]] || { echo "Missing undo for $f" >&2; exit 1; }
    apply "$db" "$undo"
    if [[ "$f" == *mad_002_* ]]; then
      sql "$db" -c "delete from storage.buckets where id='avatars'"
    fi
  done
  schema "$db" >"$work/actual"
  diff -u "$work/baseline" "$work/actual"
  echo "$db undo restored the 2026 schema and grants"
done

if [[ ${SFG_TEST_API:-0} == 1 ]]; then
  createdb -T clean1 wire
  sql wire -c 'create role rest_qa login noinherit; grant service_role to rest_qa'
  # Match the API fixture's synthetic user ID. Keep untracked .env and .runtime out.
  sed 's/00000000-0000-0000-0000-0000000000f6/11111111-2222-3333-4444-555555555555/g' before_upgrade.sql | sql wire >/dev/null
  git -C ../../.. archive HEAD platform/sfg/api | tar -x -C "$work"
  cp payment_api.py "$work/"
  env -i HOME="$work" PATH="$PATH" LD_LIBRARY_PATH="${LD_LIBRARY_PATH:-}" APP_ENV=test \
    PGHOST="$work" PGPORT=5544 PGUSER=pgt PYTHONPATH="$work/platform/sfg" \
    python -B -m pytest -p no:cacheprovider -q "$work/payment_api.py"
  [[ $(sql wire -c "select count(*) from transactions where type='purchase' and amount=12.50") == 1 ]]
fi
