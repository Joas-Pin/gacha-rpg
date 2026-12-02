# Astra V2 — Batch 01 | Import checklist

Status: PARTIAL. This commit records the planned import; the PNG binaries have not been uploaded. The separately packaged ZIP contains three pre-existing individual artworks and seven crops from approved concept boards, not ten newly generated production assets. No runtime files or gameplay attributes changed.

Import directory: `docs/art/hero-overhaul/astra/batch-01/`. Extract `astra_batch_01_partial.zip` at the repository root. Review `manifest.json` and verify SHA-256 before committing. The presentation model has an alpha channel but requires edge/framing QA; sword is attached. Splash is not 4K. Reference crops must be replaced by individually generated assets before rigging.

| File | Native pixels | Status | SHA-256 |
|---|---:|---|---|
| astra_character_reference_sheet.png | 1448×1086 | original_unvalidated | 458084b28ada57febf7a79748cae915b7a622939a14ff96b93bc8d4820e5148b |
| astra_presentation_model.png | 1086×1448 | original_unvalidated | 0987059797927a982dbb614d4a48d79f7426c295155cdc6758e82f16f7c7f039 |
| astra_combat_base_reference.png | 312×302 | reference_crop | 041a4b607f03b521295510e659aaa0d915d7631198338b65631edc9aecf93735 |
| astra_solar_longsword_reference.png | 167×670 | reference_crop | 3e8cf9532b5bd8e34bf3609ade7958eada637f762dc308a6f1e893a77e79a118 |
| astra_splash_art.png | 1672×941 | original_unvalidated | 9ff79ba12aa876b896fdb3061e9eec1724c396c4f79f9ab81830b40059a931d4 |
| astra_expressions_sheet_reference.png | 329×279 | reference_crop | 33391c2c73eea3fcbd1fd94a642d58f315a74413d7e63b69e7c473d549a3fbe6 |
| astra_rig_parts_hair_cloak_reference.png | 259×281 | reference_crop | a0cd7b3aa2ca8f5d3ee8ce7a9e7ac33b9d9a98115ac10b27e504118f053d81c7 |
| astra_rig_parts_body_armor_reference.png | 335×281 | reference_crop | 5bfe8aec29af7e0fca2590c764e3a434f591bb88a0df667eba60a367fd9453c8 |
| astra_keyposes_combat_reference.png | 464×312 | reference_crop | f9e74108830f38d9f17edd437f2f0f64308331ff803818289a5ef1c53ac70e5b |
| astra_vfx_solar_pack_reference.png | 417×282 | reference_crop | c1146fd713e97bce6c6d94d0e889261a37b3a7df0ea90410642c27cf69238740 |

No Godot or CI validation performed. Keep all current runtime assets intact.
