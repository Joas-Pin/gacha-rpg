#!/usr/bin/env bash
set -euo pipefail
umask 077
test "${GITHUB_ACTIONS:-}" = true
export AUTHORITY_PG_PASSWORD="$(openssl rand -hex 24)"
export AUTHORITY_REDIS_PASSWORD="$(openssl rand -hex 24)"
export AUTHORITY_RUNTIME_PASSWORD="$(openssl rand -hex 24)"
compose() { docker compose -p astral-ci-authority -f compose.authority.yaml "$@"; }
scratch="$(mktemp -d)"
source_pid=""
cleanup(){
  if [ -n "$source_pid" ]; then kill "$source_pid" 2>/dev/null || true; wait "$source_pid" 2>/dev/null || true; fi
  compose logs --tail=30 api-a api-b worker dispatcher observer || true
  compose down -v || true
  rm -rf "$scratch"
}
trap cleanup EXIT
DATA_DIR="$scratch/source" PORT=18796 node server/server.mjs > "$scratch/source.log" 2>&1 &
source_pid=$!
for i in $(seq 1 30); do
  if curl -fsS http://127.0.0.1:18796/health >/dev/null; then break; fi
  sleep 1
done
curl -fsS http://127.0.0.1:18796/health
player="$(ASTRAL_FIXTURE_URL=http://127.0.0.1:18796 node tools/seed_scale_fixture.mjs)"
DATA_DIR="$scratch/source" node server/backup.mjs backup "$scratch/source.sqlite"
kill "$source_pid"; wait "$source_pid" || true; source_pid=""
compose config --quiet
compose build tools
compose up -d --wait --wait-timeout 120 postgres redis
compose run --no-deps --rm -T tools python server/scale/data.py import - < "$scratch/source.sqlite" > "$scratch/import.json"
compose run --no-deps --rm -T tools python server/scale/data.py verify - < "$scratch/source.sqlite" > "$scratch/verify.json"
node tools/compare_scale_manifests.mjs "$scratch/import.json" "$scratch/verify.json"
compose run --no-deps --rm -T tools python server/authority/activate.py imported
compose run --no-deps --rm -T tools python server/authority/upgrade.py
compose run --no-deps --rm -T tools python server/authority/upgrade.py
if compose run --no-deps --rm -T tools python server/scale/data.py verify - < "$scratch/source.sqlite" > "$scratch/active.stdout" 2> "$scratch/active.stderr"; then
  echo "Activated authority must reject shadow tooling" >&2; exit 1
fi
grep -Fxq "migration_failed:authority_already_activated" "$scratch/active.stderr"
# Start only the API services. Worker is intentionally absent until the
# expired lease fixture is installed; scaling an unselected service to zero
# is rejected by some Compose releases.
compose up -d --build --wait --wait-timeout 180 api-a api-b gateway prometheus dispatcher observer
for i in $(seq 1 30); do
  if curl -fsS http://127.0.0.1:8792/health >/dev/null; then break; fi
  sleep 1
done
node tools/authority_http_test.mjs prepare "$scratch/jobs.json" "$player"
# Failure injection: model a process that died after claiming a durable job.
compose exec -T postgres psql -X -v ON_ERROR_STOP=1 -U astral -d astral_authority -c "UPDATE astral_authority.commands SET status='running',attempts=1,lease_token='stale-ci-lease',lease_until=0 WHERE status='queued'"
compose up -d --build --scale worker=2 worker
node tools/authority_http_test.mjs finish "$scratch/jobs.json"
compose run --no-deps --rm -T tools node server/authority/verify_runtime.mjs
node tools/authority_http_test.mjs social "$scratch/jobs.json"
compose run --no-deps --rm -T -e PGUSER=astral_runtime -e PGPASSWORD="$AUTHORITY_RUNTIME_PASSWORD" tools python server/authority/check_privileges.py
# Actual Godot HTTP client must negotiate and poll the authority.
ASTRAL_TEST_ENDPOINT=http://127.0.0.1:8792 bash tools/run_godot_test.sh res://tests/live_client_test.gd
# Check durable dispatch, worker metrics and actual gateway DNS recovery.
compose run --no-deps --rm -T tools python server/authority/check_operations.py
compose kill api-b
compose up -d --force-recreate --wait api-b
# Nginx re-resolves the service IP; both replicas must respond without restart.
node tools/authority_http_test.mjs replicas "$scratch/jobs.json"
# Exercise a real restore in a different disposable database, with all workers
# stopped for this test. Do not overwrite the active database.
compose stop worker api-a api-b dispatcher observer
restore_start=$SECONDS
compose exec -T postgres pg_dump -U astral -d astral_authority -Fc > "$scratch/authority.dump"
compose exec -T postgres createdb -U astral -T template0 --locale=C --encoding=UTF8 astral_recovery
compose exec -T postgres pg_restore --exit-on-error -U astral -d astral_recovery < "$scratch/authority.dump"
for database in astral_authority astral_recovery; do
  compose exec -T postgres psql -X -v ON_ERROR_STOP=1 -U astral -d "$database" -Atc "SELECT count(*) FROM astral_authority.outbox; SELECT count(*) FROM astral_authority.commands; SELECT count(*) FROM astral_authority.deliveries; SELECT count(*) FROM astral_data.receipts; SELECT id,revision,md5(profile) FROM astral_data.players ORDER BY id;" > "$scratch/$database.txt"
done
cmp "$scratch/astral_authority.txt" "$scratch/astral_recovery.txt"
echo "Authority restore verified; isolated dump+restore+comparison seconds=$((SECONDS-restore_start))"
