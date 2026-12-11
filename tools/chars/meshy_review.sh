#!/bin/sh
# Render the Meshy Clara with the game clips under Xvfb and build a contact sheet.
# usage: tools/chars/meshy_review.sh <out-dir>
set -eu
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
mkdir -p "${1:?out dir}"; OUT="$(cd "$1" && pwd)"
env -u WAYLAND_DISPLAY MESA_VK_WSI_DEBUG=sw XDG_SESSION_TYPE=x11 xvfb-run -a -s "-screen 0 640x960x24" \
  timeout 600 "$ROOT/tools/godot.sh" --path "$ROOT/game" --display-driver x11 --rendering-driver vulkan \
  --resolution 640x960 res://scenes/characters/meshy_review.tscn -- --out="$OUT" --springs="${SPRINGS:-1}"
for s in lamp fog interior; do
  FILES=""; for p in idle walk jog sprint roll punch crouch talk side back face; do FILES="$FILES $OUT/meshy-$s-$p.png"; done
  montage $FILES -tile x1 -geometry 240x360+2+2 -background '#101214' "$OUT/meshy-sheet-$s.png"
done
montage "$OUT"/meshy-sheet-lamp.png "$OUT"/meshy-sheet-fog.png "$OUT"/meshy-sheet-interior.png -tile 1x -geometry +0+2 -background '#101214' "$OUT/meshy-contact-sheet.png"
echo "contact sheet: $OUT/meshy-contact-sheet.png"
