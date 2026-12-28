# Finds Godot and a software Vulkan driver. Sourced by the other tools.
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
KIT="${BORN_HERE_KIT:-$HOME/.local/opt/born-here}"
GODOT="${GODOT:-$KIT/godot}"
[ -x "$GODOT" ] || GODOT="$(command -v godot4 || command -v godot || true)"
[ -n "$GODOT" ] || { echo "Godot 4.8 not found. Set GODOT=/path/to/godot"; exit 2; }
case "$("$GODOT" --headless --version)" in 4.8.stable*) ;; *) echo "Need Godot 4.8-stable"; exit 2;; esac
BPY="${BPY:-$KIT/bpy/bin/python}"
if [ -z "${DISPLAY:-}" ] && [ -f "$KIT/lvp.json" ]; then
  export VK_ICD_FILENAMES="$KIT/lvp.json" LD_LIBRARY_PATH="$KIT/vk/usr/lib/x86_64-linux-gnu"
fi
# Class names and imported models must be known before anything runs.
# Skipped when no script, scene or asset changed since the last import.
import_project() {
  local stamp="$ROOT/.godot/last_import" now
  now="$(cd "$ROOT" && find . -path ./.godot -prune -o -type f \( -name '*.gd' -o -name '*.tscn' -o -name '*.tres' -o -name '*.glb' -o -name '*.png' -o -name '*.jpg' -o -name '*.wav' -o -name '*.ogg' -o -name '*.gdshader' -o -name project.godot \) -not -path './shots/*' -printf '%p %T@ %s\n' | sort | md5sum)"
  [ -f "$stamp" ] && [ "$(cat "$stamp")" = "$now" ] && return 0
  "$GODOT" --headless --path "$ROOT" --import 2>&1 | grep -E 'SCRIPT ERROR|Parse Error|ERROR: Failed' || true
  echo "$now" > "$stamp"
}
