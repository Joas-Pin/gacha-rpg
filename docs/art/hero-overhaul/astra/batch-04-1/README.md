# Astra V2 | Batch 04.1: Anatomical Refinement & Joint Validation

Status: **numerical gate passed; anatomical/visual gate open**. This is an additive authoring package for `feat/astra-batch-04-1`, based on Batch 04 (`5b576fa`). It changes no gameplay, runtime assets, or hero stats. Batch 04 and its residual layer remain intact for historical reproducibility; the new manifest never references that layer.

## Deliverables

- 25 registered body textures and 1 independent sword (RGBA), generated from the approved 1024 x 1536 combat model.
- All 12,239 visible residual pixels assigned to six existing regions; 11 connected fragments were reviewed, with the largest divided at the estimated greave edge. No residual layer in this batch.
- 29 bone landmarks reviewed; 24 coordinates adjusted. Hidden shoulders/hips remain estimated. Parent offsets and layer pivots are now consistent with the same bone coordinates.
- 76,592 provisional underlap pixels, derived by nearest-visible-color extrapolation near joint landmarks and limited to originally opaque occluders. These are NOT recovered hidden anatomy.
- Material classification: 11 rigid candidates, 5 soft mesh candidates, 9 mixed layers requiring artist separation. There is no mesh or weight painting yet.
- Nine forward-kinematic (FK) pose diagnostics, including independent weapon socket alignment; transforms preserve bone lengths and do not clip the preview frames.

## Rebuild and validate

Run from the repository root in the dedicated worktree. Python 3.10+ with Pillow, NumPy and SciPy required. No network service or Godot required for these offline checks.

```sh
python -m pip install pillow numpy scipy
python docs/art/hero-overhaul/astra/batch-04-1/tools/validate_batch041.py
# Optional: deterministic rebuild from the preserved Batch 03 and 04 files
python docs/art/hero-overhaul/astra/batch-04-1/tools/build_batch041.py
python docs/art/hero-overhaul/astra/batch-04-1/tools/validate_batch041.py
```

The validator checks input and texture SHA-256, 85 anatomical candidate hashes, canvas dimensions, all 758,947 visible pixels, the full alpha channel, layer/bone references, pivot arithmetic, all nine FK cases and weapon grip transform. The generated JPEG diagnostics may differ slightly across Pillow versions; review them rather than treating JPEG byte identity as an art gate.

## Review files

`assembly_manifest.json`: source hashes, layer transforms and Z-order, residual assignment log, bone hierarchy, provisional grip/scale. `qa/refinement_landmarks.jpg`: reassigned fragments and adjusted skeleton. `qa/recomposed_rest.png`: exact composite of persisted layers, no flat base used by the compositor. `qa/motion/joint_test_contact_sheet.jpg`: nine pose diagnostics. `qa/motion/validation_report.json`: actual numeric results. Three full-size diagnostic views allow joint inspection.

## Open visual gate (blocks final rig)

Visual inspection of `combined_guard_detail.jpg` shows a dark gap/edge break near the near elbow and adjacent hair; exposed shapes around the upper thigh and knee; and stray slivers near the far forearm/waist. The blade follows the socket mathematically, but its scale and the open glove do not yet establish convincing grip/occlusion. The hair and cloth do not deform: they are rigidly rotated proxies here. The existing silhouettes include mixed armor/cloth/skin, and the underlying hidden anatomy is not fully present in the source. Do not certify the segmentation or use these textures as production-ready animation assets yet.

Next gate: repaint hidden hair, cloth and body underneath moving limbs; split the nine mixed regions and register individual materials; refine hand grip and drawing order; re-run motion diagnostics at larger angles. Then build Skeleton2D and deformation meshes. No Godot tests were executed. No upload to GitHub was performed by this package builder.

## Weapon orientation correction (04.1 hotfix)

The approved sword texture points down in source coordinates. A +40 degree rest rotation incorrectly aimed the blade backward (left) in the right-facing combat stance. The rest angle is now -75 degrees, retaining the original grip pivot and scale. All nine FK previews assert a forward-facing blade vector with cosine >= 0.5 against +X. The preview canvas was widened to prevent cropping the sword. No textures or bone coordinates changed. This is a right-facing guard test, not a constraint for future attack windups or mirrored actors. Real grasp and occlusion still require visual refinement.

## Raised guard and closed-hand variant (hotfix 2)

Rest rotation -115 degrees (40 degrees more elevated than the previous -75). The blade must point forward and upward in all nine right-facing diagnostics. Approved atlas candidate 050 is registered to the wrist and grip, with the original cuff retained; `hand_near_armed.png` is used only in the armed previews. The unarmed texture and exact static reconstruction remain unchanged. This is a low-resolution source-derived grip prototype, not a repaint or validated finger rig. Verify silhouette and overlap visually.
