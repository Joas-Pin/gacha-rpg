# Astra V2 | Batch 04.2

Hidden Anatomy & Material Separation | Technical prototype, visual gate open.

## Input contract

Requires Batch 03 normalized assets and Batch 04.1 Grip Hotfix V2 in the sibling directories. The exact previous manifest SHA-256, source SHA-256, and weapon/armed-hand hashes are checked by the scripts. Do not overwrite Batch 04.1. All output is contained in this directory. No game runtime assets are modified.

## Deliverables

- 41 registered body layers (19 rigid candidates, 15 soft candidates, 7 skin candidates); 16 additional body layers relative to Batch 04.1.
- Nine mixed parent layers split using authored coarse polygon masks; these masks are not artist-certified material boundaries. The existing 29-bone coordinate system and pivots are retained.
- 53,720 previously estimated occluded pixels reprocessed using same-material nearest-color sampling with concealed-region smoothing. No newly occupied support pixels were added by the constrained support pass. The full 76,592-pixel provisional underlap footprint is unchanged.
- Weapon and closed glove preserved byte-for-byte; local sword angle remains -115 degrees.
- Exact visible-rest RGBA reconstruction; 25 per-parent partition checks; nine FK pose comparisons with weapon, no clipped output in the tested frames.

## Run from repository root

Use the existing art virtual environment with Pillow, NumPy and SciPy. No shell `set -e` is needed.

```bash
python docs/art/hero-overhaul/astra/batch-04-2/tools/validate_batch042.py
```

To regenerate the textures and reports:

```bash
python docs/art/hero-overhaul/astra/batch-04-2/tools/build_batch042.py && python docs/art/hero-overhaul/astra/batch-04-2/tools/validate_batch042.py
```

## QA evidence

- `qa/material_registration.jpg`: coarse material overlay for the nine parents.
- `qa/material_masks/`: local mask images in parent layer coordinates; parent origins come from the 04.1 manifest.
- `qa/occlusion_masks/`: full-canvas hidden-repair maps (orange: estimated old underlap; cyan: new support if any).
- `qa/recomposed_rest.png`: rest reconstruction, not an edited illustration.
- `qa/motion/`: comparison renders and numeric validation report. To avoid artificial seams at material partition boundaries, sibling textures are composited before rigid FK transformation in this diagnostic. This does not test independent mesh deformation or skinning.

## Open gate

The artwork of the occluded body is not available, so the repair is approximate and the silhouette during motion has not gained new coverage. Coarse boundaries, the hidden joints, skin/armor articulation, glove resolution and exposed edges require manual artistic inspection and repair. This batch does not certify the anatomy, independent deformation, production rig, or Godot integration. Do not use the layer counts or exact rest test as evidence that the character is animation-ready. Proceed to Batch 05 only as an experimental Skeleton2D rig, or after artist approval if using the production gate.
