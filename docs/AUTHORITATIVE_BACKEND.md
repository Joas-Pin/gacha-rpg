# Authoritative Distributed Backend v0.0.34

For v0.0.35, follow [the mandatory operations upgrade](DISTRIBUTED_PERFORMANCE.md) before starting APIs/workers. The commands below describe the historical v0.0.34 lab.

Release candidate for an isolated local laboratory, not a public deployment. SQLite schema 6 remains the default for development, staging, and the scale preview lab. PostgreSQL is authoritative only for the separately activated authority environment. No changes to offline saves or existing volumes.

## Architecture
Two API replicas behind Nginx, two independent durable-command workers, PostgreSQL 17 and Redis 7.4. Existing Node.js domain rules, Godot engine RPC, identity, live catalog, social/guild/arena, receipt compaction and revision checks are reused. The compatibility repository runs short synchronous SQL calls through a private worker-thread/psycopg stdio bridge; no SQL or raw credentials are accepted from clients. All authority API/worker operations use a bounded per-process gate and a PostgreSQL session advisory lock shared by every replica. This deliberately serializes rule evaluation and mutations, including cross-player updates, instead of assuming a row lock on one player is sufficient. The lock also serializes reads in this baseline. Individual SQL calls block that replica briefly; asynchronous repository refactoring and fine-grained locks are future performance work. Multiple replicas/workers improve process separation and restart recovery, not proven write throughput.

The PostgreSQL schema mirrors the existing 20 data tables plus authority control, commands and outbox. SQLite schema remains 6. Runtime has PostgreSQL-specific SQL adaptations (receipt order, string search, case-insensitive nickname/guild comparisons). Redis server-time fixed-window rate limits share counters across API replicas and fail closed on cache failure. Local in-process caps and gateway limits remain. A single API replica losing the bridge exits; supervisor can restart, connection close releases session lock. No cross-region or multi-primary guarantees.

## Activate a new empty test authority
Generate separate private credentials (never overwrite an existing file or commit it):
```bash
(umask 077; set -C; printf 'AUTHORITY_PG_PASSWORD=%s\nAUTHORITY_REDIS_PASSWORD=%s\n' "$(openssl rand -hex 32)" "$(openssl rand -hex 32)" > .env.authority)
authority() { docker compose --env-file .env.authority -p astral-authority -f compose.authority.yaml "$@"; }
authority build tools
authority up -d --wait postgres redis
authority run --no-deps --rm -T tools python server/authority/activate.py empty
authority up -d --build --wait
curl -fsS http://127.0.0.1:8792/health
```
Expected health: ok true, api 1, schema 6, backend postgres, async_actions true. Gateway binds localhost:8792; Prometheus localhost:9092, PostgreSQL and Redis private only. API replicas are named api-a and api-b; a fixed Nginx upstream sends requests to both. Restart/reload gateway after recreating replica containers to refresh DNS. No public TLS/DNS. PostgreSQL operator and runtime share the lab database role; least-privilege separation and image digest pinning remain production gates.

## Activate an imported authority instead
Use a separate empty authority project/database named astral_authority. Freeze and stop the source before taking a consistent verified schema-6 backup for a real cutover; no writes on the source after the freeze if migrating real progress. The existing data.py import/verify commands preserve all 20 tables, hashes and receipt order. Run both commands against the identical snapshot before explicit activation:
```bash
authority run --no-deps --rm -T tools python server/scale/data.py import - < "$HOME/source.sqlite"
authority run --no-deps --rm -T tools python server/scale/data.py verify - < "$HOME/source.sqlite"
authority run --no-deps --rm -T tools python server/authority/activate.py imported
authority up -d --build --wait
```
Activation requires the import manifest, rechecks all 20 target table digests, the database name, libc C/POSIX locale, UTF-8 and no existing preview jobs. Empty activation rejects populated data; repeat activation is rejected. The import tool refuses an activated authority. Existing SQLite account/session/receipt state is retained. Source freeze and client endpoint change are explicit operator tasks, not performed automatically. Do not use the old astral_shadow PostgreSQL as authority or run preview workers there against this new database. Do not dual write. After activation, a rollback to a pre-cutover SQLite backup would lose newly committed PostgreSQL actions; only safe before new writes or with a verified reconciliation plan, which is not implemented. Keep the source offline and private; no destructive restore.

