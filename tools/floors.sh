#!/usr/bin/env bash
# Makes data/floors.json from the buildings' models. Run it after a building changes.
set -u
. "$(dirname "$0")/env.sh"
import_project
"$GODOT" --headless --path "$ROOT" --script res://tools/floors.gd
