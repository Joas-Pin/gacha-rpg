#!/usr/bin/env bash
# Run as a script, not sourced. Errors cannot close the interactive terminal.
set -euo pipefail
HERE=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
LAB="$HERE/../godot-lab"
if [[ -z "${GODOT_BIN:-}" ]]; then
  GODOT_BIN=$(command -v godot4 || command -v godot || true)
fi
if [[ -z "$GODOT_BIN" ]]; then echo 'Set GODOT_BIN to Godot 4.4.1 executable.' >&2; exit 2; fi
VERSION=$("$GODOT_BIN" --version)
printf 'Godot version: %s\n' "$VERSION"
if [[ "$VERSION" != 4.4.1.* ]]; then echo 'Expected Godot 4.4.1 stable.' >&2; exit 2; fi
LOGDIR=$(mktemp -d)
echo "Logs: $LOGDIR"
run_checked() {
  local name=$1; shift
  if ! timeout 180 "$GODOT_BIN" --headless --path "$LAB" "$@" 2>&1 | tee "$LOGDIR/$name.log"; then
    echo "FAIL: $name" >&2; exit 1
  fi
  if grep -Eq '(^|[[:space:]])(SCRIPT ERROR:|ERROR:|FAIL:)|ObjectDB instances leaked' "$LOGDIR/$name.log"; then
    echo "FAIL: engine error in $name" >&2; exit 1
  fi
}
run_checked import --editor --import
run_checked rig --script res://tests/test_rig.gd
grep -Eq 'ASTRA BATCH 06 GODOT: [1-9][0-9]* checks, 0 failures' "$LOGDIR/rig.log"
run_checked combat --script res://tests/test_combat.gd
grep -Eq 'ASTRA BATCH 07 GODOT: [1-9][0-9]* checks, 0 failures' "$LOGDIR/combat.log"
run_checked lab --quit-after 15
printf 'PASS: Godot import, native skinning, combat clips and lab smoke test\n'
