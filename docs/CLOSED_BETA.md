# Secure Ingress & Closed Beta Foundation v0.0.39

Private beta foundation, NOT approval to expose the game. For v0.0.40 upgrades and privacy operations see [Beta Qualification](BETA_QUALIFICATION.md). New opt-in astral_beta schema 1; base SQLite 6 and authority ops 2 unchanged. No migration of real players. Create a separate astral-beta Compose project, volumes and secrets; never initialize beta on existing authority, staging or development. New runtime refuses lab mode when the database contains astral_beta, and refuses closed-beta mode when schema is absent. Older binaries do not enforce this guard: never roll back to a pre-v0.0.39 binary on the beta database. No public port, DNS, Cloudflare change or real signing secret has been configured.

## Initialize private isolated beta after CI approval
```bash
cd /opt/astral/gacha-rpg
git fetch origin
git switch --track origin/feat/secure-ingress-closed-beta-foundation
git pull --ff-only
(
  set -eC
  umask 077
  for key in AUTHORITY_PG_PASSWORD AUTHORITY_REDIS_PASSWORD AUTHORITY_RUNTIME_PASSWORD AUTHORITY_DISPATCH_PASSWORD AUTHORITY_OBSERVER_PASSWORD AUTHORITY_CONSUMER_PASSWORD AUTHORITY_GRAFANA_PASSWORD; do
    printf '%s=%s\n' "$key" "$(openssl rand -hex 32)"
  done > .env.beta
)
beta() { docker compose --env-file .env.beta -p astral-beta -f compose.authority.yaml -f compose.authority.beta.yaml "$@"; }
beta build tools
beta up -d --wait postgres redis
beta run --no-deps --rm -T tools python server/authority/activate.py empty
beta run --no-deps --rm -T tools python server/authority/upgrade.py
beta run --no-deps --rm -T tools python server/authority/beta_admin.py init
beta up -d --build --wait --scale worker=2 api-a api-b worker dispatcher observer consumer
beta up -d --wait gateway prometheus grafana
curl -fsS http://127.0.0.1:8794/v1/beta/status
```
Start with maintenance enabled. Beta admin init is idempotent and refuses a nonempty or imported database at initial creation; CI has an explicitly guarded synthetic fixture path. Do not rerun activation on an activated database. Ports: API 8794 (loopback), TLS optional 8795, Prometheus 9094, Grafana 3004. Existing authority ports unchanged. Optional observability override may be inserted before beta override in beta helper; keep the exact same compose files for lifecycle operations. Existing authority backup script targets astral-authority only: do not use it for beta backup.

## Operator CLI and test accounts
```bash
beta_admin() { beta run --no-deps --rm -T tools python server/authority/beta_admin.py "$@"; }
beta_admin status
beta_admin policy maintenance 0
beta_admin invite --hours 24
```
Invite token is output once. Store/distribute privately; do not paste into support logs. DB stores SHA256, expiry 1–168 hours and redeemed member, with a one-time atomic account+membership transaction. Revocation takes the invite hash (not raw token). Existing lab accounts not automatically admitted; beta accepts only invite registration, no guest creation or linking. Account UI: set endpoint http://127.0.0.1:8794, username/password, invite, read/acknowledge notice, register. Use HTTPS for any non-loopback endpoint. Invitation errors deliberately do not distinguish expired/redeemed/revoked. Lost successful registration response: login using the chosen credentials, do not issue another invite automatically.

```bash
beta_admin members
beta_admin audit
beta_admin suspend PLAYER_UUID
beta_admin restore PLAYER_UUID
beta_admin policy min_build 39
beta_admin policy social 0
beta_admin policy arena 0
beta_admin policy live 0
beta_admin policy feedback 0
beta_admin policy maintenance 1
```
Maintenance stops new requests and worker claims; in-flight mutations already under a lock may finish before operator receives confirmation. Claimed jobs reaching the final lock during maintenance are returned to queued state without spending a new attempt. If a process crashes, normal lease recovery still applies. Resume maintenance 0. Suspensions revoke all sessions/refresh tokens under the global lock; previously committed actions remain committed; queued actions recheck membership/session before commit. Restoring does not restore tokens: log in again. Flags deny new relevant actions and queued execution; previously committed receipts remain replayable subject to access and maintenance. No automatic sanctions. CLI audit captures action, subject ID/hash and time, not raw invite/password/token. Access to the CLI is trusted infrastructure access, not a web admin UI or per-operator identity system. Runtime cannot change policy or suspension, issue invitations or mark privacy requests resolved. Version is client-supplied minimum build, not cryptographic app attestation.

