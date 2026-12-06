#!/bin/sh
# Build a recipe N times (default 3) and compare GLB hashes. usage: tools/chars/check_determinism.sh <recipe.json> [N]
set -eu
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"; . "$ROOT/tools/chars/env.sh"
R="$1"; N="${2:-3}"; T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
for i in $(seq 1 "$N"); do
  blender -b -P "$ROOT/tools/chars/build_character.py" -- --recipe "$R" --out "$T/$i.glb" >"$T/$i.log" 2>&1 || { tail "$T/$i.log"; exit 1; }
  sha256sum "$T/$i.glb" | cut -d' ' -f1
done | sort | uniq -c
[ "$(for i in $(seq 1 "$N"); do sha256sum "$T/$i.glb" | cut -d' ' -f1; done | sort -u | wc -l)" = 1 ] && echo DETERMINISTIC || { echo NONDETERMINISTIC; exit 1; }
