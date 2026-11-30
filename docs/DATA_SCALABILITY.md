# Production Data Architecture & Scalability v0.0.33

Status: isolated scale laboratory, not a production cutover. The regular API and existing staging continue to use SQLite schema 6 and one serialized writer. PostgreSQL is a verified snapshot copy, not live authority. Redis protects admission of preview jobs, not existing API requests. Workers compute battle previews from frozen server-owned snapshots; they cannot grant currency, change rankings or modify imported profiles. No public endpoints for this queue. The project deliberately does not claim live horizontal write scaling or equivalent PostgreSQL vs SQLite performance.

## 1. SQLite migration and receipt lifecycle
Schema 6 adds receipt_tombstones. Backup the stopped schema-5 volume before upgrade, as in PRODUCTION_READINESS.md; earlier binaries reject schema 6. Keep the original backup for rollback. No deletion of volumes. The last 256 full receipts per player are retained in insertion order; successful older keys and fingerprints are kept indefinitely as compact tombstones. Existing receipts are compacted on the next successful action, transactionally. Same recent key and fingerprint returns identical response; old compacted key and same fingerprint returns HTTP 410 with committed:true and current revision. Different fingerprint returns 409. Never reapply the mutation or automatically create a new key. Client refreshes explicitly; old replay details are unavailable. This removes the former lifetime cap of 2048, but tombstone storage still grows and needs capacity planning.

## 2. Independent scale stack
Use unique generated secrets, preserve them across restarts. Never commit .env.scale.
```bash
(umask 077; set -C; printf 'SCALE_PG_PASSWORD=%s\nSCALE_REDIS_PASSWORD=%s\nSCALE_GRAFANA_PASSWORD=%s\n' "$(openssl rand -hex 32)" "$(openssl rand -hex 32)" "$(openssl rand -hex 32)" > .env.scale)
docker compose --env-file .env.scale -p astral-scale -f compose.scale.yaml up -d --build --wait
docker compose --env-file .env.scale -p astral-scale -f compose.scale.yaml ps
curl -fsS http://127.0.0.1:8791/health
```
Scale source API: localhost:8791 through Nginx, independent empty SQLite volume. PostgreSQL 17 and Redis 7.4 only on private backend network, PostgreSQL SCRAM auth, Redis AOF/password. Prometheus localhost:9091, Grafana localhost:3001 (user astral_admin, password from private env file). Provisioned datasource and dashboard monitor the SQLite API and engine, not yet PostgreSQL/Redis job metrics. Two separate Godot workers by default. Images are version tags and Python direct dependencies pinned; image digests, dependency hashes, TLS and supply-chain review remain release gates. Docker operators can inspect environment secrets; do not expose Docker socket. Resource budgets are provisional.

## 3. Verified migration
Create synthetic players using the scale API or explicitly use a private, verified schema-6 SQLite backup. Never copy live SQLite main file without WAL snapshot. Do not import real account data into an untrusted lab; snapshots include password hashes, token hashes, profiles and receipts. The command accepts stdin (up to 1 GiB) or a file available in the tools container. PostgreSQL database must be initialized with libc C/POSIX collation and character classification, UTF-8 encoding and empty data tables. Locale metadata is read from pg_catalog.pg_database (SHOW lc_collate is not supported on PostgreSQL 16+). Migration failures report SQLSTATE without exposing database error details or source values. All 20 tables, foreign keys, nullable fields, exact JSON/profile text, 64-bit integers and receipt insertion order are preserved; per-table SHA-256 and count validated inside one transaction. The target manifest is committed only after verification. Duplicate import is rejected; no destructive overwrite. Job tables are independent. No replication or dual writes: source changes after snapshot are not mirrored. Verify uses the exact same snapshot.
```bash
scale() { docker compose --env-file .env.scale -p astral-scale -f compose.scale.yaml "$@"; }
scale exec -T astral node server/backup.mjs backup /tmp/scale-source.sqlite
(umask 077; scale exec -T astral cat /tmp/scale-source.sqlite > "$HOME/scale-source.sqlite")
scale exec -T astral rm /tmp/scale-source.sqlite
scale run --rm -T tools python server/scale/data.py import - < "$HOME/scale-source.sqlite"
scale run --rm -T tools python server/scale/data.py verify - < "$HOME/scale-source.sqlite"
```
Use a unique source filename; do not overwrite your previous verified snapshot. A second migration needs a new shadow database/project. Data transfer checks content parity, not full behavioral equivalence of all live SQL statements. PostgreSQL constraints have explicit ASCII case-insensitive nickname/guild indexes; complete runtime query abstraction and transaction/identity/arena locking remain future work.

## 4. Durable preview jobs
```bash
job="$(cat /proc/sys/kernel/random/uuid)"
scale run --rm -T tools python server/scale/jobs.py enqueue "$job" PLAYER_UUID 1
scale run --rm -T tools python server/scale/jobs.py status "$job"
scale up -d --scale worker=3 worker
```
Use an imported synthetic player UUID. Identical job UUID/player/stage returns the existing job; different parameters conflict. Up to 1000 queued/running jobs; Redis atomic fixed-minute admission max 60 global and 10/player, fail closed if Redis unavailable. Workers use PostgreSQL FOR UPDATE SKIP LOCKED and 45-second leases, unique fencing token, max three attempts, five-second retry backoff; engine timeout 15 seconds. Expired jobs can be recomputed, never committed by an obsolete lease. Completion stores preview result only, clears profile copy. No guarantees of exactly-once execution; one fenced completion. Job output may contain combat state, keep operator-only. Terminal jobs are retained until operator-managed retention is designed. No durable mutation API or job polling in Godot UI. Redis is not a cache of authoritative state.

## 5. Backup and restore
```bash
bash tools/backup_scale.sh
```
Script creates private PostgreSQL custom dump and verified SQLite online backup, checks archive readability, writes SHA-256 manifest, retains matching files for 14 days only after successful backup. No scheduler enabled; configure host cron or systemd only after testing. Two independent snapshots are not a coordinated live cutover. Encrypt off-host and control retention/access; PG dump may include private imported data. CI restores pg_dump into a distinct empty database and re-verifies source manifest; existing SQLite isolated restore regression remains. RPO/RTO and backup scheduling not measured on target host. Do not restore over running database.

## 6. Authenticated benchmark
```bash
ASTRAL_LOAD_PLAYERS=2 ASTRAL_LOAD_BATTLES=4 node tools/load_authenticated.mjs
```
Loopback only, creates synthetic guest accounts and actual server battles on stage 1, retains each idempotency key for retries, never auto-rebases, separates successful battle latency from rejected attempts, reports status and completed count. Respect gateway rate; repeated runs can hit guest rate limit. No production performance claim. Run on empty disposable scale source, not real player database. CI also exercises concurrent distinct mutations, PostgreSQL migration/restore, worker lease recovery, two parallel workers and Redis admission. These are correctness/smoke tests, not capacity/soak certification.

## 7. Cutover gates
Before enabling PostgreSQL as live authority: implement runtime repository and transactions, preserve auth/recovery/receipt semantics, lock all affected player/guild/arena rows, design durable command commit protocol and fencing across API replicas, verify all regression tests against both databases, establish coordinated freeze/import/validation/rollback, distributed API rate limits, monitor PG/Redis/worker resources, test authenticated load and failure injection, resolve backup and data retention requirements, independent security review and explicit release approval. No production deployment or public DNS in this sprint.
