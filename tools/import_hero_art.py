"""Import high-resolution original hero PNGs from a local source folder.
Run from repository checkout: python tools/import_hero_art.py SOURCE_DIR
Requires Pillow. Does not access the network or modify gameplay.
"""
from pathlib import Path
from PIL import Image
import sys

IDS = ("astra","kael","lyra","rune","nyx","sol","iris","orion","vesta","selene","helios","umbra")
if len(sys.argv) != 2:
    raise SystemExit("Usage: import_hero_art.py SOURCE_DIR")
src = Path(sys.argv[1])
dest = Path(__file__).resolve().parents[1] / "game/assets/sprites"
images = {}
for name in IDS:
    path = src / (name + ".png")
    if not path.is_file():
        raise SystemExit("Missing " + str(path))
    with Image.open(path) as raw:
        im = raw.convert("RGBA")
        alpha = im.getchannel("A")
        if alpha.getextrema()[0] == 255 or alpha.getbbox() is None:
            raise SystemExit("Expected transparent sprite: " + name)
        im = im.crop(alpha.getbbox())
        im.thumbnail((512,768), Image.Resampling.LANCZOS)
        images[name] = im
dest.mkdir(parents=True, exist_ok=True)
for name, im in images.items():
    im.save(dest / (name + ".webp"), quality=88, alpha_quality=100, method=6)
    print(name, im.size)
