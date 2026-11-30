# Closed Beta Qualification & Gameplay Polish v0.0.40

Private release candidate. SQLite schema 6, authority operations schema 2 and optional beta schema 1 remain compatible. No automatic launch, no public route or newly required secret. Existing beta min_build is preserved; fresh databases default to 40. Raise the existing policy only after confirming all approved testers have the compatible APK. Do not turn off maintenance until authorized.

## Gameplay
First-time offline entry opens a four-part optional guide, with a deterministic turn-by-turn practice battle on a separate Battle instance. No costs, rewards, save mutation or server requests during practice. Completing or skipping the guide persists the existing tutorial_seen flag; advanced existing profiles go directly home. The guide remains available from home. Contextual home goals suggest the first victory, upgrades, campaign progression or endgame. Defeat text suggests retry/formation adjustments. Low-power mode suppresses camera emphasis and ultimate cut-ins; combat rules and replay frames are unchanged. Account forms scroll vertically, use two-column action grids and 44 logical pixel inputs/buttons with persistent status outside the scroll. Human-friendly errors distinguish maintenance, invalid invite, outdated build, credentials and network failures. Pending actions preserve their exact key/body when update/access errors obscure prior commit outcomes. This is not persistence of pending keys across app process death.

Existing audits still run, plus 128 deterministic stage-one battles (64 starter, 64 with four affordable level upgrades). Output starter.json joins balance-audit artifact. No economy/drop/combat changes without measured evidence and creative approval. Screenshot regression checks account scroll/status bounds at five existing window sizes; count remains unchanged. Actual FPS, battery, thermals and device compatibility require physical testing.

## Upgrade existing private beta
Before switching versions, enable maintenance using the old beta_admin, stop gateway, API/workers, dispatcher and consumer. Make a beta-specific PostgreSQL dump and verify archive/checksum as documented in CLOSED_BETA.md. Keep the original Compose overrides (including TLS if used). After CI approval:
```bash
git fetch origin
git switch --track origin/feat/closed-beta-qualification-gameplay-polish
git pull --ff-only
beta build tools
beta up -d --build --wait --scale worker=2 api-a api-b worker dispatcher observer consumer
beta up -d --force-recreate --wait gateway prometheus grafana
```
Use the established beta helper for the exact project and overrides, not authority. No reactivation, reimport or volume removal. Preserve maintenance. New installs follow CLOSED_BETA.md. For local synthetic test only, use beta_admin policy maintenance 0. Version 40 client still works against min_build 39. To enforce later: beta_admin policy min_build 40. Old beta-aware builds remain compatible with the database, but rollback requires maintenance, known image/input digests, testing and review of privacy deletion effects; never resurrect deleted accounts from a backup.

## Local aggregate dashboard
```bash
(umask 077; mkdir -p release-evidence; set -o pipefail; beta_admin dashboard | python3 tools/render_beta_dashboard.py > release-evidence/beta-dashboard.html)
```
Open the HTML locally. It contains aggregate policy, membership, available invites, rating counts, privacy requests and command states. No listener, JavaScript, external resources or privileged HTTP routes. The operator CLI still controls membership; this is a snapshot dashboard, not a live admin web app. Do not publish even aggregate small-cohort feedback. No analytics beyond existing voluntary feedback and operational data.

## Privacy operations
Verify identity and authorization via a separate restricted case workflow before acting. Access request export is scoped, not complete statutory disclosure:
```bash
(umask 077; set -C; mkdir -p release-evidence; beta_admin export-privacy REQUEST_UUID > release-evidence/privacy-export-REQUEST_UUID.json)
```
Review scope, third-party rights and secure delivery. Never send credentials, hashes, raw receipts or other player identities. Mark resolved only after verified fulfillment. Correction stays manual. Deletion request:
```bash
beta_admin plan-deletion REQUEST_UUID
beta_admin suspend PLAYER_UUID
beta_admin delete-pristine REQUEST_UUID --confirm REQUEST_UUID
```
Deletion is irreversible and only allowed for suspended members with zero revision, no social profile, receipts, tombstones, durable commands, outbox or preview jobs. It deletes the player's account/profile, sessions, refresh tokens, live row, own feedback, privacy requests, used invite and matching audit subjects in one transaction; the used invite remains unusable because the row is removed. A fresh opaque deletion operation ID is logged. Foreign-key errors roll back. No shared records are silently deleted. Non-pristine accounts are explicitly blocked for manual review. This covers only active PostgreSQL records, not old backups, rate-limit metadata, offsite exports or operator logs. Do not describe it as full LGPD erasure. Keep separate verified request evidence with restricted retention; review legal obligations before destruction, including backups. CI verifies export redaction, blocked shared/history deletion, suspension/confirmation checks and successful pristine deletion.

## Physical Android qualification
Install a verified APK manually on an authorized test device, using a synthetic account. Do not install over real local saves with a different signing key. Connect one device with USB debugging and authorize the host.
```bash
mkdir -p release-evidence
(umask 077; set -C; python3 tools/device_qualification.py > release-evidence/android-device.json)
```
The script reads model/OS/ABI/package version and debug/emulator hints only. No serial, logcat, credentials, screenshots or automatic install. It leaves manual checks null. It cannot attest physical hardware or verify installed signer/commit. Verify APK manifest hash and apksigner fingerprint separately. Use device review checklist in docs/BETA_PLAYTEST.md and record actual observed failures. Run on at least one low/mid-range and one more capable physical device, including the supported OS floor (confirm export min SDK). No fabricated device or FPS evidence. Existing release policy v3 and independent privacy/security reviews remain mandatory; device report is supplemental evidence, not a gate bypass.
