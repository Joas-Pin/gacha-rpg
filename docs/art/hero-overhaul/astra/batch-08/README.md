# Astra Batch 08.5 | Extended hair motion & alternating solar sword sweep

Godot 4.4.1 standalone lab. Canonical source unchanged. Default is the included video; P switches to the native shader. This is not integrated into gameplay.

- 8 hair clusters plus 2 cloth surfaces, root-anchored, with approximate hand-traced masks. Fine individual strands remain grouped or static; hidden background inpainting is approximate. No temporal camera/background UV transform.
- Gaze: local 8-second timeline, 1.5–2 s transition, 2–7 s hold, 7–7.7 s return, then rest. Repeats both cycles.
- Sword: one localized sweep from grip/guard toward the visible tip at 0.8–3.3 s of the first cycle, no additional sword sweep or dedicated sword glints on the second. Original painted blade glow remains visible. Master loop 16 s.
- 96 solar motes/rays (previously 28); four remaining armor glints. Shader and CPU preview implement the same timing, approximate shapes.
- MP4/OGV 1280x720 24 fps, 384 frames each. OGV generated from current MP4. CPU and decoded-video tests passed; native Godot and visual quality not certified. No real 3D hair mesh.

## Run
```bash
BATCH=docs/art/hero-overhaul/astra/batch-08
python "$BATCH/tools/validate_batch08.py"
python "$BATCH/tools/validate_gaze.py"
python "$BATCH/tools/validate_playback.py"
bash "$BATCH/tools/run_godot_lab_tests.sh"
godot --path "$BATCH/godot-lab"
```
Dependencies: pillow numpy scipy opencv-python FFmpeg/ffprobe. Use existing venv. Space pause, R restart, M reduced motion, P video/shader, W/L/G/V toggle shader effects, H HUD, F fullscreen. To regenerate video from source run `python tools/render_preview.py --out qa/astra_splash_preview.mp4` then `ffmpeg -y -i qa/astra_splash_preview.mp4 -an -c:v libtheora -q:v 8 -pix_fmt yuv420p qa/astra_splash_720p.ogv` and copy OGV to godot-lab/assets. Native GPU validation remains pending.