## Privacy and feedback
The client can submit structured category and 1–5 rating, maximum five/day per member, without free text. Privacy requests for access, correction or deletion are durable and deduplicated while pending. Operator workflow:
```bash
beta_admin feedback
beta_admin privacy
beta_admin resolve-privacy REQUEST_UUID resolved
```
Resolve only AFTER fulfilling verified request through a secure manual procedure, or use declined with documented reason in a restricted operator case record. Resolution changes status only; no data export, physical deletion, retention scheduler or pseudonymization is implemented. An offline contact channel must be provided for suspended users, people unable to sign in and privacy/abuse requests. Notice v1 is a preliminary in-app disclosure, not a legal consent framework or proof of LGPD compliance. Before external beta, identify controller, publish reviewed privacy notice/contact, purposes/legal basis, retention and deletion policy (including backups), processor/international transfer assessments, minors policy and rights/incident process. Review existing social relationships, receipts, audit and outbox dependencies before implementing erasure. No paid gacha or behavioral analytics; operational/security records and voluntary feedback still require appropriate data governance.

## HTTPS and optional Cloudflare Tunnel
Private TLS uses a second override. Provide a real certificate and key in a restricted directory (fullchain.pem, privkey.pem), Nginx UID 101 can read the key; never disable certificate verification. For local testing use a trusted private CA. Public hostnames require reviewed certificate trust and name matching.
```bash
export ASTRAL_TLS_DIR=/absolute/private/beta-tls
beta -f compose.authority.beta-tls.yaml up -d --force-recreate --no-deps gateway
```
Only 127.0.0.1:8795 remains bound; plaintext 8794 removed. Keep TLS override on subsequent gateway lifecycle commands. CI exercises trusted and untrusted certificates, HSTS, blocked metrics/ready and removal of plaintext. Cloudflare integration is a host-side systemd example in infra/astral-beta-cloudflared.service.example, not installed. After independent review and explicit owner approval, create a named remotely managed tunnel in Cloudflare, enforce edge HTTPS, use a single approved hostname routed to https://127.0.0.1:8795, configure CA pool and originServerName to validate the actual origin cert (never noTLSVerify), disable caching for API/status/auth and apply WAF/rate policies. Use an installed verified cloudflared binary supporting --token-file, dedicated service user and protected token file. See https://developers.cloudflare.com/tunnel/reference/run-parameters/ and https://developers.cloudflare.com/tunnel/reference/origin-parameters/. No shared Cloudflare Access service token embedded in client. Nginx deliberately does not trust CF-Connecting-IP on arbitrary requests; tunnel clients share local gateway IP rate bucket until a separately verified proxy trust design is deployed. This limits throughput; external per-client throttling, ingress penetration testing, external health checks and end-to-end device verification remain mandatory. Disable public route and stop tunnel immediately if rollback/security incident.

## Android release channel
Existing manual persistent_beta workflow on main now exports a release-mode APK with the persistent keystore via Godot release env variables. It verifies signature, package, version and absence of debuggable flag. Debug workflows remain unchanged except version bump. Required GitHub secrets ASTRAL_BETA_KEYSTORE_B64, ASTRAL_BETA_KEYSTORE_PASSWORD, ASTRAL_BETA_KEY_ALIAS; use distinct protected beta key, encrypted offline backup and fingerprint verification out-of-band. No private keys in Git. Ordinary CI exports and verifies a release-mode APK with a disposable CI key (not uploaded). Persistent signing with the real key is not exercised by ordinary CI; use protected repository environment and restricted access to workflow dispatch before external distribution. Debug APK is not approved release.

## Backup, rollback and release
Stop gateway and writers before backup (including dispatcher and consumer), preserve the private environment and database roles/credentials separately. Use beta-specific PostgreSQL dump, not backup_authority.sh:
```bash
beta stop gateway api-a api-b worker dispatcher consumer
(umask 077; set -eC; mkdir -p "$HOME/astral-beta-backups"; f="$HOME/astral-beta-backups/beta-$(date -u +%Y%m%dT%H%M%SZ).pg.dump"; beta exec -T postgres pg_dump -U astral -d astral_authority -Fc > "$f"; beta exec -T postgres pg_restore --list < "$f" >/dev/null; sha256sum "$f" > "$f.sha256")
```
Restore into separate empty project with compatible schema/roles, verify hashes including six beta tables and reconcile Redis. Do not downgrade to pre-beta runtime; do not remove the beta schema to bypass membership; never down -v. Backups contain sensitive account and gameplay records; encrypt off-host and apply approved retention. Rollback to last beta-aware verified image, or keep maintenance and gateway/tunnel offline; restoring an old dump after writes loses those writes. No automated rollback or live exposure. Existing production policy/gate still required; manual review of the actual beta build, TLS/cloudflare, privacy and device tests remains open.
