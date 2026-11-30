# Dynamic Live Events v0.0.30
SQLite schema 3 adds live_catalog, live_definitions and live_players; existing profiles, sessions, receipts and offline save format are unchanged. Before updating, stop Compose and back up the complete volume as in CLOUD_IDENTITY.md (use a v2 backup filename). Do not use down -v. Older images reject schema 3; rollback requires the full pre-migration backup. Health now returns schema:3.

Catalog defaults to version 1, standard banner, 30 gold/20 crystals daily presence, and sample December 2026 events plus a Seraphine banner (Dec 1 UTC inclusive to Jan 1 UTC exclusive). These are initial test content, not a live production calendar. The server stores the catalog in SQLite on first start, and does not overwrite an existing catalog on rebuild.

## Admin CLI (local trusted operator)
```bash
node server/admin.mjs validate server/catalog.json
docker compose exec -T astral node server/admin.mjs show
# edit a local copy; increase version for every publish
docker compose exec -T astral node server/admin.mjs publish - < catalog-next.json
```
No admin HTTP endpoints. Only operators with Docker/database access can publish. Validation limits catalog size, dates, supported existing SSR IDs and rewards. Definitions with the same ID are immutable even after removal; use a new unique ID for changed rules or a new season. A new banner ID begins a new independent pity counter. Existing receipts are returned before checking current catalog, preserving safe retries even after expiry. New actions use the catalog and UTC clock at acceptance by the processing queue. Publish is atomic; changes apply on the next request. No APK rebuild or server restart required; clients synchronize explicitly.

## Gameplay
Standard banner unchanged: 100 crystals per pull, base SSR 5%, SR 25%, R 70%, guaranteed SSR by 30. Temporary banners use the same rarity distribution and cost, 50% of SSR outcomes go to the featured SSR (2.5% per ordinary pull; each other SSR 1.25%). Pity only guarantees SSR, not featured; independent per immutable banner ID, persists after expiry. No real-money purchases. Existing art/roster only.
GET /v1/live returns catalog, UTC server_time/day, player live state, revision. New actions use catalog_version: banner_pull {banner,count:1|10}; event_battle {event}; event_claim {event}; login_claim {day}. Regular successful server battles and summons contribute to active missions; event_battle uses a fixed unlocked campaign stage with replay, no normal campaign reward, affinity or history mutation. Challenge wins count only for that event. Event claims and presence (one claim per UTC day, no automatic login grant) persist with profile and receipt in one transaction. No claim after event ends; no retroactive progress. Clock displayed is the last server sample, not live countdown. Old clients retain standard actions; new live UI requires v0.0.30 backend. The service remains local, single-process lab. Admin access control is filesystem/Docker access; production review, content approval, storage limits and device testing remain pending.
