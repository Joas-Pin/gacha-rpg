"""Import the pinned seven-enemy art package using the shared verified importer."""
import argparse
from pathlib import Path
import zipfile
from import_media_bundle import install

BUNDLE = "astral_enemies_v009.zip"
DIGEST = "e154ee8ed40c68e66888544b8fac77ca881153019fdad5f1e2ecd9aeac694ad7"
IDS = ("sentinel","specter","watcher","herald","boss_solar","boss_lunar","boss_eclipse")
EXPECTED = {f"game/assets/enemies/{id}.webp" for id in IDS}

def install_enemies(root, required=False):
    return install(root, required, bundle_name=BUNDLE, digest=DIGEST, expected=EXPECTED)

if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--root", type=Path, default=Path(__file__).resolve().parents[1])
    parser.add_argument("--required", action="store_true")
    args = parser.parse_args()
    try:
        install_enemies(args.root.resolve(), args.required)
    except (ValueError, OSError, zipfile.BadZipFile) as error:
        raise SystemExit(f"Enemy art import failed: {error}")
