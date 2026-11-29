# Astral 0.0.14 beta readiness

## Scope
Offline Android debug APK and Web playtest. No store release, online production, paid summons or real-money purchases. No save migration or balance edits in this sprint.

## Automated checks
- Require all three approved art ZIPs (37 imported assets).
- Generate application icon and static boot splash from the celestial emblem geometry.
- Check exported Android icon metadata and APK signature.
- Deterministic balance audit: five compositions, 12 stages, two level/equipment tiers, 12 seeds, 1,440 battles. Results are diagnostics, not proof of balance. Tier 0 uses stage level and gear 0; tier 1 uses stage+3 level and gear 1. All ranks 0. No stats modified automatically.
- Render 28 captures, including home and battle at 1152x648, 1080x540 and 800x450; check battle controls within the logical viewport.
- Magical accessory layer for all combatants, Astra cutout rig preserved. No new anatomical cutout assets; body articulation for the remaining 18 remains unimplemented.

## Human playtest before beta
1. Android physical device: load, touch targets, rotation/letterbox, audio unlock and mute, pause/2x/4x, reduced motion, summon and save/reopen.
2. Record actual FPS, battery and memory on at least one modest device and one recent device. Software-rendered CI does not measure mobile performance.
3. Listen to music and SFX on speaker/headphones; procedural arrangements are not commercial recordings.
4. Check visual continuity of Astra's cutout parts, balance report and boss difficulty.
5. Release signing: CI debug keys are regenerated; APKs may require uninstall/reinstall and can erase local progress. Do not use debug APKs as store releases. Establish persistent release signing with secrets, backup and migration testing before distributing a beta update.
6. Store metadata, privacy policy, accessibility review, licenses, crash reporting and production backend are not yet approved.

## v0.0.15
Enemy HP/ATK increase by stage (stage 1 unchanged), front guardians gain 15% DEF, rear mages/supports gain 5% ATK, assassins prioritize rear and have 15% basic critical chance, 3-faction bonus 15%, late bosses start with one energy and additional HP. Solar/Eclipse AoE +10%. These are candidate tuning values, evaluated by CI; not guaranteed optimal. Original five-team audit plus 495 combinations × 12 stages × 2 tiers × 3 seeds = 35,640 battles using one canonical formation per combination (guardian/attacker/assassin/mage/support, ID tie-break). Not all 11,880 ordered permutations or all progression states. No economy rate or reward changes. Profile v1 format retained; validated temporary save, previous valid backup, recovery on load. Backup is on the same device, not cloud or portable; uninstall can erase it.
Persistent beta signing is opt-in manual workflow on main only, with repository secrets ASTRAL_BETA_KEYSTORE_B64, ASTRAL_BETA_KEYSTORE_PASSWORD, ASTRAL_BETA_KEY_ALIAS; key and store passwords must match. No key generated or configured by this change. The beta artifact is still a re-signed debug build, not a release AAB. Existing ephemeral debug signatures cannot be recovered; a beta install may require a separate migration plan. Keep key offline securely, do not commit or send in chat. No new rig assets; physical device QA still required.

## v0.0.16
Offline expansion: UTC daily objectives (gold only), four permanent achievements, six unique stage-unlocked relics with one per hero, transfer without duplication, twenty recent battle summaries and lifetime counters since upgrade, four-step guide and portable text backup with checksum and explicit replacement confirmation. Config v2 reads v1 saves; previous history cannot be reconstructed. Clock and save integrity are local, not anti-cheat. Backup checksum detects accidental damage, not intentional modification. No online sync or real-money purchases. Final boss enemy multipliers reduced from 1.35/1.34 to 1.30/1.29; audits retain no-relic baseline for comparison. New relic balance and actual progression need playtest. No additional anatomical assets or provisioned beta signing key.

## v0.0.17
Offline endgame: 12 tower floors unlocked after stage 8, five survival waves unlocked after campaign (remaining HP and fallen heroes carry, statuses/energy reset, unfinished run is not persisted), three boss trials after corresponding campaign clears. Rewards are first-record only, separate from campaign. Three presets store ordered heroes, not gear snapshots. Pair affinity caps at ten wins, +2/+4 shield at five/ten, max +12 per hero. Power score heuristic uses actual starting attributes but does not predict win probability. Save schema v3 accepts v1/v2 and retains ASTRAL2 portable envelope. Existing balance audits unchanged; additional 648 matched-seed battles at level 15/gear 2 compare four endgame relics vs none across campaign/tower/boss, not exhaustive across compositions or progression availability. No new art rigs or audio tracks. Signing key and real-device QA remain outstanding.

## v0.0.18 content polish
12 stage dialogues (24 lines), 12 biographies and factual skill descriptions, optional read-only chronicle with stage gate and battle link. Six original vector relic icons, three original vector challenge backgrounds, sixth synthesized stereo track for lore. Two Tower enemy variants (reuse watcher/herald sprite, distinct ultimate logic; not new collectible heroes). Tower mapping avoids repeated final boss on floors 6–11 and lowers HP/ATK multipliers after v0.0.17 reference audit showed 0/12 wins at floors 7–12 even with relics. Expanded audit compares level 15/gear 2 and level 20/gear 5 with/without relics (1296 simulations). Existing 12-hero roster, v3 save and rewards preserved. New playable hero assets, full anatomical rig, commercial-quality audio, persistent signing and device QA still pending. No claim of production release.

## v0.0.19 hero expansion
Append Aurel (SR Solar assassin) and Seraphine (SSR Lunar attacker) at stable numeric IDs 12 and 13. Two new ultimates, two pair synergies, biographies, 2 sound motifs and visual signatures. Collection paginates at 12; counts, rarity pools and affinity capacity derive from roster. Base rarity odds and pity unchanged; per-character odds change as pools grow. v3 saves retain old IDs; older builds cannot necessarily load newly acquired IDs. Audit derives C(n,4), canonical formation, 12 stages, 2 tiers, 3 seeds (72,072 battles for 14 heroes); original audits retained. Four new capture fixtures. Four approved art files in a separate checksum-pinned ZIP: 2 sprites and 2 portrait compositions derived from those sprites. Branch fallback visibly labels placeholders and must not be merged without actual bundle and validated screenshots. Main requires bundle. New independent splash drawings, new illustrated endgame backgrounds, full anatomical rigs, commercial HUD and persistent Android signing are not completed. Small active-unit and ultimate log color refinement only.
