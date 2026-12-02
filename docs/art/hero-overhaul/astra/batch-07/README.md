# Astra V2 / Batch 07: Combat Animations

Experimental native Godot 4.4.1 animation library. This package is additive and isolated under `docs/art/hero-overhaul/astra/batch-07`. It does not change gameplay, game scenes, previous batches, character stats or battle authority. The original Batch 06 body nodes, 29 bones, 22 weighted polygons, 19 rigid body layers, 43 character textures and four diagnostic animations are inherited. The production grip remains at -115° in the guard; attack arcs intentionally animate the mount around its socket. The presentation idle uses the *combat rig* without the sword, not the separate presentation model.

## Clips

| ID | Seconds | Loop |
|---|---:|---|
| presentation_idle | 6 | yes |
| combat_idle | 3 | yes |
| battle_entrance | 1.5 | no |
| basic_attack | 0.8 | no |
| critical_attack | 1.2 | no |
| solar_skill | 2 | no |
| ultimate | 4 | no |
| hit_reaction | 0.4 | no |
| defense | 0.6 | no |
| defeat | 2 | no |
| victory | 3 | no |

All new clips live in `combat/` inside the native AnimationPlayer. Each has 29 local rotation tracks, a root position track, a sword rotation track, and alpha/scale tracks for five independent VFX. The VFX are selected approved Batch 03 extraction candidates, not new hand-animated effects. They are fixed in rig space for the lab (not attached to enemies). `combat_manifest.json` includes ordered phase/impact timestamps and all keyframes. Cues are review data only, not dispatched gameplay events; their timing is provisional until integration with actual hero abilities. Root translations are cosmetic only. No floor IK, physical simulation, final face animation or ultimate cinematic is implemented. Defeat is a stylized fall. The current grip texture, hidden-area reconstruction, foot sliding and seam issues remain open. CPU geometry QA does not guarantee visual quality.

## Validate from the repository root

```bash
BATCH=docs/art/hero-overhaul/astra/batch-07
python3 -m venv /tmp/astra-art-venv # only if missing
source /tmp/astra-art-venv/bin/activate
python -m pip install pillow numpy
(cd "$BATCH" && sha256sum -c SHA256SUMS)
python "$BATCH/tools/validate_batch07.py"
bash "$BATCH/tools/run_godot_lab_tests.sh"
```

The offline validator requires sibling `batch-06` and `batch-03-preflight` directories. It verifies exact source hashes, native track serialization, deterministic regeneration, 60 Hz plus exact key/cue/FX timestamps, normalized inherited skinning, grip alignment, and conservative viewport bounds. The inherited Batch 06 engine test and new native combat test run in the shell runner. Set `GODOT_BIN=/path/to/godot` if necessary. Engine tests **were not executed** in the packaging environment. Headless tests are not GPU visual verification. If they fail, stop and inspect logs printed by the runner.

```bash
godot --path "$BATCH/godot-lab"
godot --editor --path "$BATCH/godot-lab"
```

Pick an animation, pause/play with Space, restart with R, select next with N, scrub the timeline, adjust playback speed, toggle bones with B and CPU mesh overlay with M. No runtime texture replacements are made in the game. Use the editor to refine tracks directly; for deterministic regeneration update `tools/combat_catalog.py` and `tools/templates/` first, then run `python "$BATCH/tools/build_batch07.py"`. Regeneration overwrites generated lab files, not preceding batches. `qa/combat_contact_sheet.jpg` and `qa/basic_attack_cpu.gif` use CPU LBS texture sampling, not engine captures; the GIF includes an inspection hold. Regenerate the contact sheet optionally with `pip install opencv-python-headless` and `python "$BATCH/tools/render_cpu_preview.py"` (DejaVu fonts required). The GIF is a QA preview, not a gameplay asset.

## Review gate

- Verify both idle loops, start/end state and transition from defeat to idle, full sword grip, articulation seams, root/foot movement, VFX alignment and no clipping in the running lab.
- Run engine tests before merging. Do not replace game runtime resources until Batch 09 integration is approved.
- Batch 08: animated splash art, independent from the combat rig. Batch 09: controlled integration with authoritative battle timing; Batch 10: visual and production QA.
