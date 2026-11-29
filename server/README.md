# Local authoritative API prototype
This optional backend runs the same GDScript combat and economy engine headlessly instead of trusting client-reported rewards. Node 22+ and Godot 4.4.1 are required; no npm dependencies.
- GET /health
- POST /v1/session: creates an anonymous profile and returns a random bearer token once.
- GET /v1/profile: bearer authentication.
- POST /v1/action: JSON action summon, upgrade (id/kind), formation (ids), battle (stage); outcome and reward are computed on the server. Client seed, outcome, balances are ignored.
Run from repo root after Godot import: node server/server.mjs. Tests: node --test server/server.test.mjs. Default listener is loopback 127.0.0.1:8787; profiles live in server-data/ (not tracked). ALLOWED_ORIGIN is opt-in. Never publish the storage directory or bearer tokens.
This is a local proof, not a production service: one process and serialized filesystem state, no recovery, account linking, cloud synchronization in client, idempotency, database, TLS, distributed limits or security review. Do not expose publicly yet. Offline client remains unchanged and no real player data is collected. Production should migrate state to transactional PostgreSQL, add identity/recovery, HTTPS and abuse controls before connecting the client. No paid summons.
