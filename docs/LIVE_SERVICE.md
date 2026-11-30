# Live Service Foundation v0.0.26
Offline client profile remains authoritative only for offline play. Online identity starts fresh in a separate SQLite player; untrusted offline exports never become currency online. Godot HTTP lab in Ajustes > Online experimental can create/resume a bearer session, read snapshot and perform one server-authoritative summon (retry same key on uncertain failure in the same running client). Session key is held in RAM; user may explicitly copy and keep it privately. No background sync, secure device vault, full online UI, account linking or automatic save merge.

Client accepts HTTPS origins and HTTP localhost/127.0.0.1 for development only; redirects disabled. Browser needs exact allowed origin, Android/physical device network behavior not verified. Do not use public deployment without TLS and security review.

Server pipeline: authenticate hashed token > validate revision and idempotency > run Godot rules on temporary cfg > SQLite transaction of new profile + revision + receipt > return snapshot. Profile is server-side source of truth; refresh on conflict. API catalog metadata is read-only (no dynamic rule overrides or event reward delivery). Schema version 1 initializes on new DB; existing cfg prototype data not migrated.

Deployment: Docker Compose local development, persistent named volume, loopback mapping, healthcheck. CI covers real HTTP + Godot, replay, restart, conflict, forged input, invalid token, expiration, revocation and account isolation. Godot headless HTTP client integration and Docker build/runtime smoke are additional CI gates. Android Internet permission is enabled for the opt-in lab. Before production: real authentication/recovery, secure storage, distributed rate limits, service-level monitoring, durable DB backups, restore drills, migration of real data, security and privacy review. No production service provisioned.

## v0.0.27
See [Cloud Identity](CLOUD_IDENTITY.md) for the schema v2 upgrade and opt-in account operations. Guest tokens and remote profiles from SQLite v1 remain compatible; old pre-SQLite CFG tokens remain unsupported. No production deployment or secure credential vault.
