"""Install the exact splash-art and Astra pilot rig bundle."""
import argparse
from pathlib import Path
import zipfile
from import_media_bundle import install, HEROES

BUNDLE = "astral_splash_v013.zip"
DIGEST = "1ab85cbf3cd3f208bde1376785c1d57e2358315779b0f5b0a816785703842f81"
EXPECTED = {f"game/assets/splash/{name}.webp" for name in HEROES} | {
    f"game/assets/rig/astra_{part}.webp" for part in ("base", "hair", "lance")
}

def install_splash(root, required=False):
    return install(root, required, bundle_name=BUNDLE, digest=DIGEST, expected=EXPECTED)

if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--root", type=Path, default=Path(__file__).resolve().parents[1])
    parser.add_argument("--required", action="store_true")
    args = parser.parse_args()
    try:
        install_splash(args.root.resolve(), args.required)
    except (ValueError, OSError, zipfile.BadZipFile) as error:
        raise SystemExit(f"Splash import failed: {error}")
