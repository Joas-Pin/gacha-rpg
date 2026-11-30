# Native Persistence & Production Release Gates v0.0.36

Status: local authority release candidate, NOT public production. SQLite schema 6 unchanged. PostgreSQL authority ops schema 2 adds consumed_events. No new player migration. Do not run old and new runtimes together. Native Node pg/Redis driver replaces the Python stdio gameplay bridge; Python remains for operator migration and async operational services. Driver uses a bounded max-two-connection pool per runtime process with a pinned connection for advisory locks and transactions. Current domain helpers still make synchronous calls across a worker thread; health queries and lock wait are asynchronous. A full async domain repository, multiple concurrent requests per replica, and lock-free cross-player writes remain unfinished. Direct dependencies pinned in Docker; transitive npm lockfile and image digests are not pinned yet. No security certification.

## Existing Authority Lab upgrade

On the OLD version, stop every authority writer and operational service, then take a private verified pre-upgrade dump:
```bash
cd /opt/astral/gacha-rpg
authority stop api-a api-b worker dispatcher observer gateway prometheus
bash tools/backup_authority.sh
```
Keep this backup separately; no down -v. After CI approval, fetch/switch to the new branch. Keep all existing credentials and add two new ones:
```bash
chmod 600 .env.authority
(umask 077; for key in AUTHORITY_CONSUMER_PASSWORD AUTHORITY_GRAFANA_PASSWORD; do if ! grep -q "^${key}=" .env.authority; then printf '\n%s=%s\n' "$key" "$(openssl rand -hex 32)" >> .env.authority; fi; done)
authority build tools
authority up -d --wait postgres redis
authority run --no-deps --rm -T tools python server/authority/upgrade.py
authority up -d --build --wait --scale worker=3 api-a api-b worker dispatcher observer consumer
authority up -d --force-recreate --wait gateway prometheus
authority up -d --wait grafana
curl -fsS http://127.0.0.1:8792/health
```
Expected upgrade output: Authority operations schema 2 and runtime roles ready. No re-import or activation. For fresh installs follow v0.0.34 activation first, supply all seven credentials, run upgrade.py, then start new services. Rollback requires separate pre-upgrade restore; backup rollback after new writes loses those writes. Redis event state is not part of PostgreSQL dump; repair as below. Never expose the private lab.

## Domain locking
The worker obtains global shared advisory lock 87234001 then a player-specific advisory lock (namespace 87236, hashtext player ID). Independent queued campaign battles and PvE challenges can commit concurrently; same player is serialized. All synchronous requests, queue admission/claim, identity, social, arena, catalog and other domains still acquire the exclusive global lock, so cannot interleave with shared commits. Hash collisions serialize unrelated players rather than corrupt state. Exact snapshot, revision, session and lease checks remain. SQLSTATE 40001/40P01/55P03 map to retryable HTTP 503; durable worker uses existing bounded attempts and same job identity, no blind rebase. No generic retry of potentially committed transactions. CI tests lock overlap, mutual exclusion, a real PostgreSQL advisory-lock deadlock with rollback, unlock after exception and existing same-revision/economy/arena regressions. This is limited granularity, not a fully async domain model or unrestricted horizontal write scaling.

## Consumer and recovery
Consumer group astral-authority-consumers receives from astral:authority:events. It validates every event against PostgreSQL outbox and inserts an immutable consumed_events receipt before ACK. XAUTOCLAIM recovers pending deliveries after 30 seconds. Duplicate event IDs cannot create duplicate receipts. Invalid messages remain pending for review; no gameplay or third-party side effects. Separate astral_consumer role can read outbox and insert/select consumer receipts, cannot modify players. Outbox and receipts have no automatic retention; track disk growth. Redis Streams delivery remains at least once.

After Redis data loss, stop API/worker/dispatcher/consumer; preserve the PostgreSQL journal. Run:
```bash
authority stop api-a api-b worker dispatcher consumer
authority run --no-deps --rm -T tools python server/authority/reconcile.py repair
authority up -d --wait --scale worker=3 api-a api-b worker dispatcher consumer
```
Repair holds the shared gameplay gate exclusively and the dispatcher lock, checks mapped stream entry fields, republishes missing ones, and updates PG delivery acknowledgements in batches; safe to rerun after interruption. No Redis flush or deletion on real deployments. Existing consumed receipts deduplicate replay. Does not recover rate-limit counters or guarantee historical ordering; external consumers need their own reconciliation contract. CI deletes only the two event keys in a disposable lab then verifies reconstruction, redelivery and unchanged receipt cardinality.

## Observability and benchmark
Grafana: http://127.0.0.1:3002, user astral_admin, password from .env.authority; optional dashboard profile, provisioned datasource and dashboard. Prometheus http://127.0.0.1:9092. Metrics include astral_authority_events_consumed. Existing health and worker metrics remain.
```bash
ASTRAL_LOAD_PLAYERS=2 ASTRAL_LOAD_DURATION_SECONDS=300 node tools/authority_benchmark.mjs
```
Synthetic loopback only, 10–300 seconds, 1–4 players, paced gateway requests, exact idempotency on uncertain responses. The duration is an admission window: final in-flight jobs can finish after it. Run on disposable accounts and save output. This bounded soak is not a capacity certification.

## Release gates (fail closed)
Run node tools/release_gate.mjs PATH_TO_PRIVATE_EVIDENCE_DIR. It reads evidence.json in that directory, bound to current git HEAD and policy version 1, with artifacts ci, benchmark, recovery, review; each entry has relative path and SHA-256. CI evidence JSON: commit, game/android/live each success. Benchmark: actual output of authority_benchmark.mjs (includes checkout commit, not a remote image attestation). Recovery JSON: commit, verified, rto_seconds, rpo_seconds measured in target-like environment. Review JSON: commit and each policy manual item with approved, reviewer, reference. All evidence must be collected for that build; the checker validates integrity and thresholds, not truth of manual statements. Missing evidence blocks release. Default provisional policy in infra/production-release-policy.json requires 300s, 50 completed battles, >=0.2 battles/s, p95 <=6000ms, no 5xx/network failures, both replicas, RTO <=300s, RPO <=3600s and independent reviews. Operator must approve targets and evidence; these are chosen initial lab targets, not measured guarantees. Never commit private evidence. No auto-deploy. CI restores in a disposable separate database and compares the additional consumer table; target RPO/RTO remain unmeasured. Security audit, full async refactor, locked dependency resolution, TLS, per-environment budgets, device validation and sustained production-like load remain blockers.
