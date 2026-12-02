# Astra V2 | Batch 06: Mesh & Weight Painting

Standalone Godot 4.4.1 laboratory derived from Batch 05. Does not change runtime gameplay or earlier batches. Native Polygon2D nodes bind to the common Skeleton2D using serialized `bones` arrays (paths relative to Skeleton2D) and explicit indexed triangles. Polygon vertices are in rig space, UVs in original texture pixel space. Polygon nodes are siblings of the skeleton so their transforms do not follow a bone twice. Rigid sprites and weapon mount remain under their original bones. The 43 textures, 29 bone rest positions, 41 z indices and -115 degree armed grip are preserved. Bone angle metadata is converted from the prior generated degrees to radians; the rest matrices are unchanged.

Mesh topology is a per-layer rectangular triangulated grid (20/24/28 px target spacing, with ordered boundary and internal vertices). Alpha textures mask the shape; this is not a contour-conforming production mesh. Initial weights are generated from material-specific chains and smooth joint proximity rules. Face is intentionally head-bound (one influence). Other layers can also have only one influence where adjacent bones fall outside their influence radius. The idle clip contains phase-offset animation on hair, ribbon and cloth tips. Secondary motion is keyed, not physics-based. All weights are editable in the Godot UV editor. 

## Run from repository root

```bash
BATCH=docs/art/hero-overhaul/astra/batch-06
python3 "$BATCH/tools/validate_batch06.py"
bash "$BATCH/tools/run_godot_lab_tests.sh"
godot --path "$BATCH/godot-lab"
```

Dependencies for offline generator and validator: Python 3, NumPy, Pillow. For optional CPU comparison renders: OpenCV (`opencv-python-headless`), DejaVu Sans font. Use `GODOT_BIN=/path/to/godot` if necessary. The test runner uses strict shell mode only within the child process, not in your interactive shell. Do not source it. Open the project in the editor with `godot --editor --path "$BATCH/godot-lab"`. Press M for CPU wireframe overlay; S cycles four stress poses (unarmed), B shows skeleton; 1-5, N, W, Q/E/R retain Batch 05 controls. The overlay represents CPU LBS math; it does not read the GPU vertex buffer.

## Rebuild

`python3 "$BATCH/tools/build_batch06.py" --source docs/art/hero-overhaul/astra/batch-05 --out /tmp/astra-b06-rebuild`.

`mesh_spec.json` stores UVs, vertices, bone IDs, weights, triangles, grid sizes. The validator checks geometry, serialized paths and arrays, normalized weights, 14 sampled poses, source texture identity and deterministic rebuild if Batch 05 is present. `qa/mesh_report.json` is the CPU geometry report. `qa/*cpu_comparison.jpg` are offline piecewise affine previews, not Godot renderings. `rest_wireframe.jpg` displays triangles only where their center samples nontransparent pixels. No gameplay or Godot runtime tests were executed in the build environment. Headless tests check native properties and inherited FK/weapon fixtures; GPU display must still be inspected separately.

## Open quality gates

CPU validation finds no inverted triangles or compression below 35% of rest area in the sampled cases. This is not a proof of arbitrary pose safety. Hair, ribbon, waist cloth, elbow and knee seams remain visibly incomplete because of inherited occlusion masks and insufficient underlying textures; the combined stress preview is diagnostic, not a final animation. The weight fields are heuristic, not artist-approved. The armoured glove adaptation and hidden anatomy remain provisional. Do not ship or replace live hero art yet. Test Godot import/render first, then correct seams, refine joint coverage and adjust weights by hand. Batch 07 can start as diagnostic animation only after native tests pass; the visual gate remains open until approved.

## Versioning

Extract in `/opt/astral/astra-art` on `feat/astra-batch-04-1`. Stage only this batch directory. `SHA256SUMS` is generated for this package excluding itself. Godot import cache is not included.
