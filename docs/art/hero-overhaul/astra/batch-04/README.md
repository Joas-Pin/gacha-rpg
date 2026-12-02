# Astra V2 / Batch 04: Anatomical Reconstruction & Mesh Preparation

Status: partial technical milestone, **not rig-ready**. This package does not change gameplay, rarity, or runtime assets. It is an additive directory on `feat/astra-art-production`.

The approved Batch 03 combat base (1024 × 1536) is the coordinate reference. Atlas art differs in angle and scale; its 85 candidates are indexed semantically, not automatically substituted for registered textures. Twenty-six hand-authored visible-region cutouts plus the independent sword are supplied as PNG RGBA. The cutouts use exact source pixels, polygon ownership, cropped bounds, z-order and approximate pivots. The residual layer preserves unmapped fragments and must be resolved before rigging. Some plates include adjacent cloth/skin. Hidden overlap is nearest-visible-color extrapolation, restricted to opaque occluding layers; it is not a faithful reconstruction of the complete unseen body. Pivots may legitimately be outside a cropped texture; Godot offsets must preserve them. No new artistic details have been invented.

## Validation

From the repository root (Python 3 with Pillow, numpy, scipy for the builder; Pillow and numpy for the validator):

```sh
python -m pip install pillow numpy scipy
python docs/art/hero-overhaul/astra/batch-04/tools/validate_batch04.py
# optional deterministic rebuild from the committed Batch 03 inputs
python docs/art/hero-overhaul/astra/batch-04/tools/build_batch04.py
python docs/art/hero-overhaul/astra/batch-04/tools/validate_batch04.py
```

`assembly_manifest.json` defines texture origins, pivots, Z order, bone positions and independent weapon grip/socket. `qa/recomposed_rest.png` is reconstructed from the separate registered textures, not from the flat model at render time. `qa/layer_ownership.jpg` identifies the approximate segmentation and pivot locations; numbers follow manifest layer order. `references/atlas_semantic_index.json` maps all candidate filenames to provisional names and hashes. The rest-pose test compares alpha and all visible RGBA pixels exactly; transparent RGB is intentionally excluded. The registered layers alone reproduce the original rest pose, but an exact rest pose does not prove correct segmentation or articulation.

## Gate for Batch 05

- Remove `body_residual` by reassigning its fragments to correct anatomical/material layers.
- Refine polygons around hair, ribbon, pauldrons, joints and cloth; split front/back hair and mixed plate/fabric regions as necessary.
- Repaint hidden anatomy and hidden hair/cloth using the indexed atlas as reference, register these patches to the same rest pose, and visually inspect extreme rotations.
- Verify 29 bone landmarks, weapon grip/socket, sword scale and rigid/soft separation; ensure exposed underlaps look natural.
- Only then construct and test Skeleton2D/Bone2D, mesh weights and motion in Godot. No Godot executable or deformation test was run in this batch.

Previous batches remain untouched. Do not replace the existing in-game Astra assets with this prototype.
