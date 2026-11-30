"""Import the checksum-pinned premium art and cropped joint layers."""
import argparse
from pathlib import Path
import zipfile
from import_media_bundle import install

BUNDLE = "astral_premium_v022.zip"
DIGEST = "ed0052e3b7ed6bfb2111e04259e2cc84f5613e98a1c6b5cae9a976743bb4c0d7"
EXPECTED = {"game/assets/premium/aurel.webp"} | {f"game/assets/rig/{hero}_{part}_v022.webp" for hero in ("kael","rune") for part in ("base","joint")}

def install_premium(root,required=False):
    return install(root,required,bundle_name=BUNDLE,digest=DIGEST,expected=EXPECTED)

if __name__ == "__main__":
    parser=argparse.ArgumentParser()
    parser.add_argument("--root",type=Path,default=Path(__file__).resolve().parents[1])
    parser.add_argument("--required",action="store_true")
    args=parser.parse_args()
    try:
        install_premium(args.root.resolve(),args.required)
    except (ValueError,OSError,zipfile.BadZipFile) as exc:
        raise SystemExit(f"Premium import failed: {exc}")
