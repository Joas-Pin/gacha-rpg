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
export ASTRAL_TRACE_SAMPLE=1
compose() { docker compose --profile dashboard -p astral-ci-authority -f compose.authority.yaml -f compose.authority.observability.yaml "$@"; }
evidence="${ASTRAL_CI_EVIDENCE_DIR:-/tmp/astral-authority-ci-evidence}"
mkdir -p "$evidence"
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
compose up -d --build --wait --wait-timeout 180 api-a api-b gateway prometheus dispatcher observer consumer otel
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
compose exec -T prometheus promtool check rules /etc/prometheus/slo-authority.yml
compose run --no-deps --rm -T -e PGUSER=astral_runtime -e PGPASSWORD="$AUTHORITY_RUNTIME_PASSWORD" tools python server/authority/query_plans.py > "$scratch/query-runtime.json"
compose exec -T observer python server/authority/query_plans.py > "$scratch/query-observer.json"
compose exec -T dispatcher python server/authority/query_plans.py > "$scratch/query-dispatcher.json"
node --input-type=module -e 'import {readFileSync} from "node:fs";import assert from "node:assert/strict";const expected=["receipt_order","command_backlog","pending_outbox"];const plans={};for(const [i,path] of process.argv.slice(1).entries()){const part=JSON.parse(readFileSync(path));assert.deepEqual(Object.keys(part),[expected[i]],"unexpected role query plan");Object.assign(plans,part);}assert.equal(Object.keys(plans).length,3);console.log(JSON.stringify(plans,null,2))' "$scratch/query-runtime.json" "$scratch/query-observer.json" "$scratch/query-dispatcher.json" > "$evidence/query-plans-ci.json"
# Actual Godot HTTP client must negotiate and poll the authority.
ASTRAL_TEST_ENDPOINT=http://127.0.0.1:8792 bash tools/run_godot_test.sh res://tests/live_client_test.gd
# Check durable dispatch, worker metrics and actual gateway DNS recovery.
compose run --no-deps --rm -T tools python server/authority/check_operations.py
compose kill api-b
compose up -d --force-recreate --wait api-b
# Nginx re-resolves the service IP; both replicas must respond without restart.
node tools/authority_http_test.mjs replicas "$scratch/jobs.json"
# Actual trace delivery and collector outage: telemetry may be lost, never gameplay.
metric() {
  compose exec -T api-a node -e 'fetch("http://127.0.0.1:8787/metrics",{signal:AbortSignal.timeout(5000)}).then(r=>r.text()).then(s=>{const l=s.split("\n").find(x=>x.startsWith(process.argv[1]+" "));if(!l)process.exit(1);console.log(Number(l.split(" ").at(-1)))})' "$1"
}
api_health() {
  compose exec -T api-a node -e 'fetch("http://127.0.0.1:8787/health",{signal:AbortSignal.timeout(10000)}).then(r=>console.log(r.status)).catch(()=>process.exit(1))'
}
for i in $(seq 1 20); do
  test "$(api_health)" = 200
  if [ "$(metric astral_trace_exported_total)" -gt 0 ]; then break; fi
  sleep 1
done
test "$(metric astral_trace_exported_total)" -gt 0
trace_errors="$(metric astral_trace_export_errors_total)"
compose stop otel
for i in $(seq 1 15); do
  test "$(api_health)" = 200
  if [ "$(metric astral_trace_export_errors_total)" -gt "$trace_errors" ]; then break; fi
  sleep 1
done
test "$(metric astral_trace_export_errors_total)" -gt "$trace_errors"
compose up -d otel
trace_exported="$(metric astral_trace_exported_total)"
for i in $(seq 1 20); do
  test "$(api_health)" = 200
  if [ "$(metric astral_trace_exported_total)" -gt "$trace_exported" ]; then break; fi
  sleep 1
done
test "$(metric astral_trace_exported_total)" -gt "$trace_exported"
# Actual PostgreSQL outage. No writes accepted while unavailable; recover
# without replacing the database or resetting player state.
compose stop postgres
for i in $(seq 1 4); do test "$(api_health)" = 503; done
test "$(metric 'astral_dependency_circuit_opened_total{dependency="postgres"}')" -gt 0
compose up -d --wait postgres
for i in $(seq 1 30); do
  if [ "$(api_health)" = 200 ]; then break; fi
  sleep 1
done
test "$(api_health)" = 200
compose up -d --wait dispatcher observer consumer
# Actual dependency failure: no request may bypass distributed admission.
compose stop redis
for i in $(seq 1 4); do test "$(api_health)" = 503; done
test "$(metric 'astral_dependency_circuit_opened_total{dependency="redis"}')" -gt 0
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
ASTRAL_LOAD_PLAYERS=2 ASTRAL_LOAD_BATTLES=2 node tools/authority_benchmark.mjs | tee "$evidence/benchmark-ci.json"
if [ "${ASTRAL_CI_SOAK_SECONDS:-0}" != 0 ]; then
  ASTRAL_LOAD_PLAYERS=4 ASTRAL_LOAD_DURATION_SECONDS="$ASTRAL_CI_SOAK_SECONDS" node tools/authority_benchmark.mjs | tee "$evidence/soak-ci.json"
