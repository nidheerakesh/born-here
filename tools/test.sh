#!/usr/bin/env bash
# Runs the headless tests, one process per folder in tests/, side by side.
# Usage: tools/test.sh [folder ...]      JOBS=2 tools/test.sh to use fewer cores
set -u
. "$(dirname "$0")/env.sh"
DIR="$(mktemp -d)"; trap 'rm -rf "$DIR"' EXIT
import_project | tee "$DIR/import.log"
if [ $# -eq 0 ]; then
  for d in "$ROOT"/tests/*/; do ls "$d"test_*.gd >/dev/null 2>&1 && set -- "$@" "$(basename "$d")"; done
fi
[ $# -gt 0 ] || { echo "No tests found"; exit 1; }
one() {
  "$GODOT" --headless --path "$ROOT" --script res://tests/run.gd -- "$1" > "$DIR/$1.log" 2>&1 || touch "$DIR/$1.bad"
  # A script error stops a test quietly, so any error fails the folder.
  ! grep -qE 'SCRIPT ERROR|Parse Error|Assertion failed' "$DIR/$1.log" || touch "$DIR/$1.bad"
}
export -f one; export GODOT ROOT DIR
printf '%s\n' "$@" | xargs -P "${JOBS:-$(nproc)}" -I{} bash -c 'one {}'
for f in "$@"; do grep -v '^Godot Engine' "$DIR/$f.log"; done
BAD="$(cd "$DIR" && ls *.bad 2>/dev/null | sed 's/.bad$//' | xargs)"
grep -qE 'SCRIPT ERROR|Parse Error' "$DIR/import.log" && BAD="$BAD import"
if [ -n "$BAD" ]; then echo "FAILED: $BAD"; exit 1; fi
echo "ALL PASSED: $*"
