# Production Infrastructure & Security Hardening v0.0.32

Status: local/staging release candidate, NOT approved for internet exposure. SQLite schema 5 adds social_blocks, social_reports, rate_windows; existing data retained. Back up the stopped schema-4 volume before rebuilding. Earlier binaries reject schema 5. Restore only from a verified pre-migration backup when rolling back. Never down -v on the real project.

## Architecture and rationale
One API instance and one serialized mutation queue preserve the existing atomic profile, receipt, guild and two-player rating transactions. Independent bounded read workers run profile reads concurrently using immutable profile snapshots; each worker invokes an isolated Godot subprocess. Max default two reads plus one write, no persistent Godot processes. Revisions protect against stale client writes. Queue admission bounds and waiting deadlines reject before execution; engine timeout 15 seconds. In-flight writes may finish after client disconnect; retry same key. No durable asynchronous job API, no horizontal write scaling. PostgreSQL and Redis are intentionally NOT installed: porting the SQL, transactional locking, receipt replay, authentication rotation and cross-player rating atomics needs a dedicated migration and verified concurrency tests. Redis alone would not make those invariants safe. Persistent rate windows in SQLite plus gateway limits are sufficient for this isolated staging baseline. Next decision requires measured database latency, queue saturation, disk/receipt growth and engine memory. Receipt quota 2048/player remains a release blocker; do not silently delete successful receipts. A future archival/tombstone policy must preserve retry semantics.

## Run staging
Use a separate Compose project, data and metrics volumes. Default API remains localhost:8787, staging gateway localhost:8790, Prometheus localhost:9090. No public DNS, TLS or cloud firewall changes. Do not change bind addresses to 0.0.0.0 on the host.
```bash
docker compose -p astral-staging -f compose.staging.yaml up -d --build
docker compose -p astral-staging -f compose.staging.yaml ps
curl -fsS http://127.0.0.1:8790/health
curl -i http://127.0.0.1:8790/metrics # 404 at gateway
docker compose -p astral-staging -f compose.staging.yaml logs --tail=50 astral
node tools/load_service.mjs
```
Staging is empty by design. Only synthetic accounts. Gateway overwrites X-Astral-Client-IP and strips spoofable forwarding headers; only enable ASTRAL_TRUST_PROXY when direct API is inaccessible to untrusted clients. Prometheus scrapes internal metrics; the gateway rejects /metrics and /ready. No credentials, raw IPs, nicknames, payloads, query strings or tokens in operational logs. Metrics labels are bounded routes/method/status, no user analytics. Prometheus alerts are rules only, no paging delivery. Grafana dashboard JSON can be imported into an existing private Grafana with Prometheus data source; Grafana server not deployed. Current images use version tags, not verified digest pins; supply-chain scan and TLS are still required before public launch.

## Rate limits and safety
Hardened mode adds persistent fixed UTC-minute limits: 600 global requests, 120/IP, 20 identity/IP, 12/name, 6 guest creations/IP, 30 actions/player; gateway 2 requests/s with burst 20, 10 connections/IP. Fixed windows allow boundary bursts. Identity subjects hashed; these are anti-abuse controls, not proof of unique human identity. Original local development limits unchanged. 429/503 Retry-After, no auto-rebase. API /ready reports admission state; /health retains schema metadata. Non-root containers, dropped capabilities and no-new-privileges, staging read-only app root with temporary filesystem. Stop with grace period, no direct internet exposure.

Blocking removes friendships and excludes both parties from player discovery, personal ranking views and matchmaking; existing shared guild membership/administration and match history remain. Reports have fixed categories, max five/day and one per target/day, no arbitrary text, no automatic punishment. Review by trusted local operator:
```bash
docker compose exec -T astral node server/moderation.mjs list
docker compose exec -T astral node server/moderation.mjs resolve REPORT_UUID reviewed
```
Reports are allegations, not verified cheating. No automatic bans or human moderation service.

## Backup and restore drill
Use a stopped-volume archive before schema migration as in SOCIAL_ARENA.md. New backup utility uses SQLite VACUUM INTO for a consistent online snapshot including committed WAL data; verifies integrity and foreign keys, writes with no overwrite and private permissions. For example:
```bash
docker compose exec -T astral node server/backup.mjs backup /tmp/astral-backup.sqlite
docker compose exec -T astral node server/backup.mjs verify /tmp/astral-backup.sqlite
(umask 077; mkdir -p "$HOME/astral-backups"; docker compose exec -T astral cat /tmp/astral-backup.sqlite > "$HOME/astral-backups/astral-v5-$(date +%Y%m%d-%H%M%S).sqlite")
docker compose exec -T astral rm /tmp/astral-backup.sqlite
```
Use a unique temporary filename on repeated runs. Treat backups as secrets (account hashes, hashed tokens, profiles), encrypt off-host and verify checksum. Restore only into a new isolated empty volume first: stop target, copy verified SQLite file as /data/astral.sqlite owned by uid/gid 1000, mode 0600, no stale -wal/-shm files, start matching version and verify health/profile/receipts. Never overwrite a running database. CI tests backup to fresh file and restore into isolated directory, not the user's database. RPO/RTO not measured; no automated offsite backup schedule enabled.

## Release gates
CI runs existing regression, security/concurrency/backup tests and loopback staging smoke. Synthetic load tool reports actual status codes and p50/p95; 429 expected under burst. It is not capacity certification. Before real players: independent security review, TLS and ingress trust, abuse handling/anti-Sybil, backup restore and retention in target environment, load/soak benchmarks with authenticated battles, storage and cost budgets, asset/legal review, device testing and human release approval. No automated production deploy.