## API and durable commands
Existing /v1/action stays synchronous and compatible. POST /v1/jobs accepts the same action JSON, bearer, expected revision and Idempotency-Key. Admission records the normalized operation, player, revision, fingerprint and hashed session token. Same key/fingerprint returns existing state/result; different fingerprint is 409. A job reserves its key across synchronous and asynchronous routes. GET /v1/jobs/{uuid} is owner-only and returns 202 with job_pending, job_id and uncertain:true, or the original action result/status. Successful terminal results are read from the normal receipt store; compacted receipts return 410 committed:true. Deterministic failures are terminal; exhausted infrastructure retries return job_attempts_exhausted as 409, not an ambiguous 503. A queued job revalidates session and revision at execution; same-key resubmission can refresh the authorization before execution. Logout/recovery/expiry before execution can revoke the job. Expired event/season/catalog state is evaluated at execution time. Accepted jobs cannot be canceled yet. Commands are bounded to 1000 active globally and 3/player; terminal metadata retained indefinitely. No automatic retry with a new key or revision.

Workers claim using FOR UPDATE SKIP LOCKED inside the global lock and a 45-second fenced lease, max three attempts, 2-second backoff. They acquire the lock again, validate lease and current session, execute existing rules, and atomically commit player profile, revision, live/guild/arena state, receipt, outbox and successful terminal job. An expired/stale lease cannot commit. Worker crash before commit rolls back; retry can simulate again, but no double rewards. A normal synchronous mutation also adds an outbox row. Outbox contains id, player, revision, operation and timestamp; unique player/revision. It is a transactional journal only; no broker publication, event delivery or consumption service yet. Keep private, retention policy pending.

Godot recognizes async_actions on successful profile responses, submits through /v1/jobs, polls a bounded number of times and retains pending key/body on uncertainty. Retrying the pending action reuses the original key and body; pending state remains RAM-only like the existing client. Local SQLite continues to use /v1/action. No offline sync introduced.

## Recovery and testing
CI creates synthetic populated SQLite source, imports/compares PostgreSQL, activates authority, logs in across replicas, tests synchronous replay, durable admission and ownership, competing revisions, injected expired lease, fenced completion, outbox count, rollback, Redis shared limit and a pg_dump/restore into a separate disposable database. The prior scale CI remains intact. Additional authority tests exercise case-insensitive nickname uniqueness, guild approval/contribution and conservation of both PvP ratings across a durable arena command. The same Godot HTTP integration suite runs against the authority after the concurrency assertions. No live player data used. Backup via private pg_dump -Fc of the authority database, verify with pg_restore --list, copy to encrypted off-host storage. Stop API/worker for a coordinated recovery drill; restore into a separate database first and validate player, receipt, command and outbox state. Existing v0.0.33 backup script targets the scale project only. No automated authority backup or reverse migration. RPO/RTO, throughput, real kill/restart soak, all-endpoint PostgreSQL parity, security review and release approval remain outstanding. No production cutover has been performed.

## Local smoke
```bash
authority ps
curl -fsS http://127.0.0.1:8792/health
curl -i http://127.0.0.1:8792/v1/social
curl -i http://127.0.0.1:8792/metrics
authority logs --tail=30 api-a api-b worker
```
Expected unauthorized social=401, gateway metrics=404. Use Godot online endpoint http://127.0.0.1:8792 on the host. Never use this URL on a remote Android phone expecting host loopback. Review worker logs and the private Prometheus scrape before expanding scope.
