#!/usr/bin/env bash
# Walks a fixed route through the town for a minute and prints the frame rate.
# Usage: tools/bench.sh [low|medium|high]     Without a level it takes the one from Settings, or the one that suits the graphics chip.
set -eu
. "$(dirname "$0")/env.sh"
import_project
RUN=()
if [ "$(uname)" = Linux ] && [ -z "${DISPLAY:-}${WAYLAND_DISPLAY:-}" ]; then RUN=(xvfb-run -a -s "-screen 0 1920x1080x24"); fi
echo "Walking the route. This takes about a minute and a half."
"${RUN[@]}" "$GODOT" --path "$ROOT" --audio-driver Dummy --resolution "${SIZE:-1920x1080}" res://game/town/bench.tscn -- ${1:+level=$1} ${SECONDS_EACH:+seconds=$SECONDS_EACH} 2>&1 \
  | grep -vE '^(Godot Engine|Vulkan |OpenGL|$)|godot-cpu-note'
