# Art production v0.0.6
All 12 heroes have anime preview textures in the repository. An external prepared art bundle contains 12 higher-resolution WebP sprites and 3 illustrated 16:9 WebP environments, with SHA-256 manifest. It has not been imported into GitHub because the connector cannot directly upload the generated binary files. Art loader supports the higher-resolution paths when they become available and keeps the existing fallbacks.
- Battle: translucent arena panels, separate energy bars, a local visual layer per combatant, attack lunge, impact/healing/shield/Ultimate effects, active-unit and shield markers. Reduced motion clears animations immediately. Effects do not alter the combat engine.
- Audio: five original procedural music loops and fourteen sound effects, including new heal, shield and burn cues. Still synthesized prototype audio.
- CI: stricter error detection and bounded execution of Godot test scripts; ten screenshot captures including an impact frame.
- Remaining: import the prepared 15 assets, illustrated enemies and bosses, frame-by-frame or rigged motion, detailed individual splash art and Ultimate cinematics, audio refinement, visual/mobile validation.

## v0.0.7 art import bridge
The approved archive is still outside the repository at the time of this change. CI now supports its exact verified ZIP as documented in ART_IMPORT.md. No high-resolution deployment is claimed until the archive has been uploaded and the build succeeds.

## v0.0.8 interface refinement
The approved 15-asset HD bundle has been imported and verified by CI on main. This sprint adds a celestial emblem, contrast scrim, opaque HUD and log, active navigation, regional campaign columns, rarity-bordered collection cards, a summon pity bar, a larger showcase, a reveal with opaque background and a more readable formation. All three illustrated battle environments are captured by CI. Economy and combat rules unchanged. Enemy illustrations, individual splash arts, skeletal animation and professional music are not included; visual review pending until screenshots are rendered.

## v0.0.9 enemy artwork
Seven original full-body anime enemy sprites were generated and alpha-cleaned, with 393–431px widths and 419–438px heights. The pinned package astral_enemies_v009.zip must be uploaded unchanged at repository root before anime enemy integration can be verified. CI imports both bundles, checks enemy resolution and captures all three boss encounters (13 screenshots total). Boss HUD labels and HP bars distinguish boss encounters; combat rules unchanged. No claim of shipped enemy art until the package is present and tests pass. Some translucent edge glow remains in the art, pending visual playtest.

## v0.0.10 cinematic combat
Previous 22 approved media files are required by CI. Adds subtle procedural idle motion, five class-specific movement profiles, darkened cinematic focus with orbital particles, larger faction-tinted Ultimate and boss cut-ins, SSR portal reveal, round-transition status, five new original audio cues tied to action/intro events. Motion is bounded by turn cadence; pause, speed change, screen exit and reduced motion clear cinematic layers. The engine and rewards are unchanged. These are whole-sprite transforms, not independently rigged limbs or hand-animated film sequences. Five music loops and 19 procedural SFX. Fifteen screenshot fixtures and regression tests; actual device audio and animation quality still require playtest.

## v0.0.11 immersive battle
Shared responsive stage with staggered front/back positions, ground shadows, larger sprites and compact HUD. Localized upper-body shader warping supplements idle movement; no independent limb articulation or new hand-drawn animation. Nineteen per-character visual signatures using nine reusable procedural Ultimate motifs. Five original stereo music loops extended to 32 beats with second-pass arrangement variation; still synthesized demo music. Preserves combat and economy. Expanded capture fixtures (17 screens) and flow tests. Device performance and actual soundtrack listening still require playtest.
