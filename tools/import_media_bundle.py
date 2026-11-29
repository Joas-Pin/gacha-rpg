"""Import the approved Astral art bundle without extracting arbitrary ZIP paths."""
import argparse
import hashlib
import json
from pathlib import Path
import zipfile

BUNDLE = "astral_media_v006.zip"
DIGEST = "d5771d01031c5acb89e3846dd1c39b93f441b5eaa334fc4e8a63e2e52d0c8840"
HEROES = "astra kael lyra rune nyx sol iris orion vesta selene helios umbra".split()
EXPECTED = {f"game/assets/sprites/{name}.webp" for name in HEROES} | {f"game/assets/scenes/{i}.webp" for i in range(3)}


def sha(data):
    return hashlib.sha256(data).hexdigest()


def install(root, required=False, *, bundle_name=BUNDLE, digest=DIGEST, expected=EXPECTED):
    bundle = root / bundle_name
    if not bundle.is_file():
        if required:
            raise ValueError("Approved art bundle is missing")
        print("Art bundle absent; retaining preview assets.")
        return False
    if bundle.stat().st_size > 3_000_000 or sha(bundle.read_bytes()) != digest:
        raise ValueError("Art bundle SHA-256 mismatch")
    with zipfile.ZipFile(bundle) as archive:
        names = archive.namelist()
        if len(names) != len(set(names)) or set(names) != expected | {"ASSET_MANIFEST.json", "README.txt"}:
            raise ValueError("Unexpected ZIP entries")
        manifest = json.loads(archive.read("ASSET_MANIFEST.json"))
        if set(manifest) != expected:
            raise ValueError("Asset manifest mismatch")
        verified = {}
        for name in sorted(expected):
            entry = archive.getinfo(name)
            record = manifest[name]
            if entry.file_size != record["bytes"] or entry.file_size > 500_000:
                raise ValueError(f"Invalid size: {name}")
            data = archive.read(name)
            if sha(data) != record["sha256"] or data[:4] != b"RIFF" or data[8:12] != b"WEBP":
                raise ValueError(f"Invalid asset: {name}")
            verified[name] = data
    for name, data in verified.items():
        target = root / name
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_bytes(data)
    print(f"Imported {len(verified)} approved WebP assets (SHA-256 verified).")
    return True


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--root", type=Path, default=Path(__file__).resolve().parents[1])
    parser.add_argument("--required", action="store_true")
    args = parser.parse_args()
    try:
        install(args.root.resolve(), args.required)
    except (ValueError, OSError, zipfile.BadZipFile) as error:
        raise SystemExit(f"Asset import failed: {error}")
