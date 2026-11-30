#!/usr/bin/env bash
set -euo pipefail
if [ "$#" -ne 1 ]; then
  echo "Usage: run_godot_test.sh res://tests/FILE.gd" >&2
  exit 2
fi
log=$(mktemp)
trap 'rm -f "$log"' EXIT
args=(--headless --path game)
# Retain resource/object identities in CI diagnostics if the media test leaks.
if [ "$1" = res://tests/media_test.gd ]; then args+=(--verbose); fi
timeout --kill-after=10s 90s godot "${args[@]}" --script "$1" 2>&1 | tee "$log"
if grep -E 'SCRIPT ERROR|Parse Error|ERROR:' "$log"; then
  echo "Godot test reported errors" >&2
  exit 1
fi
