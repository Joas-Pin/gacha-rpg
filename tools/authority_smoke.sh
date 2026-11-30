#!/usr/bin/env bash
set -euo pipefail
umask 077
test "${GITHUB_ACTIONS:-}" = true
export AUTHORITY_PG_PASSWORD="$(openssl rand -hex 24)"
export AUTHORITY_REDIS_PASSWORD="$(openssl rand -hex 24)"
export AUTHORITY_RUNTIME_PASSWORD="$(openssl rand -hex 24)"
export AUTHORITY_DISPATCH_PASSWORD="$(openssl rand -hex 24)"
export AUTHORITY_OBSERVER_PASSWORD="$(openssl rand -hex 24)"
export AUTHORITY_CONSUMER_PASSWORD="$(openssl rand -hex 24)"
export AUTHORITY_GRAFANA_PASSWORD="$(openssl rand -hex 24)"
compose() { docker compose --profile dashboard -p astral-ci-authority -f compose.authority.yaml "$@"; }
scratch="$(mktemp -d)"
source_pid=""
cleanup(){
  if [ -n "$source_pid" ]; then kill "$source_pid" 2>/dev/null || true; wait "$source_pid" 2>/dev/null || true; fi
  compose logs --tail=30 api-a api-b worker dispatcher observer consumer grafana || true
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
compose up -d --build --wait --wait-timeout 180 api-a api-b gateway prometheus dispatcher observer consumer
for i in $(seq 1 30); do
  if curl -fsS http://127.0.0.1:8792/health >/dev/null; then break; fi
  sleep 1
done
node tools/authority_http_test.mjs prepare "$scratch/jobs.json" "$player"
# Genuine process death after a committed claim. Verify the lease remains,
# then wait for natural expiry (never modify the lease to force a pass).
set +e
compose run --no-deps --rm -T -e ASTRAL_CRASH_FIXTURE=1 tools node server/authority/crash_fixture.mjs
crash_status=$?
set -e
test "$crash_status" = 137
lease="$(compose exec -T postgres psql -X -v ON_ERROR_STOP=1 -U astral -d astral_authority -Atc "SELECT lease_token FROM astral_authority.commands WHERE status='running' AND attempts=1")"
test -n "$lease"
compose up -d --build --scale worker=2 worker
for i in $(seq 1 60); do
  recovered="$(compose exec -T postgres psql -X -v ON_ERROR_STOP=1 -U astral -d astral_authority -Atc "SELECT count(*) FROM astral_authority.commands WHERE status='done' AND attempts=2")"
  if [ "$recovered" = 1 ]; then break; fi
  sleep 1
done
test "$recovered" = 1
node tools/authority_http_test.mjs finish "$scratch/jobs.json"
compose run --no-deps --rm -T -e ASTRAL_STALE_LEASE="$lease" tools node server/authority/verify_runtime.mjs
node tools/authority_http_test.mjs social "$scratch/jobs.json"
compose run --no-deps --rm -T -e PGUSER=astral_runtime -e PGPASSWORD="$AUTHORITY_RUNTIME_PASSWORD" tools python server/authority/check_privileges.py
compose exec -T dispatcher python server/authority/check_privileges.py
compose exec -T observer python server/authority/check_privileges.py
compose exec -T consumer python server/authority/check_privileges.py
compose run --no-deps --rm -T -e PGUSER=astral_runtime -e PGPASSWORD="$AUTHORITY_RUNTIME_PASSWORD" tools node server/authority/locks_test.mjs
compose exec -T prometheus promtool check config /etc/prometheus/prometheus.yml
# Actual Godot HTTP client must negotiate and poll the authority.
ASTRAL_TEST_ENDPOINT=http://127.0.0.1:8792 bash tools/run_godot_test.sh res://tests/live_client_test.gd
# Check durable dispatch, worker metrics and actual gateway DNS recovery.
compose run --no-deps --rm -T tools python server/authority/check_operations.py
compose kill api-b
compose up -d --force-recreate --wait api-b
# Nginx re-resolves the service IP; both replicas must respond without restart.
node tools/authority_http_test.mjs replicas "$scratch/jobs.json"
# Actual dependency failure: no request may bypass distributed admission.
compose stop redis
test "$(curl -s -o /dev/null -w '%{http_code}' http://127.0.0.1:8792/health)" = 503
test "$(curl -s -o /dev/null -w '%{http_code}' http://127.0.0.1:8792/v1/catalog)" = 503
compose up -d --wait redis
for i in $(seq 1 30); do
  if curl -fsS http://127.0.0.1:8792/health >/dev/null; then break; fi
  sleep 1
done
curl -fsS http://127.0.0.1:8792/health
# Exercise the actual loopback-only TLS ingress and ensure the old plaintext
# port disappears. Trust the ephemeral fixture CA explicitly; never use -k.
mkdir -p "$scratch/tls"
chmod 755 "$scratch/tls"
openssl req -x509 -newkey rsa:2048 -nodes -days 1 -subj '/CN=localhost' -addext 'subjectAltName=DNS:localhost,IP:127.0.0.1' -keyout "$scratch/tls/privkey.pem" -out "$scratch/tls/fullchain.pem" >/dev/null 2>&1
chmod 644 "$scratch/tls/fullchain.pem"
sudo chown 101:101 "$scratch/tls/privkey.pem"
sudo chmod 640 "$scratch/tls/privkey.pem"
export ASTRAL_TLS_DIR="$scratch/tls"
compose -f compose.authority.tls.yaml config --format json | node -e 'let s="";process.stdin.on("data",x=>s+=x);process.stdin.on("end",()=>{const p=JSON.parse(s).services.gateway.ports;if(p.length!==1||p[0].host_ip!=="127.0.0.1"||String(p[0].published)!=="8793"||Number(p[0].target)!==8443)process.exit(1)})'
compose -f compose.authority.tls.yaml up -d --force-recreate --no-deps gateway
for i in $(seq 1 20); do
  if curl -fsS --cacert "$scratch/tls/fullchain.pem" https://127.0.0.1:8793/health >/dev/null; then break; fi
  sleep 1
done
curl -fsS --cacert "$scratch/tls/fullchain.pem" -D "$scratch/tls-headers" https://127.0.0.1:8793/health
grep -qi '^Strict-Transport-Security:' "$scratch/tls-headers"
test "$(curl -sS --cacert "$scratch/tls/fullchain.pem" -o /dev/null -w '%{http_code}' https://127.0.0.1:8793/metrics)" = 404
test "$(curl -sS --cacert "$scratch/tls/fullchain.pem" -o /dev/null -w '%{http_code}' https://127.0.0.1:8793/ready)" = 404
if curl -fsS --max-time 3 http://127.0.0.1:8792/health; then echo 'Plaintext port remains exposed' >&2; exit 1; fi
if curl -fsS --max-time 3 https://127.0.0.1:8793/health; then echo 'Untrusted TLS certificate accepted' >&2; exit 1; fi
compose up -d --force-recreate --no-deps gateway
for i in $(seq 1 20); do
  if curl -fsS http://127.0.0.1:8792/health >/dev/null; then break; fi
  sleep 1
done
curl -fsS http://127.0.0.1:8792/health
ASTRAL_LOAD_PLAYERS=2 ASTRAL_LOAD_BATTLES=2 node tools/authority_benchmark.mjs
compose run --no-deps --rm -T tools python server/authority/check_operations.py
# Recover a lost stream in the isolated fixture (never FLUSHDB).
compose stop api-a api-b worker dispatcher consumer
compose exec -T redis redis-cli DEL astral:authority:events astral:authority:events:ids
compose run --no-deps --rm -T tools python server/authority/reconcile.py repair
compose run --no-deps --rm -T tools python server/authority/reconcile.py repair
compose up -d --wait dispatcher consumer
compose run --no-deps --rm -T tools python server/authority/check_operations.py recovery
compose up -d --wait grafana
curl -fsS http://127.0.0.1:3002/api/health
# Exercise a real restore in a different disposable database, with all workers
# stopped for this test. Do not overwrite the active database.
compose stop worker api-a api-b dispatcher observer consumer
restore_start=$SECONDS
compose exec -T postgres pg_dump -U astral -d astral_authority -Fc > "$scratch/authority.dump"
compose exec -T postgres createdb -U astral -T template0 --locale=C --encoding=UTF8 astral_recovery
compose exec -T postgres pg_restore --exit-on-error -U astral -d astral_recovery < "$scratch/authority.dump"
for database in astral_authority astral_recovery; do
  compose run --no-deps --rm -T -e PGDATABASE="$database" tools python server/authority/restore_manifest.py > "$scratch/$database.txt"
done
cmp "$scratch/astral_authority.txt" "$scratch/astral_recovery.txt"
echo "Authority restore verified; isolated dump+restore+comparison seconds=$((SECONDS-restore_start))"
