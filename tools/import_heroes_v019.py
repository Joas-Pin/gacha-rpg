"""Import the exact expansion bundle. Legacy approved archives stay immutable."""
import argparse
from pathlib import Path
from import_media_bundle import install
import zipfile

BUNDLE = "astral_heroes_v019.zip"
DIGEST = "6751459906935095adeb0a17fbe564c7ac2535df45c183b3842827288d80a859"
EXPECTED = {f"game/assets/{kind}/{name}.webp" for kind in ("sprites","splash") for name in ("aurel","seraphine")}

def install_expansion(root,required=False):
    return install(root,required,bundle_name=BUNDLE,digest=DIGEST,expected=EXPECTED)

if __name__ == "__main__":
    parser=argparse.ArgumentParser()
    parser.add_argument("--root",type=Path,default=Path(__file__).resolve().parents[1])
    parser.add_argument("--required",action="store_true")
    args=parser.parse_args()
    try:
        install_expansion(args.root.resolve(),args.required)
    except (ValueError,OSError,zipfile.BadZipFile) as exc:
        raise SystemExit(f"Expansion art import failed: {exc}")
