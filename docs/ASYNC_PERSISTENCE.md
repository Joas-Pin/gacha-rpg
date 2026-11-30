# Fully Asynchronous Persistence & Production Security v0.0.37

Status: private Authority Lab release candidate, NOT public production. SQLite remains default (schema 6); PostgreSQL authority ops schema 2 unchanged. No new migration, credential or player import. Independent audit, target-like capacity/restore evidence, actual dependency lock commit and image/action digest pinning are release blockers.

## Persistence and concurrency

The gameplay PostgreSQL runtime uses native pg and Redis promises directly. No Atomics.wait, synchronous driver bridge or persistence worker thread. One shared domain program runs synchronously on SQLite and asynchronously on PostgreSQL via server/flow.mjs. A SQLite transaction never yields control to the event loop. PostgreSQL transaction callbacks await every query on one pinned client; failure propagates back into the domain program, which rolls back. Uncertain sessions are discarded, never silently reconnected or generically replayed.

The default pool is four connections per runtime process (ASTRAL_PG_POOL=2..8), bounded admission 16, SQL statement timeout 5s, lock timeout 3s, advisory admission 8s. Two local mutation workers are allowed only for the PostgreSQL runtime. Each async request owns its client via AsyncLocalStorage; bounded queues bind the submitting context to avoid leaking another request's session. Idle pool errors are discarded and Redis admission fails closed. Health/ready queries do not acquire a gameplay lock.

Lock order is global then player, never reversed:
- Read-only HTTP requests and queued PvE snapshot reads use the global shared lock and a REPEATABLE READ READ ONLY transaction. They observe one consistent snapshot even while other players commit.
- Direct non-social gameplay mutations (including summons, upgrades, formation and PvE) use global shared then authenticated per-player advisory lock. Auth is revalidated inside the write queue. Same player serializes; disjoint players can execute concurrently. Queued PvE commit retains its per-player lock and exact snapshot/revision/session/day/lease revalidation.
- Identity, social, arena, catalog and job admission/claim remain globally exclusive to preserve cross-player invariants and queue quotas. There is no claim of unrestricted concurrent cross-player writes. Lock contention can still produce bounded 503; retry only the same idempotency key/revision on uncertainty.

CI includes existing SQLite/Godot and PostgreSQL restore/fencing/redelivery tests, shared domain parity with an async fixture, real PG same-pool session overlap, read-only snapshot, cross-context queue ownership and advisory deadlock rollback, concurrent direct-action replay. Production load and query-plan tuning remain outstanding.

## Update an existing private lab

Before switching versions, stop authority writers and the gateway on v0.0.36, verify a backup using the existing operator commands:
```bash
authority stop api-a api-b worker dispatcher observer consumer gateway
bash tools/backup_authority.sh
```
After the PR is approved, switch to the new code, then:
```bash
authority up -d --build --wait --scale worker=3 api-a api-b worker dispatcher observer consumer
authority up -d --force-recreate --wait gateway prometheus
curl -fsS http://127.0.0.1:8792/health
```
Do not mix old and new authority runtimes. Do not use down -v. No schema upgrade or reactivation is required from v0.0.36; older versions must follow their documented migrations first.

## Optional TLS-only private ingress

Requires Docker Compose >=2.24.4. Supply an approved certificate chain and matching key as fullchain.pem and privkey.pem in a private directory outside the repository/build context. The non-root Nginx container runs as UID/GID 101; ensure the directory is traversable and the private key readable by that user only (e.g. owner 101, mode 0600, or restricted group 101 and mode 0640). No private key in Git. The certificate must match the hostname/IP clients use.

```bash
export ASTRAL_TLS_DIR=/secure/astral/certs
authority -f compose.authority.tls.yaml config --quiet
authority -f compose.authority.tls.yaml up -d --force-recreate --no-deps gateway
curl --cacert /secure/astral/trust/ca.pem https://127.0.0.1:8793/health
```
Use system trust instead of --cacert for a publicly trusted chain. The override REPLACES the plaintext host port with 127.0.0.1:8793, TLS 1.2/1.3 and HSTS; metrics/ready stay private; forwarded client IP headers are overwritten. It does not bind 0.0.0.0, obtain certificates, automate renewal, add a public DNS endpoint, or encrypt the internal isolated container network. CI exercises the override with an ephemeral self-signed certificate trusted explicitly, verifies the old port is gone and rejects an untrusted cert. Restore private HTTP only by recreating gateway without the override. Public ingress, abuse controls, certificate lifecycle, monitoring and independent review need separate approval.

## Dependency supply chain and release evidence

server/native/package.json pins direct pg and Redis dependencies. The Live Service CI generates a candidate transitive npm lock if none is committed, installs with npm ci, audits high/critical dependencies, produces a CycloneDX SBOM and publishes the lock/audit/SBOM/supply-chain.json as astral-native-supply-chain. Review and commit the actual generated lock, then rerun CI. The private Docker lab has a fallback install if no committed lock exists; builds with the lock use npm ci. No lockfile was fabricated offline.

Policy v2 rejects production evidence unless a valid npm v3 lockfile is present in the exact Git commit, and a matching supply_chain artifact reports clean high/critical audit and hashes for the lock, audit and SBOM. Keep the original reports for review. npm audit is not a full security audit; base images, GitHub Actions and Python transitive packages are not digest/hash locked.

The existing evidence directory format adds artifacts.supply_chain pointing to the private supply-chain.json, with its SHA-256. Use evidence from the actual main commit, not a pull-request synthetic merge SHA. Collect CI status automatically with authenticated GitHub CLI:
```bash
mkdir -p release-evidence
node tools/collect_ci_evidence.mjs Joas-Pin/gacha-rpg > release-evidence/ci.json
node tools/release_gate.mjs release-evidence
```
The collector checks the exact checkout commit, main push/workflow_dispatch runs, and latest status. A missing or pending workflow blocks approval. The operator still must collect measured benchmark, recovery and independent reviews, build the evidence.json manifest with artifact hashes, and approve production. No auto-release, no automatic cutover.
