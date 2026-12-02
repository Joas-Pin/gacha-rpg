#!/usr/bin/env bash
set -euo pipefail
BASE="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BIN="${GODOT_BIN:-godot}"
if ! command -v "$BIN" >/dev/null; then echo "Godot not found; set GODOT_BIN" >&2; exit 127; fi
LOG="$(mktemp)"
trap 'rm -f "$LOG"' EXIT
"$BIN" --headless --path "$BASE/godot-lab" --editor --import 2>&1 | tee "$LOG"
if grep -Eq 'SCRIPT ERROR|Shader compilation failed|ERROR:' "$LOG"; then exit 1; fi
"$BIN" --headless --path "$BASE/godot-lab" --script res://tests/test_splash.gd 2>&1 | tee "$LOG"
if grep -Eq 'SCRIPT ERROR|Shader compilation failed|ERROR:|ObjectDB instances leaked' "$LOG"; then exit 1; fi
