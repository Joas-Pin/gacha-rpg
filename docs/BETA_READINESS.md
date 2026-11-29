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
