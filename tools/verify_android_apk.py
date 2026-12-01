"""Fail closed on missing/wrong ABI, invalid ELF LOAD alignment, ZIP alignment or APK signature."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import struct
import subprocess
import zipfile

PAGE = 16384
MACHINES = {"arm64-v8a": 183, "x86_64": 62}
REQUIRED = {"libgodot_android.so", "libc++_shared.so"}


def elf_loads(data: bytes, abi: str) -> list:
    if len(data) < 64 or data[:7] != b"\x7fELF\x02\x01\x01":
        raise ValueError("expected little-endian ELF64")
    kind, machine, version = struct.unpack_from("<HHI", data, 16)
    phoff = struct.unpack_from("<Q", data, 32)[0]
    ehsize, phsize, phnum = struct.unpack_from("<HHH", data, 52)
    if (kind != 3 or machine != MACHINES[abi] or version != 1
            or ehsize != 64 or phsize != 56 or not 0 < phnum < 65535
            or phoff < ehsize or phoff + phsize * phnum > len(data)):
        raise ValueError("invalid ELF header or machine")
    loads = []
    for i in range(phnum):
        ptype, flags, offset, vaddr, _, filesz, memsz, align = struct.unpack_from(
            "<IIQQQQQQ", data, phoff + i * phsize)
        if ptype != 1:
            continue
        if (align < PAGE or align & (align - 1)
                or offset % align != vaddr % align
                or filesz > memsz or offset + filesz > len(data)):
            raise ValueError(f"invalid PT_LOAD alignment/extent: {align:#x}")
        loads.append(align)
    if not loads:
        raise ValueError("no PT_LOAD segments")
    return loads


def inspect_apk(path: Path, abi: str) -> dict:
    libs = {}
    with zipfile.ZipFile(path) as archive:
        names = archive.namelist()
        if len(names) != len(set(names)):
            raise ValueError("duplicate ZIP entries")
        for item in archive.infolist():
            if item.is_dir() or not item.filename.startswith("lib/"):
                continue
            parts = item.filename.split("/")
            if len(parts) != 3 or parts[1] != abi or not parts[2].endswith(".so"):
                raise ValueError("unexpected native entry: " + item.filename)
            try:
                libs[parts[2]] = elf_loads(archive.read(item), abi)
            except ValueError as exc:
                raise ValueError(f"{item.filename}: {exc}") from exc
    if not REQUIRED.issubset(libs):
        raise ValueError("missing required native libraries")
    return libs


def verify(path: Path, abi: str, sdk: Path) -> dict:
    libraries = inspect_apk(path, abi)
    tools = sdk / "build-tools" / "35.0.0"
    subprocess.run([str(tools / "zipalign"), "-c", "-P", "16", "4", str(path)], check=True)
    subprocess.run([str(tools / "apksigner"), "verify", "--print-certs", str(path)], check=True)
    with path.open("rb") as stream:
        digest = hashlib.file_digest(stream, "sha256").hexdigest()
    return {"apk": path.name, "sha256": digest, "abi": abi, "page_size": PAGE,
            "elf_load_alignments": libraries, "zip_alignment": True, "signature_verified": True,
            "commit": os.environ.get("GITHUB_SHA", "unknown")}


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("apk", type=Path)
    parser.add_argument("--abi", choices=MACHINES, required=True)
    parser.add_argument("--sdk", type=Path, required=True)
    parser.add_argument("--report", type=Path)
    args = parser.parse_args()
    if args.report:
        args.report.unlink(missing_ok=True)
    result = verify(args.apk, args.abi, args.sdk)
    report = json.dumps(result, indent=2, sort_keys=True) + "\n"
    if args.report:
        args.report.write_text(report, encoding="utf-8")
    print(report, end="")
