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


## Android compatibility hardening (v0.0.40)
Godot 4.5.2 stable replaces 4.4.1 in client, CI and server image. Preserve game version 0.0.40, package ID, profile format, replay v1 and all database schemas. The observed Android 15 x86_64 16 KB crash was in the native ELF loader; old APK libraries had 4 KB LOAD alignment. Local experimental 4.5.2 debug client started and completed offline and remote gameplay against the old backend. This does not certify the rebuilt backend or physical ARM64 devices.

Use the official 4.5.2 editor and matching export templates, Java 17, Android SDK Platform 35 and Build Tools 35.0.0. Official templates are precompiled with NDK r28b; installing that NDK locally does not change existing ELF binaries. Keep the older binary for rollback and comparison. Prepare assets before launch; generated PNG/audio files stay ignored:
```bash
bash tools/prepare_client.sh "$HOME/.local/bin/godot4.5.2"
"$HOME/.local/bin/godot4.5.2" --path game
mkdir -p build/android
"$HOME/.local/bin/godot4.5.2" --headless --path game --export-debug "Android Emulator" "$PWD/build/android/astral-emulator-debug.apk"
python3 tools/verify_android_apk.py build/android/astral-emulator-debug.apk --abi x86_64 --sdk "$ANDROID_HOME"
```
Configure Android SDK and Java paths in Godot 4.5 editor settings first. Android preset stays ARM64-only for distribution; Android Emulator is debug/testing only (same package ID, separate build artifact). CI verifies exact ABI, required libraries and every native ELF64 PT_LOAD segment (at least 16 KB and congruent offsets), ZIP alignment using zipalign -c -P 16 4, and APK signature. It also checks release-mode and persistent beta builds; debug signatures may differ between CI and local installations. Never uninstall over a valuable local save; back it up and use compatible signing or a separate test device. No store-ready AAB or physical device certification is implied.

Game CI compares 95 seeded battle/replay fixtures (72 campaign, 20 endgame, 3 arena), 40 seeded summons, profile/economy and cross-engine save loading in both directions using isolated projects. This is a regression sample, not a proof of all possible seeds or Android/Linux determinism. Existing game and server suites remain mandatory. Compare locally:
```bash
python3 tools/compare_engine_versions.py "$HOME/.local/bin/godot4.4.1" "$HOME/.local/bin/godot4.5.2" build/engine-compat
```

For an existing private beta, leave maintenance on, stop writers, create and verify the beta-specific backup, preserve exact Compose overrides and capture old image IDs before rebuilding (see CLOSED_BETA.md). Do not run activate/init, import, down -v or mix worker versions. Upgrade all Godot-containing services together using the established beta helper; verify engine versions, health, queue/replay behavior and persistence before reopening only for synthetic tests. Keep rollback images and backup protected. If regression occurs, retain maintenance and use the previously verified beta-aware images; never restore a stale database over confirmed progress without explicit recovery approval. No live deployment is performed by CI.
