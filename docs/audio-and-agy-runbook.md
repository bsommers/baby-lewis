# Runbook: music, sound and concept images (manual and scripted)

Updated 2026-12-06. Principle: automate everything except the steps that have no official API. Songs are made by hand in Flow Music (your Google AI Ultra plan); agents write the prompts and process the files.

## A. Music by hand in Flow Music (preferred)
One-time setup
1. Open Flow Music while signed in to your Ultra account. Check which plan tier it shows and the monthly credit balance. Copy the current terms or help text about commercial use into `docs/provenance/flow-music-terms-<date>.txt` (the intake script can attach it to each file's provenance record with `--terms-file`). If the text does not clearly allow use in a commercial game, stop and tell the agent.
2. Run `python3 tools/audio/make_flow_prompts.py`. It writes `art/audio/prompts/flow-cues.md`, one block per cue (10 cues from `game/data/audio/cues.json`).

Per cue (about 10 to 15 minutes)
1. Copy the PROMPT block into Flow Music. Pick instrumental, length close to the cue's duration, and request stems if the cue lists any.
2. Generate 2 or 3 takes. Listen for: period feel (no modern drums or synth pads), no vocals, a clean ending or loop seam, nothing that sounds like a famous tune.
3. Download each keeper as WAV if offered, otherwise MP3, and any stems. Save to `assets/_incoming/audio/<cue_id>/take1.wav`, `take2.wav`, ...
4. Run: `python3 tools/audio/intake.py --cue <cue_id> --in assets/_incoming/audio/<cue_id>/take1.wav --source flow --model "Lyria 3.5 (Flow Music)" --prompt-file <saved prompt> --terms-file docs/provenance/flow-music-terms-<date>.txt`
   It trims leading silence, normalises to -18 LUFS, converts to OGG, checks the loop seam (warns above 6 dB), and appends a provenance record (`assets/audio/provenance.json`) with the `ai_generated` flag.
5. Tell the agent which take you chose. The agent records the choice and wires the cue into the audio bus map.

Tips: start with `soho_night_explore`, `tension`, `chase` (the gameplay loops), then the title theme. If a loop has a seam warning, ask Flow Music for "seamless loop, no fade-out" or crossfade in a DAW; a crossfade helper is a backlog item.

## B. Music through the Lyria API (optional, scriptable)
- No public Flow Music API exists. Google's Gemini API exposes Lyria 3 (reported about $0.04 per clip, $0.08 per full-length song), billed separately from your plan.
- Setup: create an API key in Google AI Studio, save one line `GEMINI_API_KEY=...` to `~/.gemini-api-key.env`, `chmod 600`. The script parses the file, never sources it, and refuses a file with wider permissions.
- `python3 tools/audio/lyria_generate.py --cue reveal` is a **dry run** that prints the request. `--go` sends it. **The model id and response parsing are unverified placeholders**; check Google's current Lyria docs and fix `MODEL` and `parse_audio()` before the first paid call. Output goes to `assets/_incoming/audio/<cue>/lyria_takeN.*`; then run the same `intake.py` step with `--source lyria`.
- We do not use third-party Flow Music wrappers (they take your Google session credentials).

## C. Generative score now (timidity)
`python3 tools/audio/score.py --cue tension --seed 3 --tension 0.4 --bars 32 --out build/audio` writes a seeded MIDI score (pad, cello, violin lines in the cue's mode) and renders OGG with `timidity` and the FluidR3 soundfont. Deterministic: same cue, seed and tension give byte-identical MIDI. Good for interactive stems, stingers and placeholders until Flow Music cues arrive. Check the soundfont licence before shipping rendered audio from it (FluidR3_GM is generally treated as permissive, verify).

## D. Sound effects and ambience
Order: procedural synthesis (sox and ffmpeg recipes), CC0 samples with seeded variation, then AI SFX. Not built yet: `audio.synth` and `audio.foley-vary` are in the factory backlog and are part of research spike R1.

## E. Concept images through agy (Nano Banana)
Tested 2026-12-06 on your plan:
- `agy -p` works headless. Its image tool reported `gemini-3.1-flash-image` (Nano Banana 2). The first attempt returned HTTP 503 "No capacity" and later attempts worked, so retries are needed.
- The headless run returns before the image subagent finishes; the image appears in `~/.gemini/antigravity-cli/brain/<conversation>/` as JPG (1376x768 for 16:9). `tools/art/agy_image.py` handles this: it starts the run, re-attaches to the conversation until the file appears, copies it into the repo and writes a provenance sidecar.
- Use: `python3 tools/art/agy_image.py --prompt "..." --out art/concepts/agy/<name>.jpg`. One call uses one image of plan quota. Quota size is not shown by the CLI; check the plan page in your account.
- Quality check: `art/concepts/agy/clara_street_test.jpg` (costume, fog planes, hansom cab, lamps) is better than the Meshy nano-banana frames. Pro model access was not observed; ask in the prompt or settings if you want it.
- This replaces `meshy_text_to_image` (3 to 9 Meshy credits each) for concept art.

## F. What an agent does, what you do
| Step | Who |
|---|---|
| Write cue prompts, regenerate on change | agent |
| Generate songs in Flow Music, download | you |
| Normalise, convert, loop check, provenance | agent (script) |
| Pick takes | you (agent gives a rubric) |
| Procedural ambience, foley variation, generative stems | agent |
| Check Flow Music commercial terms | you |
