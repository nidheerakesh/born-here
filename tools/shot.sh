#!/usr/bin/env bash
# Saves a screenshot. Usage: tools/shot.sh <scene.tscn> <out.png> [frames to wait] [key=value for the scene ...]
set -eu
. "$(dirname "$0")/env.sh"
SCENE="$1"; OUT="$(realpath -m "$2")"; WAIT="${3:-60}"; shift; shift; [ $# -gt 0 ] && shift
mkdir -p "$(dirname "$OUT")"; rm -f "$OUT"
import_project
RUN=(); [ -n "${DISPLAY:-}" ] || RUN=(xvfb-run -a -s "-screen 0 1920x1080x24")
"${RUN[@]}" "$GODOT" --path "$ROOT" --audio-driver Dummy --resolution "${SIZE:-1920x1080}" --script res://tools/shot.gd -- "$SCENE" "$OUT" "$WAIT" "$@" 2>&1 | grep -vE '^(Godot Engine|Vulkan |$)' || true
[ -f "$OUT" ] && echo "saved $OUT" || { echo "no screenshot"; exit 1; }
