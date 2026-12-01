# Astral Live Service Foundation (development only)
Node 22.13+ and Godot 4.5.2. SQLite schema v1 (node:sqlite), WAL; anonymous player ID, hashed bearer, 30-day fixed session lifetime. No password/recovery/account linking. Logout permanently revokes the only credential; test accounts may become inaccessible. No paid features or analytics.

Run from repository root after Godot import: `node server/server.mjs`; or `docker compose up --build` (amd64 image recipe). Listener defaults to loopback; Compose exposes loopback only. Use a dedicated test volume. `ALLOWED_ORIGIN` enables exactly one browser origin; never expose this HTTP service publicly. Android real-device TLS/permissions and browser CORS need validation.

## API v1
- GET /health: database availability (not a full engine probe).
- GET /v1/catalog: read-only versioned banner metadata and currently active event windows from server/catalog.json; restart to reload. Does not change actual summon rules or grant event rewards.
- POST /v1/session: new isolated player, token returned once, player_id, expires_at (Unix milliseconds), revision 0.
- GET /v1/profile: bearer, server snapshot and revision.
- POST /v1/action: bearer, Idempotency-Key (16–96 ASCII letters/digits/_/-), JSON {op,revision,...inputs}. Operations: summon, upgrade(id,kind), formation(ids), battle(stage). Server computes all costs, outcomes and rewards. Repeated successful key+same operation+revision returns original response; changed payload/key collision or stale revision gives 409. Refresh after a revision conflict; do not retry a stale action with a different key without user confirmation.
- POST /v1/logout: revoke current token.
- Errors: JSON {ok:false,error}; 401 unauthorized/expired, 409 conflict, 429 rate limit, 503 busy. Retry uncertain actions with the same key and revision. Successful receipts retained up to 2048 per player, then mutation is rejected rather than forgetting replay protection.

## Persistence and limitations
Each RPC runs on an isolated temporary cfg, then SQLite commits updated profile, revision and receipt in one transaction. No direct client balance/save uploads. Existing prototype .cfg files are NOT automatically imported; old tokens do not work against SQLite. Retain original files separately. DB contains test player state; backup consistently using SQLite backup tooling, not copying only the WAL database during writes. Single-process lab; per-IP limits are not distributed, no recovery, TLS termination, monitoring, data deletion workflow or production review. Anonymous sessions are not production authentication. No automatic offline/online merge; remote snapshots are displayed separately in Godot's opt-in lab. No network on startup. Lost response to initial session creation can orphan a test account. Receipt quota and expiry require production lifecycle design.

## v0.0.27
Schema 2 migra automaticamente o SQLite v1. Os fluxos de conta permanente, recuperação por código e refresh são descritos em [Cloud Identity](../docs/CLOUD_IDENTITY.md). O prazo de 30 dias acima continua válido para sessões de convidados; contas vinculadas usam access/refresh separados. Faça backup antes da atualização.

## v0.0.28
New /v1/action ops equip(id,relic), claim_daily(index,day), claim_achievement(index). Snapshot extends with progression metadata. Campaign includes relics, bonds and battle history. SQLite schema remains 2. See [cloud gameplay](../docs/CLOUD_GAMEPLAY.md).

## v0.0.30
Schema 3 migration and persisted live catalog. GET /v1/live (authenticated) provides active catalog, server clock and player state; GET /v1/catalog remains public. New actions banner_pull, event_battle, event_claim, login_claim require catalog_version. See [live events](../docs/LIVE_EVENTS.md) for backup and admin CLI.

## v0.0.31
SQLite schema 4, authenticated GET /v1/social?q=... and social operations through revision/idempotency protected /v1/action. Arena uses server-owned hero snapshots and no currency rewards. See [social and arena](../docs/SOCIAL_ARENA.md).

## v0.0.32
Schema 5. Optional hardened runtime (ASTRAL_HARDENED=1), bounded read workers, private staging metrics (ASTRAL_METRICS=1), moderation CLI and online consistent backup verification. See [production readiness](../docs/PRODUCTION_READINESS.md). Never expose the lab directly.

## v0.0.33
Schema 6 receipt compaction, HTTP 410 receipt_compacted means the action was previously committed; refresh before explicit new action. The last 256 full responses are retained per player; permanent fingerprints forbid duplicate application. See [data scalability](../docs/DATA_SCALABILITY.md) for the isolated PostgreSQL shadow and preview worker lab.

## v0.0.34
Optional ASTRAL_BACKEND=postgres uses the shared gameplay API via a bounded PostgreSQL compatibility repository; ASTRAL_ROLE=command-worker runs durable commands. The regular local runtime remains SQLite schema 6. See [authority guide](../docs/AUTHORITATIVE_BACKEND.md) for activation, async API, locks, recovery and limitations.

## v0.0.35
Existing authority instances require an explicit operator upgrade before restarting API/workers. See [upgrade and operational checks](../docs/DISTRIBUTED_PERFORMANCE.md). SQLite schema 6 unchanged.

## v0.0.36
Stop the authority stack and back up before upgrading to operations schema 2. New consumer and Grafana credentials; native pg/Redis driver target. See [upgrade instructions](../docs/NATIVE_PERSISTENCE.md). SQLite schema 6 unchanged.

## v0.0.39
Use a new astral-beta project and explicit beta_admin.py init; lab mode refuses a beta-initialized database. See [closed beta procedures](../docs/CLOSED_BETA.md).
