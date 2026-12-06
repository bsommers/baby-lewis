#!/bin/sh
# Render Clara's animation reel (poses x lighting setups) to PNG under a private Xvfb (real GPU via RADV, same method as tools/shot.sh)
# and build contact sheets with ImageMagick.
# usage: tools/chars/clara_reel.sh <out-dir> [--prefix clara] [--size 640x960] [--setups lamp,fog,interior] [--poses a,b,c] [--faces]
set -eu
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
OUT="${1:?out dir}"; shift
PREFIX=clara; SIZE=640x960; SETUPS=lamp,fog,interior; POSES=idle,walk,sprint,roll,punch,skirt_test,face; FACES=""; SPRINGS=1
while [ $# -gt 0 ]; do
  case "$1" in
    --prefix) PREFIX="$2"; shift 2;; --size) SIZE="$2"; shift 2;; --setups) SETUPS="$2"; shift 2;;
    --poses) POSES="$2"; shift 2;; --faces) FACES="--faces=1"; shift;; --nosprings) SPRINGS=0; shift;;
    *) echo "unknown option $1" >&2; exit 2;;
  esac
done
case "$OUT" in /*) ;; *) OUT="$(pwd)/$OUT";; esac
mkdir -p "$OUT"
W="${SIZE%x*}"; H="${SIZE#*x}"
FIFO="$(mktemp -u)"; mkfifo "$FIFO"
Xvfb -displayfd 3 -screen 0 "${W}x${H}x24" -nolisten tcp -noreset 3>"$FIFO" >/dev/null 2>&1 &
XPID=$!
trap 'kill $XPID 2>/dev/null || true; rm -f "$FIFO"' EXIT INT TERM
read -r DNUM <"$FIFO"
LOG="$(mktemp)"; status=0
env -u WAYLAND_DISPLAY MESA_VK_WSI_DEBUG=sw DISPLAY=":$DNUM" XDG_SESSION_TYPE=x11 timeout 600 "$ROOT/tools/godot.sh" \
  --path "$ROOT/game" --display-driver x11 --rendering-driver vulkan --resolution "${W}x${H}" --position 0,0 \
  --gpu-index "${SHOT_GPU:-0}" res://scenes/characters/clara_reel.tscn -- --out="$OUT" --prefix="$PREFIX" --size="$SIZE" \
  --setups="$SETUPS" --poses="$POSES" --springs=$SPRINGS $FACES >"$LOG" 2>&1 || status=$?
grep -E 'SHOT|REEL_DONE|ERROR|SCRIPT' "$LOG" | head -60
grep -q llvmpipe "$LOG" && echo "WARNING: rendered on llvmpipe (software)" >&2
[ $status -eq 0 ] || { echo "reel failed (status $status)"; tail -30 "$LOG"; exit 1; }
rm -f "$LOG"
# contact sheets: one row per setup, one column per pose
for s in $(echo "$SETUPS" | tr ',' ' '); do
  FILES=""; for p in $(echo "$POSES" | tr ',' ' '); do FILES="$FILES $OUT/$PREFIX-$s-$p.png"; done
  montage $FILES -tile x1 -geometry 360x540+2+2 -background '#101214' "$OUT/$PREFIX-sheet-$s.png" 2>/dev/null || true
done
ALL=""; for s in $(echo "$SETUPS" | tr ',' ' '); do ALL="$ALL $OUT/$PREFIX-sheet-$s.png"; done
montage $ALL -tile 1x -geometry +0+2 -background '#101214' "$OUT/$PREFIX-contact-sheet.png" 2>/dev/null || true
if [ -n "$FACES" ]; then
  montage "$OUT"/$PREFIX-face-[0-7].png -tile 8x1 -geometry 300x300+2+2 -background '#101214' "$OUT/$PREFIX-faces.png" 2>/dev/null || true
fi
echo "contact sheet: $OUT/$PREFIX-contact-sheet.png"
