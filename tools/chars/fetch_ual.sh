#!/bin/sh
# Download the Quaternius Universal Animation Library [Standard] (free, name-your-own-price $0) from itch.io and
# cut the clips the game uses into game/assets/characters/clips/ual_locomotion.glb. The full zip is NOT stored in git.
# usage: tools/chars/fetch_ual.sh <workdir>
set -eu
W="${1:?workdir}"; ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
mkdir -p "$W"; cd "$W"
G=https://quaternius.itch.io/universal-animation-library; UA='Mozilla/5.0'
curl -sL -c cj -b cj -A "$UA" "$G" -o game.html
CSRF=$(grep -o 'name="csrf_token" value="[^"]*"' game.html | head -1 | sed 's/.*value="//;s/"//')
U=$(curl -sL -c cj -b cj -A "$UA" -X POST --data-urlencode "csrf_token=$CSRF" "$G/download_url" | python3 -I -c "import sys,json;print(json.load(sys.stdin)['url'])")
curl -sL -c cj -b cj -A "$UA" "$U" -o dl.html
CS=$(grep -o 'name="csrf_token" value="[^"]*"' dl.html | head -1 | sed 's/.*value="//;s/"//')
UP=$(grep -o 'data-upload_id="[0-9]*"' dl.html | head -1 | grep -o '[0-9]*')
KEY=$(grep -o 'key=[^"&]*' dl.html | head -1)
R=$(curl -sL -c cj -b cj -A "$UA" -X POST --data-urlencode "csrf_token=$CS" "$G/file/$UP?source=game_download&$KEY")
curl -sL -o ual.zip "$(python3 -I -c "import sys,json;print(json.loads(sys.argv[1])['url'])" "$R")"
mkdir -p x && cd x && unzip -qo ../ual.zip && cd ..
SRC=$(ls -d x/*Standard*/Unreal-Godot/UAL1_Standard.glb)
. "$ROOT/tools/chars/env.sh"
blender -b -P "$ROOT/tools/chars/extract_clips.py" -- "$SRC" "$ROOT/game/assets/characters/clips/ual_locomotion.glb" \
  Idle_Loop Walk_Loop Walk_Formal_Loop Sprint_Loop Jog_Fwd_Loop Roll Punch_Jab Punch_Cross \
  Crouch_Idle_Loop Crouch_Fwd_Loop Idle_Talking_Loop Interact Jump_Start Jump_Loop Jump_Land
sha256sum ual.zip
