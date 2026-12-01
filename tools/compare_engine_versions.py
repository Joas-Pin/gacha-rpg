"""Compare actual seeded combat frames, economy and cross-version saves in isolated projects."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
FILES = ("battle.gd", "roster.gd", "profile.gd", "progression.gd", "endgame.gd",
         "combat_replay.gd", "tests/engine_compat.gd")


def run(binary, version, root, output, previous=None):
    actual = subprocess.check_output([binary, "--version"], text=True).strip()
    if not actual.startswith(version + ".stable."):
        raise ValueError(f"expected {version}, got {actual}")
    project = root / version
    project.mkdir()
    for name in FILES:
        dest = project / name
        dest.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(ROOT / "game" / name, dest)
    (project / "project.godot").write_text(
        'config_version=5\n[application]\nconfig/name="Astral compatibility fixture"\n'
        '[rendering]\nrenderer/rendering_method="gl_compatibility"\n')
    args = [binary, "--headless", "--path", str(project), "--script",
            "res://tests/engine_compat.gd", "--", str(output), str(project / "profile.cfg")]
    if previous is not None:
        args.append(str(previous))
    # Keep logs even if GDScript aborts before quit() or the child times out.
    output.unlink(missing_ok=True)
    log = output.with_suffix(".log")
    env = {**os.environ, "XDG_DATA_HOME": str(project / "data"),
           "XDG_CONFIG_HOME": str(project / "config"),
           "XDG_CACHE_HOME": str(project / "cache")}
    print(f"Running {version}: {output.name}", flush=True)
    try:
        with log.open("w", encoding="utf-8") as stream:
            result = subprocess.run(args, stdout=stream, stderr=subprocess.STDOUT,
                                    text=True, timeout=120, env=env)
    finally:
        diagnostics = log.read_text(encoding="utf-8", errors="replace")
        print(diagnostics, end="", flush=True)
    if result.returncode or any(marker in diagnostics
                                for marker in ("SCRIPT ERROR", "Parse Error", "ERROR:")):
        raise ValueError("engine fixture failed: " + version)
    if not output.is_file():
        raise ValueError("missing engine fixture output: " + version)
    data = json.loads(output.read_text())
    if len(data["cases"]) != 95 or len(data["drops"]) != 40:
        raise ValueError("incomplete engine fixture")
    return data, project / "profile.cfg", actual


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("baseline")
    parser.add_argument("candidate")
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=True)
    report = output / "comparison.json"
    report.unlink(missing_ok=True)
    with tempfile.TemporaryDirectory(prefix="astral-engine-") as temp:
        root = Path(temp)
        old, old_save, old_version = run(args.baseline, "4.4.1", root, output / "baseline.json")
        new, new_save, new_version = run(args.candidate, "4.5.2", root, output / "candidate.json", old_save)
        # Also demonstrate that the previous engine reads a save written by the candidate.
        reverse_root = root / "reverse"
        reverse_root.mkdir()
        reverse, _, _ = run(args.baseline, "4.4.1", reverse_root, output / "reverse.json", new_save)
        if old != new or old != reverse:
            differing = [key for key in old["cases"] if old["cases"][key] != new["cases"].get(key)]
            raise ValueError(f"engine regression: cases={differing[:12]}, profile/drops/rewards or reverse may differ")
    result = {"baseline": old_version, "candidate": new_version,
              "cases": len(old["cases"]), "seeded_pulls": len(old["drops"]),
              "cross_version_save": True, "equal": True,
              "commit": os.environ.get("GITHUB_SHA", "unknown")}
    for name in ("baseline", "candidate", "reverse"):
        with (output / (name + ".json")).open("rb") as stream:
            result[name + "_sha256"] = hashlib.file_digest(stream, "sha256").hexdigest()
    report.write_text(json.dumps(result, indent=2) + "\n")
    print(json.dumps(result))


if __name__ == "__main__":
    main()
