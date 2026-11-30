#!/usr/bin/env python3
"""Resolve candidate immutable build inputs using real registry metadata.
Never commits or modifies tracked files unless --apply-ci is used in Actions.
"""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import urllib.request

ROOT = Path(__file__).resolve().parents[1]
PIN = re.compile(r"@sha256:[a-f0-9]{64}$")
HASH = re.compile(r"[a-f0-9]{64}")
REQ = re.compile(r"([A-Za-z0-9_.-]+)==([A-Za-z0-9_.-]+)")
FROM = re.compile(r"(?im)^(FROM\s+)(\S+)")
IMAGE = re.compile(r"(?m)^(\s*image:\s+)([^\s#]+)")
ACTION = re.compile(r"(?m)^\s*(?:-\s*)?uses:\s*([^\s#]+)")
def git(*args):
    return subprocess.check_output(["git", *args], cwd=ROOT)
def digest(data):
    return hashlib.sha256(data).hexdigest()
def paths():
    files = git("ls-files", "-z").decode().split("\0")
    docker = [f for f in files if f == "server/Dockerfile" or (f.startswith("compose") and f.endswith(".yaml") and "/" not in f)]
    workflows = [f for f in files if f.startswith(".github/workflows/") and f.endswith((".yaml", ".yml"))]
    return sorted(docker), sorted(workflows)
def immutable(ref):
    return PIN.search(ref) is not None
def replace_images(path, content, resolve):
    pattern = FROM if path.endswith("Dockerfile") else IMAGE
    def change(match):
        ref = match[2]
        if path.endswith("Dockerfile") and not any(c in ref for c in ":/@"):
            return match[0]  # internal stage alias
        if not re.fullmatch(r"[A-Za-z0-9._/:@-]+", ref):
            raise ValueError("unsupported image reference: " + ref)
        return match[1] + (ref if immutable(ref) else resolve(ref))
    return pattern.sub(change, content)
def registry_pin(ref):
    output = subprocess.check_output(["docker", "buildx", "imagetools", "inspect", ref], text=True, timeout=90)
    matches = re.findall(r"(?m)^Digest:\s+(sha256:[a-f0-9]{64})\s*$", output)
    if len(matches) != 1:
        raise RuntimeError("ambiguous registry digest: " + ref)
    return ref + "@" + matches[0]
def requirements(text):
    rows = []
    for line in text.splitlines():
        line = line.strip()
        if not line or line.startswith("#"):
            continue
        match = REQ.fullmatch(line)
        if not match:
            raise ValueError("requirements must use exact versions")
        rows.append((match[1], match[2]))
    if not rows:
        raise ValueError("empty requirements")
    return rows
def wheel_lock(rows):
    result = ["# Wheel hashes from exact PyPI release metadata. Review before committing."]
    for name, version in rows:
        with urllib.request.urlopen("https://pypi.org/pypi/" + name + "/" + version + "/json", timeout=20) as response:
            info = json.load(response)
        hashes = sorted({item["digests"]["sha256"] for item in info["urls"] if item["packagetype"] == "bdist_wheel" and not item.get("yanked")})
        if not hashes or any(not HASH.fullmatch(h) for h in hashes):
            raise ValueError("no valid non-yanked wheels: " + name)
        result.append(name + "==" + version + " " + " ".join("--hash=sha256:" + h for h in hashes))
    return "\n".join(result) + "\n"
def check_lock(text, rows):
    found = {}
    for line in text.splitlines():
        line = line.strip()
        if not line or line.startswith("#"):
            continue
        fields = line.split()
        match = REQ.fullmatch(fields[0])
        if not match or match[1] in found or len(fields) < 2 or any(not re.fullmatch(r"--hash=sha256:[a-f0-9]{64}", v) for v in fields[1:]):
            raise ValueError("invalid Python hash lock")
        found[match[1]] = match[2]
    if found != dict(rows):
        raise ValueError("Python lock does not match requirements")
def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("output", type=Path)
    parser.add_argument("--apply-ci", action="store_true")
    args = parser.parse_args()
    if args.apply_ci and os.environ.get("GITHUB_ACTIONS") != "true":
        raise SystemExit("--apply-ci is restricted to disposable Actions checkouts")
    output = args.output.resolve()
    if output == ROOT or ROOT in output.parents:
        raise SystemExit("use an output directory outside the checkout")
    output.mkdir(parents=True, exist_ok=True)
    docker, workflows = paths()
    if not docker or not workflows:
        raise SystemExit("missing build input files")
    pin_cache = {}
    def resolve(ref):
        if ref not in pin_cache:
            pin_cache[ref] = registry_pin(ref)
        return pin_cache[ref]
    files, committed = {}, True
    def candidate(path, data):
        nonlocal committed
        try:
            original = git("show", "HEAD:" + path)
        except subprocess.CalledProcessError:
            original = None
        if original != data:
            committed = False
        files[path] = digest(data)
        dest = output / "candidate" / path
        dest.parent.mkdir(parents=True, exist_ok=True)
        dest.write_bytes(data)
        if args.apply_ci:
            (ROOT / path).write_bytes(data)
    for path in docker:
        text = (ROOT / path).read_text()
        candidate(path, replace_images(path, text, resolve).encode())
    for path in workflows:
        data = (ROOT / path).read_bytes()
        for ref in ACTION.findall(data.decode()):
            if ref.startswith("./"):
                continue
            if not re.fullmatch(r"[A-Za-z0-9_.-]+/[A-Za-z0-9_./-]+@[a-f0-9]{40}", ref):
                raise ValueError("unpinned action: " + path + ": " + ref)
        files[path] = digest(data)
        if git("show", "HEAD:" + path) != data:
            committed = False
    reqpath = "server/scale/requirements.txt"
    reqbytes = (ROOT / reqpath).read_bytes()
    rows = requirements(reqbytes.decode())
    files[reqpath] = digest(reqbytes)
    lockpath = "server/scale/requirements.lock"
    lock = ROOT / lockpath
    content = lock.read_text() if lock.exists() else wheel_lock(rows)
    check_lock(content, rows)
    candidate(lockpath, content.encode())
    report = {"commit": git("rev-parse", "HEAD").decode().strip(), "committed": committed,
              "actions_pinned": True, "python_hash_locked": True, "images_digest_pinned": True,
              "files": files, "resolved_images": pin_cache}
    (output / "build-chain.json").write_text(json.dumps(report, indent=2, sort_keys=True) + "\n")
    print(json.dumps({"committed": committed, "files": len(files), "candidate_dir": str(output)}))
if __name__ == "__main__":
    main()
