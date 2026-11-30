#!/usr/bin/env bash
set -euo pipefail
umask 077
# Destructive cleanup is confined to this disposable CI project.
test "${GITHUB_ACTIONS:-}" = true
export SCALE_PG_PASSWORD="$(openssl rand -hex 24)"
export SCALE_REDIS_PASSWORD="$(openssl rand -hex 24)"
export SCALE_GRAFANA_PASSWORD="$(openssl rand -hex 24)"
compose() { docker compose -p astral-ci-scale -f compose.scale.yaml "$@"; }
scratch="$(mktemp -d)"
trap 'compose logs --tail=25 worker astral; compose down -v; rm -rf "$scratch"' EXIT
docker compose version
compose config --quiet
# Build before capturing machine-readable output. A first compose run can
# emit build progress on stdout, corrupting the redirected JSON manifest.
compose build tools
# 'compose run' has --build but does not accept --no-build on the CI
# runner. The explicitly prebuilt image is reused by the default run.
compose up -d --build --wait --wait-timeout 180 --scale worker=0
for i in $(seq 1 30); do
  if curl -fsS http://127.0.0.1:8791/health >/dev/null; then break; fi
  sleep 1
done
curl -fsS http://127.0.0.1:8791/health | node -e 'let s="";process.stdin.on("data",x=>s+=x);process.stdin.on("end",()=>{if(JSON.parse(s).schema!==6)process.exit(1)})'
# Explicitly exercise PostgreSQL 17 locale metadata; SHOW lc_collate no
# longer exists. Assert the initialized database satisfies the import contract.
test "$(compose exec -T postgres psql -U astral -d astral_shadow -X -v ON_ERROR_STOP=1 -At -F ':' -c "SELECT datlocprovider::text, datcollate, datctype, pg_encoding_to_char(encoding) FROM pg_catalog.pg_database WHERE datname=current_database()")" = "c:C:C:UTF8"
echo "Creating synthetic source fixture"
player="$(node tools/seed_scale_fixture.mjs)"
compose exec -T astral node server/backup.mjs backup /tmp/scale-ci.sqlite
compose exec -T astral cat /tmp/scale-ci.sqlite > "$scratch/snapshot.sqlite"
compose run --no-deps --rm -T tools python server/scale/data.py import - < "$scratch/snapshot.sqlite" > "$scratch/import.json"
compose run --no-deps --rm -T tools python server/scale/data.py verify - < "$scratch/snapshot.sqlite" > "$scratch/verify.json"
node tools/compare_scale_manifests.mjs "$scratch/import.json" "$scratch/verify.json"
if compose run --no-deps --rm -T tools python server/scale/data.py import - < "$scratch/snapshot.sqlite" > "$scratch/duplicate.stdout" 2> "$scratch/duplicate.stderr"; then
  echo "Duplicate import should fail" >&2
  exit 1
fi
# A CLI/transport failure is not evidence of duplicate-import protection.
if ! grep -Fxq 'migration_failed:target_already_imported' "$scratch/duplicate.stderr"; then
  echo "Duplicate import did not fail for the expected reason" >&2
  cat "$scratch/duplicate.stderr" >&2
  exit 1
fi
echo "Duplicate import correctly rejected"
echo "Testing lease recovery and Redis admission"
compose run --no-deps --rm -T tools python server/scale/test_jobs.py "$player"
job_a="$(cat /proc/sys/kernel/random/uuid)"
job_b="$(cat /proc/sys/kernel/random/uuid)"
for job in "$job_a" "$job_b"; do
  compose run --no-deps --rm -T tools python server/scale/jobs.py enqueue "$job" "$player" 1
done
echo "Testing distributed preview execution"
compose up -d --build --scale worker=2 worker
for i in $(seq 1 60); do
  done_count="$(compose exec -T postgres psql -U astral -d astral_shadow -Atc "SELECT count(*) FROM astral_queue.jobs WHERE status='done'")"
  if [ "$done_count" = 3 ]; then break; fi
  sleep 1
done
test "$(compose exec -T postgres psql -U astral -d astral_shadow -Atc "SELECT count(*) FROM astral_queue.jobs WHERE status='done' AND attempts=1 AND result->>'preview'='true' AND profile IS NULL")" = 2
compose run --no-deps --rm -T tools python server/scale/data.py verify - < "$scratch/snapshot.sqlite" > "$scratch/after-jobs.json"
node tools/compare_scale_manifests.mjs "$scratch/import.json" "$scratch/after-jobs.json"
# PostgreSQL dump/restore and full manifest verification in a second database.
echo "Testing PostgreSQL dump and restore"
compose exec -T postgres pg_dump -U astral -d astral_shadow -Fc > "$scratch/shadow.dump"
compose exec -T postgres createdb -U astral -T template0 --locale=C --encoding=UTF8 astral_restore
compose exec -T postgres pg_restore --exit-on-error -U astral -d astral_restore < "$scratch/shadow.dump"
compose run --no-deps --rm -T -e PGDATABASE=astral_restore tools python server/scale/data.py verify - < "$scratch/snapshot.sqlite" > "$scratch/restored.json"
node tools/compare_scale_manifests.mjs "$scratch/import.json" "$scratch/restored.json"
for i in $(seq 1 30); do
  if curl -fsS http://127.0.0.1:3001/api/health >/dev/null; then break; fi
  sleep 1
done
curl -fsS http://127.0.0.1:3001/api/health
# No credentials or player data in output. Real authenticated battle load.
ASTRAL_LOAD_PLAYERS=2 ASTRAL_LOAD_BATTLES=3 node tools/load_authenticated.mjs
