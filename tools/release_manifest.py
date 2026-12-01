"""Record version, commit, file sizes and SHA-256 of candidate exports."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re

ROOT = Path(__file__).resolve().parents[1]

def make_manifest(directory: Path, target: str) -> dict:
    project = (ROOT / "game/project.godot").read_text(encoding="utf-8")
    presets = (ROOT / "game/export_presets.cfg").read_text(encoding="utf-8")
    version = re.search(r'^config/version="([^"]+)"$', project, re.M).group(1)
    android = re.search(r'^version/name="([^"]+)"$', presets, re.M).group(1)
    if version != android:
        raise ValueError("Project and Android versions differ")
    required = {
        "web": ["index.html", "index.wasm", "index.pck"],
        "android-debug": ["astral-debug.apk"],
        "android-beta": ["astral-beta.apk"],
        "android-emulator": ["astral-emulator-debug.apk"],
    }[target]
    for name in required:
        path = directory / name
        if not path.is_file() or path.stat().st_size == 0:
            raise ValueError(f"Missing or empty export: {name}")
    paths = sorted(p for p in directory.iterdir() if p.is_file()
                   and not p.name.startswith("manifest-")) if target == "web" else [directory / n for n in required]
    files = []
    for path in paths:
        with path.open("rb") as stream:
            digest = hashlib.file_digest(stream, "sha256").hexdigest()
        files.append({"name": path.name, "bytes": path.stat().st_size, "sha256": digest})
    return {"version": version, "target": target,
            "commit": os.environ.get("GITHUB_SHA", "unknown"), "files": files}

if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("directory", type=Path)
    parser.add_argument("target", choices=["web", "android-debug", "android-beta", "android-emulator"])
    args = parser.parse_args()
    manifest = make_manifest(args.directory, args.target)
    output = args.directory / f"manifest-{args.target}.json"
    output.write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
    print(f"{output}: {sum(f['bytes'] for f in manifest['files'])} bytes")
