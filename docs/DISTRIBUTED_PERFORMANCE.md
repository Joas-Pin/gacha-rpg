# Distributed Performance & Production Readiness v0.0.35

Historical instructions. For v0.0.36 use [the operations schema 2 upgrade](NATIVE_PERSISTENCE.md); stop all authority runtime services before the upgrade.

Release candidate for the isolated Authority Lab. Not approved for public production. SQLite schema 6 remains unchanged. PostgreSQL authority data tables remain compatible, with additive operations schema 1. Do not re-import or re-activate the existing database.

## Upgrade existing authority

First stop writers and take an independent private pre-upgrade PostgreSQL dump. Run these commands on the host in the repository before switching versions. The old version of compose.authority.yaml does not require AUTHORITY_RUNTIME_PASSWORD.
```bash
authority() { docker compose --env-file .env.authority -p astral-authority -f compose.authority.yaml "$@"; }
authority stop api-a api-b worker
(umask 077; set -C; mkdir -p "$HOME/astral-authority-backups"; backup="$HOME/astral-authority-backups/pre-v035-$(date -u +%Y%m%dT%H%M%SZ).pg.dump"; authority exec -T postgres pg_dump -U astral -d astral_authority -Fc > "$backup"; authority exec -T postgres pg_restore --list < "$backup" >/dev/null)
```
Only after successful backup, fetch/switch to the approved branch. Append three distinct service passwords to the existing env file only if absent:
```bash
chmod 600 .env.authority
(umask 077; for key in AUTHORITY_RUNTIME_PASSWORD AUTHORITY_DISPATCH_PASSWORD AUTHORITY_OBSERVER_PASSWORD; do if ! grep -q "^${key}=" .env.authority; then printf '\n%s=%s\n' "$key" "$(openssl rand -hex 32)" >> .env.authority; fi; done)
authority build tools
authority up -d --wait postgres redis
authority run --no-deps --rm -T tools python server/authority/upgrade.py
authority up -d --build --wait --scale worker=3 api-a api-b worker dispatcher observer
authority up -d --force-recreate --wait gateway prometheus
curl -fsS http://127.0.0.1:8792/health
```
For a fresh project, generate all five credentials, run the prior activation procedure, then upgrade.py before API startup. Upgrade is idempotent and refuses an unactivated or wrongly named database. The tools service retains admin credentials; API and workers receive astral_runtime; dispatcher receives astral_dispatcher (only outbox SELECT and delivery SELECT/INSERT); observer receives astral_observer (aggregate query column privileges only, no session hash or player data). Runtime cannot change the activation flag, import manifest, schema or delete outbox events. API/workers share a gameplay DML role, not per-player isolation. Re-running upgrade rotates the three runtime passwords to the env values; stop services before changing it. Never delete volumes. To roll back before new actions, restore the verified backup into a separate database/project; after writes, downgrading via backup loses them. No automated reverse migration.

## Parallel simulation and commit

Durable campaign battle and challenge jobs read a snapshot under the shared lock, release it while Godot computes, then reacquire to reauthenticate, verify lease, revision and exact profile content, re-evaluate current catalog and commit state/reward/receipt/outbox/job atomically. Same-day validation avoids reusing a simulation across UTC rollover; stale snapshot is not applied. Independent players can simulate on separate workers; same-revision competing operations still produce at most one commit. This is optimistic compute, not independent commit transactions. Sync actions, arena, guild and account operations retain the global lock. Existing bridge has an asynchronous wait for the advisory lock, but actual domain SQL still uses synchronous calls through Python; no native Node PostgreSQL pool or complete fine-grained locking. Performance improvement is not quantified until benchmark. Worker shutdown waits for its current command; a crash is recovered through the existing lease. No game client protocol changes.

## Outbox dispatcher
A separate async psycopg service reads pending outbox rows in bounded batches, writes to a private Redis Stream astral:authority:events, and commits delivery acknowledgements in PostgreSQL. Redis Lua event-id map makes retry after lost PG acknowledgement idempotent while Redis state is intact. At-least-once delivery model; consumers must deduplicate by event_id. No external subscriber is configured. No trimming or automatic deletion; memory saturation fails closed and retains pending events. Redis AOF is not a coordinated PostgreSQL backup; independent Redis loss can lose delivered events, and replay/reconciliation of the stream from the journal remains an operator design task. No promise of exactly-once or ordered external processing. Services use native async psycopg for operations only, not the main game repository.

## Monitoring and gateway
Nginx uses Docker's DNS resolver with upstream resolve and shared zone; existing loopback endpoints remain. Prometheus http://127.0.0.1:9092 scrapes both APIs, dynamically discovers worker metrics on port 8787, and scrapes the private observer on 9101. Worker HTTP only exposes metrics internally; no commands accepted there. Compose explicitly probes worker metrics, observer dependency metrics and the dispatcher heartbeat from a successful PG/Redis cycle. Worker probe is HTTP liveness, not proof of queue progress; queue age and expired lease alerts cover progress. Gateway /, /metrics and /ready stay 404 by design. API /health checks catalog/database and Redis. Alert rules cover database/Redis unavailability, queue age, expired leases, outbox backlog and no workers (no paging configured). New metrics include parallel battle activity, command state counts, expired leases, oldest pending age, outbox backlog/delivered and dependency health. The observer queries aggregates only. Existing Grafana in scale lab is independent; use private Prometheus datasource for authority dashboards. No public port changes.

## Backup
```bash
bash tools/backup_authority.sh
```
Writes private custom PostgreSQL dump, checks archive listing and checksum, retains matching backups 14 days. Does not back up Redis; rate counters and external stream delivery state are not restored together. Schedule examples in infra/astral-authority-backup.{service,timer}.example require operator installation and deployment user adjustment; not installed automatically. Encrypt off-host backups. CI restores a stopped synthetic authority into a separate database and compares counts and SHA-256 for all 20 data tables, authority records and receipt order; reports elapsed dump/restore/verification time, not production RTO or actual RPO. Never restore over live data.

## Benchmark and release gates
```bash
ASTRAL_LOAD_PLAYERS=2 ASTRAL_LOAD_BATTLES=3 node tools/authority_benchmark.mjs
```
Only use disposable synthetic authority. Measures successful end-to-end job latency including polling, admission latency, status counts, completed battles per second and replica participation. Respects gateway pacing. Compare to tools/load_authenticated.mjs on SQLite using comparable CPU, dataset, player count and load; sync vs async protocols have different overhead, so do not infer raw DB speed. CI smoke covers competing revisions, real SIGKILL after durable claim and natural lease expiry, stale fencing token, outbox replay, runtime privilege boundaries, replica kill/recreation with DNS recovery, Redis shutdown/recovery and full restore hashes. Unit test verifies overlap eligibility and stale snapshots; actual engine throughput/overlap measurement under sustained load remains pending. Production gates: native async game repository and pool, finer locking, real worker kill during engine execution or commit, fault/soak tests, external event consumer and Redis reconciliation, TLS/ingress, dependency review and image digests, further DB permission audit, independent security audit, measured RPO/RTO, offsite retention and explicit release approval. No production deployment.