fi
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
# The synthetic fixture may be converted to beta ONLY after ordinary lab tests.
# Never initialize beta on the user's persistent authority database.
compose stop gateway api-a api-b worker
beta() { compose -f compose.authority.beta.yaml "$@"; }
if beta run --no-deps --rm -T tools python server/authority/beta_admin.py init > "$scratch/beta-init.stdout" 2> "$scratch/beta-init.stderr"; then
  echo "Expected refusal to convert nonempty authority" >&2; exit 1
fi
grep -Fxq 'beta_admin_failed:fresh_empty_beta_required' "$scratch/beta-init.stderr"
beta run --no-deps --rm -T -e GITHUB_ACTIONS=true tools python server/authority/beta_admin.py init --ci-fixture
beta run --no-deps --rm -T tools python server/authority/beta_admin.py init
# No fallback to open lab access against an initialized beta database.
if compose run --no-deps --rm -T -e PGUSER=astral_runtime -e PGPASSWORD="$AUTHORITY_RUNTIME_PASSWORD" tools node server/server.mjs > "$scratch/beta-lab.stdout" 2> "$scratch/beta-lab.stderr"; then
  echo "Open lab started against closed-beta database" >&2; exit 1
fi
grep -q beta_channel_database_mismatch "$scratch/beta-lab.stderr"
beta up -d --wait --wait-timeout 180 api-a api-b gateway
for i in $(seq 1 30); do
  if curl -fsS http://127.0.0.1:8794/health >/dev/null; then break; fi
  sleep 1
done
curl -fsS http://127.0.0.1:8794/health
node tools/beta_http_test.mjs
beta run --no-deps --rm -T -e PGUSER=astral_runtime -e PGPASSWORD="$AUTHORITY_RUNTIME_PASSWORD" tools python server/authority/check_beta_privileges.py
# Verify beta TLS uses its own loopback port and never exposes plaintext.
beta -f compose.authority.beta-tls.yaml config --format json | node -e 'let s="";process.stdin.on("data",x=>s+=x);process.stdin.on("end",()=>{const p=JSON.parse(s).services.gateway.ports;if(p.length!==1||p[0].host_ip!=="127.0.0.1"||String(p[0].published)!=="8795"||Number(p[0].target)!==8443)process.exit(1)})'
beta -f compose.authority.beta-tls.yaml up -d --force-recreate --no-deps gateway
for i in $(seq 1 20); do
  if curl -fsS --cacert "$scratch/tls/fullchain.pem" https://127.0.0.1:8795/health >/dev/null; then break; fi
  sleep 1
done
curl -fsS --cacert "$scratch/tls/fullchain.pem" -D "$scratch/beta-tls-headers" https://127.0.0.1:8795/v1/beta/status
grep -qi '^Strict-Transport-Security:' "$scratch/beta-tls-headers"
test "$(curl -sS --cacert "$scratch/tls/fullchain.pem" -o /dev/null -w '%{http_code}' https://127.0.0.1:8795/metrics)" = 404
test "$(curl -sS --cacert "$scratch/tls/fullchain.pem" -o /dev/null -w '%{http_code}' https://127.0.0.1:8795/ready)" = 404
if curl -fsS --max-time 3 http://127.0.0.1:8794/health; then echo 'Beta plaintext port remains exposed' >&2; exit 1; fi
if curl -fsS --max-time 3 https://127.0.0.1:8795/health; then echo 'Untrusted beta TLS certificate accepted' >&2; exit 1; fi
# Exercise a real restore in a different disposable database, with all workers
# stopped for this test. Do not overwrite the active database.
compose stop gateway worker api-a api-b dispatcher observer consumer
restore_start=$SECONDS
compose exec -T postgres pg_dump -U astral -d astral_authority -Fc > "$scratch/authority.dump"
compose exec -T postgres createdb -U astral -T template0 --locale=C --encoding=UTF8 astral_recovery
compose exec -T postgres pg_restore --exit-on-error -U astral -d astral_recovery < "$scratch/authority.dump"
for database in astral_authority astral_recovery; do
  compose run --no-deps --rm -T -e PGDATABASE="$database" tools python server/authority/restore_manifest.py > "$scratch/$database.txt"
done
cmp "$scratch/astral_authority.txt" "$scratch/astral_recovery.txt"
restore_elapsed=$((SECONDS-restore_start))
COMMIT="$(git rev-parse HEAD)" RESTORE_SECONDS="$restore_elapsed" node -e 'console.log(JSON.stringify({commit:process.env.COMMIT,verified:true,scope:"ci_disposable_quiesced_restore",dump_restore_compare_seconds:Number(process.env.RESTORE_SECONDS),rto_seconds:null,rpo_seconds:null},null,2))' > "$evidence/recovery-ci.json"
echo "Authority restore verified; isolated dump+restore+comparison seconds=$restore_elapsed"
