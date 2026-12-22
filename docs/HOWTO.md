# How to

[Docs index](README.md) | [README](../README.md)

Copy-pasteable recipes. Commands were checked against the scripts in `tools/`; ones that need Blender, a GPU or a game engine install say so. Paths are relative to the repo root.

## Contents
1. [Set up and run the tests](#1-set-up-and-run-the-tests)
2. [Build or rebuild a character](#2-build-or-rebuild-a-character)
3. [Render Clara's animation reel](#3-render-claras-animation-reel)
4. [Write or edit dialogue (for a writer)](#4-write-or-edit-dialogue-for-a-writer)
5. [Add or change a clue in the case](#5-add-or-change-a-clue-in-the-case)
6. [Review a concept image](#6-review-a-concept-image)
7. [Generate a concept image with agy](#7-generate-a-concept-image-with-agy)
8. [Music cues and the generative score](#8-music-cues-and-the-generative-score)
9. [Regenerate brand graphics and diagrams](#9-regenerate-brand-graphics-and-diagrams)
10. [Refresh the asset library](#10-refresh-the-asset-library)
11. [Check the documentation](#11-check-the-documentation)
12. [Troubleshooting](#12-troubleshooting)

## 1. Set up and run the tests

```sh
tools/install_godot.sh        # project-local Godot into .tools/ (git-ignored)
tools/run_tests.sh            # headless Godot suites; non-zero exit on any failure
tools/run_tests.sh test_look  # optional substring filter (top-level suite only; the dialog, investigation and characters runners always run)
tools/godot.sh --path game    # open or run the game
```

Per project policy, run heavy Linux work (full test runs, builds) on the build host when it is reachable; fall back to local and say so.

## 2. Build or rebuild a character

Needs Blender (tested with 5.3) and MPFB 2.0.18 in a project-local user directory.

```sh
tools/chars/install_mpfb.sh                         # once
. tools/chars/env.sh                                # point Blender at it
tools/chars/validate_recipe.sh game/data/characters/crowd_man_01.json
blender -b -P tools/chars/build_character.py -- \
  --recipe game/data/characters/crowd_man_01.json \
  --out game/assets/characters/crowd_man_01.glb
tools/chars/check_determinism.sh game/data/characters/crowd_man_01.json   # three builds, one hash
```

The playable Clara is a Meshy model: `tools/chars/meshy_cleanup.py` rebuilds `clara_meshy.glb` from `assets-src/characters/clara/meshy/`, and her recipe (`game/data/characters/clara_vane.json`) supplies sockets, colliders and coat springs. The older code-built Clara is no longer in the game, but the recipe's `hero` block still builds her through `build_character.py` and `tools/chars/hero_build.py`. Change a look by editing the recipe or a garment JSON in `game/data/characters/garments/`, never the GLB. Re-run `tools/run_tests.sh` afterwards: the characters suite checks bones, clips, springs and shape keys.

To re-cut the CC0 locomotion clips: `tools/chars/fetch_ual.sh <workdir>`.

## 3. Render Clara's animation reel

Needs Xvfb, a Vulkan GPU, ImageMagick.

```sh
tools/chars/clara_reel.sh out/clara-reel --size 640x960 --setups lamp,fog,interior --faces
```

Output is per-pose PNGs and contact sheets, like those in `art/reviews/clara-reel-r1/`. Then score the result with the rubric (recipe 6) and record it in a review note.

![Character pipeline](img/character-pipeline.png)

## 4. Write or edit dialogue (for a writer)

You do not need to code. Use the structure in [`STORY.md`](STORY.md#43-format-what-a-writer-needs-to-know) and look at the one finished example, `game/data/dialog/okafor_interview.dialog.json`.

1. Copy the example as `game/data/dialog/<new_id>.dialog.json` and set `id` and `case`.
2. Each node is `{ "speaker", "text" (under 200 chars), "next" }`; a choice node has `choices`. Use `reveals: ["clue:<id>"]` to give a clue, `press` to point at a follow-up, `present: "clue:<id>"` on a reply that needs a clue, `if` and `effects` for items, facts and flags. `next: "end"` finishes.
3. Keep your own comments in `notes`, never in `text`.
4. Run `tools/run_tests.sh`. The dialog suite follows the paths in `game/tests/dialog/okafor_paths.json`; add a path file for a new dialogue so every reveal is proven reachable.

Not sure how to format it? Send a plain-text draft and mark clue reveals; an engineer or agent converts it.

## 5. Add or change a clue in the case

Edit `game/data/cases/case01_water_is_clean.json` (schema `mystery/v1`, maps keyed by id).

1. Add the clue to `clues` with `name`, `text`, `tag` (who, what, where, when, how, why) and `source` (`dialog:<id>`, `spot:<id>` or a list for two routes).
2. If it comes from an object, add the place to `spots` with its `location` and prompt.
3. Use it in a deduction: `requires` 2 or 3 `clue:` or `fact:` ids, `yields` a `fact:` id.
4. Keep the rule: every fact that gates progress has **two independent routes**.
5. `tools/run_tests.sh` runs the Casebook suite for Case 1 (`game/tests/investigation/`).

![Case loop](img/case-loop.png)

## 6. Review a concept image

1. Open [`art/reviews/README.md`](../art/reviews/README.md) and score the ten criteria 0 to 4 with one evidence sentence each.
2. Weighted total = sum(score / 4 x weight). Pass bars: concept 70 (no criterion under 2, originality at least 3), Meshy output 75, district screenshot 80.
3. Write `art/reviews/<date>-<subject>.md`: verdict (PASS, REVISE, REJECT), at most five fixes by impact, and the delta against the last round.
4. Refresh the library so scores appear in the index (recipe 10).

## 7. Generate a concept image with agy

Uses the Gemini image tool through the `agy` CLI on the owner's plan quota (no Meshy credits). Details in [`docs/audio-and-agy-runbook.md`](audio-and-agy-runbook.md).

```sh
python3 tools/art/agy_image.py --prompt "<prompt text>" --out art/concepts/agy/<name>.jpg --aspect 16:9 --tries 3
```

First calls can return a 503; retry rather than loop tightly. Save the prompt and model next to the image (the wrapper writes a `.json` sidecar with an `ai_generated` flag).

## 8. Music cues and the generative score

```sh
python3 tools/audio/make_flow_prompts.py                  # writes art/audio/prompts/flow-cues.md
python3 tools/audio/score.py --cue tension --seed 3 --tension 0.4 --bars 32 --out build/audio   # needs timidity + ffmpeg
python3 tools/audio/intake.py --help                      # normalise a hand-made Flow Music take
python3 tools/audio/lyria_generate.py --cue reveal        # dry run only; model id is an unverified placeholder
tools/audio/test_audio.sh
```

Songs themselves are generated by hand in Flow Music from the prompts, then taken in with `intake.py`.

## 9. Regenerate brand graphics and diagrams

```sh
python3 tools/docs/render_graphics.py          # SVG then PNG (needs inkscape; ImageMagick for favicon.ico)
python3 tools/docs/render_graphics.py --no-png # SVG only
```

Writes `assets/brand/` (logo, banner, icon, favicons, category icons) and `docs/img/` (architecture, pipeline, ladder, case loop, library flow). Edit the generator, not the PNGs. The palette is the look bible's.

![Brand icon kit](../assets/brand/icons/icon-characters.png)
![](../assets/brand/icons/icon-art.png)
![](../assets/brand/icons/icon-audio.png)
![](../assets/brand/icons/icon-tools.png)
![](../assets/brand/icons/icon-story.png)
![](../assets/brand/icons/icon-assets.png)

*The category icons: characters, art, audio, tools, story, assets.*

## 10. Refresh the asset library

```sh
python3 tools/assets/build_library.py            # rewrite assets/library/manifest.json and INDEX.md
python3 tools/assets/build_library.py --check    # exit 1 if stale (ignores the git_tracked flag)
python3 tools/assets/build_library.py --check --strict   # also compare git_tracked
python3 tools/assets/test_build_library.py
```

Run it last, after any change to art, game data, tools or docs, in the same commit (the sha256 values change). Add a new asset type by adding a line to the `RULES` table in the script.

![Library flow](img/library-flow.png)

## 11. Check the documentation

```sh
python3 tools/docs/check_links.py
```

Checks every relative link and image in the Markdown files it covers, anchors in other documents, balanced Mermaid fences with a known diagram type, and that each SVG parses and each PNG has valid magic bytes.

## 12. Troubleshooting

| Symptom | Cause | Fix |
|---|---|---|
| Godot suites fail on a cold checkout with unknown `class_name` | global class cache not built | `tools/run_tests.sh` imports first; run `tools/godot.sh --headless --path game --import` once |
| Character rig lands 0.84 m too low | MPFB `create_human(detailed_helpers=False)` | keep helpers on; the build script already does |
| Spring bones look inert in a test | the simulation runs at end of frame and its output is not readable through pose getters | await a frame per step and read inside `modification_processed` (see `docs/p1a-log.md`) |
| Screenshot renders on llvmpipe | no GPU index | set `SHOT_GPU` to the Vulkan device index |
| Mood frame has black bars or sparks | the model ignores "no border" | crop to the inner 16:9; use the updated `style_suffix.json` |
| `library out of date` | files changed after the last build | `python3 tools/assets/build_library.py` |
| Link check reports a missing image | generator not run | `python3 tools/docs/render_graphics.py` |
