# Batch 05 | Native Skeletal Rigging

Status: generated editable Godot project; offline checks passed; Godot runtime unverified. Experimental rig only. Source: Batch 04.2, branch `feat/astra-batch-04-1`, including Grip Hotfix V2. No changes to the game project or its CI.

## Deliverables

- `godot-lab/`: standalone Godot 4.4.1 project using the Compatibility renderer. Import its `project.godot`, not the Astral game project. `rig/astra_rig.tscn` is an editable scene, with actual Skeleton2D, 29 Bone2D nodes and explicit local rest transforms.
- 41 registered body layers (19 rigid Sprite2D and 22 textured Polygon2D quads); no skin weights. Each layer has its original absolute depth and is parented to its bone. Quads are rectangular placeholders that follow their parent rigidly; do not confuse them with skinning.
- 43 exact copies of the Batch 04.2 textures (41 body, sword, armed-hand variant). Copying the textures makes the lab independently importable, without changing the original art. Manifest records SHA-256 and coordinates; the weapon socket, -115-degree rest angle, grip point and 0.52 scale are unchanged.
- `AnimationPlayer` with RESET and three diagnostic clips: `idle_lab` (4 s loop), `guard_lab` (1 s), `attack_lab` (1.2 s). Each clip has 29 rotation tracks, even if a bone stays still. No gameplay timings, hit detection, professional animation, IK or meshes with weights.
- `tests/test_rig.gd` checks real Godot FK, rest transforms, topology, z-order, weapon/hand switching, 9 reference poses, independent angle, and animation seek/reset. Headless tests do not verify GPU pixels or anatomy.

## Run in the isolated worktree

Extract this package at `/opt/astral/astra-art/`, where Batch 04.2 already exists. Commands below are separate; do not source shell scripts or use `set -e` in the interactive terminal.

```bash
cd /opt/astral/astra-art
BATCH=docs/art/hero-overhaul/astra/batch-05
python3 "$BATCH/tools/validate_batch05.py"
bash "$BATCH/tools/run_godot_lab_tests.sh"
```

If Godot is not in PATH, set `GODOT_BIN` to the local 4.4.1 executable (e.g. `GODOT_BIN=/path/to/Godot_v4.4.1-stable_linux.x86_64 bash "$BATCH/tools/run_godot_lab_tests.sh"`). Runner rejects other versions, times out hanging processes, logs import/test/lab smoke, fails on reported errors, and expects a positive test count with zero failures. On a desktop run `godot --path "$BATCH/godot-lab"` (or `"$GODOT_BIN" --path ...`); to edit run `godot --editor --path "$BATCH/godot-lab"`. Use the actual binary name available locally.

Keys/buttons: 1 unarmed rest; 2 combined guard; 3 idle; 4 attack; 5 guard transition; N cycles through the 9 FK cases; W toggles weapon and closed/open hand together; B displays live bones and weapon direction; Q/E adjust the weapon mount by 5 degrees; R restores -115. Q/E are diagnostic angle controls and do not change the source manifest. The lab initially opens in armed combined guard.

For reproducibility (only if regenerating the scene): `python3 "$BATCH/tools/build_batch05.py"`. Generated artifacts are deterministic; this overwrites the generated scene and spec, not manual scripts or earlier batches. Keep future hand edits in a separate branch/scene or update the builder.

## Validation and acceptance

Offline executed: all 43 texture hashes, 29 bone paths, 41 layer paths, 116 animation track paths, 9 weapon direction/length fixtures, and deterministic rebuild against Batch 04.2. Output: `qa/offline_validation.txt`. `qa/build_report.json` reports generation status, not engine certification. The Godot executable was absent in the generation environment; runner exited 2 before starting the engine. Real import, GDScript parser, runtime and GPU rendering still need local testing. `qa/expected_guard.jpg` is the existing Python diagnostic from Batch 04.2, not a Godot screenshot.

Inspect the rest pose and transitions in the lab, check for seam/alpha artifacts at rotated joints, verify the closed hand and blade orientation, switch weapon and overlay, and ensure there are no engine errors. Any seam or visible hole is an open art defect, not an accepted feature. No pixel-perfect GPU rest reproduction is claimed. Hair/cloth tip bones are present but have no influence until Batch 06, and there may be material-boundary seams in the independent quad renders. The hidden anatomy from 04.2 remains estimated.

## Version control

Use only the existing `feat/astra-batch-04-1` worktree branch. The lab's local `.gitignore` excludes generated `.godot`, `.import` and `.uid` files only within this standalone project (all scene references use paths). No global ignore changes. After the local tests pass and visual inspection is acceptable for a prototype:

```bash
git add docs/art/hero-overhaul/astra/batch-05/ &&
git commit -m "feat(art): add native Astra skeletal rig laboratory" &&
git push -u origin feat/astra-batch-04-1
```

Do not merge into main or replace current game assets at this stage. Batch 06 will add actual topology, UVs, skin weights and tests of deformation, contingent on the engine and visual gates. No CI or runtime results have been fabricated.
