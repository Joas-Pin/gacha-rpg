"""Import the pinned anime scene and cutout bundle."""
import argparse
from pathlib import Path
import zipfile
from import_media_bundle import install

BUNDLE = "astral_visual_v020.zip"
DIGEST = "a5fb5d38b02a9fbb7062271188a388c7d9617735a0b14dc34bf66458a1998b53"
EXPECTED = {f"game/assets/scenes/{name}.webp" for name in ("tower","survival","boss")} | {
    f"game/assets/rig/{hero}_{part}.webp" for hero in ("aurel","seraphine") for part in ("base","cloth","blade")
}

def install_visual(root,required=False):
    return install(root,required,bundle_name=BUNDLE,digest=DIGEST,expected=EXPECTED)

if __name__ == "__main__":
    parser=argparse.ArgumentParser()
    parser.add_argument("--root",type=Path,default=Path(__file__).resolve().parents[1])
    parser.add_argument("--required",action="store_true")
    args=parser.parse_args()
    try:
        install_visual(args.root.resolve(),args.required)
    except (ValueError,OSError,zipfile.BadZipFile) as exc:
        raise SystemExit(f"Visual import failed: {exc}")
