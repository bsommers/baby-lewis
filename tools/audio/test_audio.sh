#!/usr/bin/env bash
# Offline self-test for the audio scaffolding. Needs python3, ffmpeg, sox, timidity.
set -euo pipefail
cd "$(dirname "$0")/../.."
T=$(mktemp -d /datanapps/claude-tmp/audio-test.XXXX); trap 'rm -rf "$T"' EXIT
python3 tools/audio/make_flow_prompts.py >/dev/null && grep -q "## soho_night_explore" art/audio/prompts/flow-cues.md && echo "ok prompts"
sox -n -r 44100 "$T/tone.wav" synth 6 sine 220 vol 0.3 && python3 tools/audio/intake.py --cue soho_night_explore --in "$T/tone.wav" --source other --out "$T/assets/audio" | tail -1
test -f "$T/assets/audio/soho_night_explore/tone.ogg" && python3 -c "import json,sys;d=json.load(open('$T/assets/audio/provenance.json'));assert d['items'][0]['loop_seam_ok'] and not d['items'][0]['ai_generated'];print('ok intake+provenance')"
python3 tools/audio/score.py --cue tension --seed 3 --bars 8 --out "$T/s1" >/dev/null && python3 tools/audio/score.py --cue tension --seed 3 --bars 8 --out "$T/s2" >/dev/null
cmp "$T/s1/tension_s3.mid" "$T/s2/tension_s3.mid" && echo "ok score deterministic" && test -s "$T/s1/tension_s3.ogg" && echo "ok render"
python3 tools/audio/lyria_generate.py --cue reveal | head -1
echo "audio tools: all passed"
