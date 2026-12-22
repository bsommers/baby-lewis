# Architecture

[Docs index](README.md) | [Root contract: ARCHITECTURE.md](../ARCHITECTURE.md) | [Creative brief](CREATIVE-BRIEF.md)

How *Fog & Gaslight* is put together. The root [`ARCHITECTURE.md`](../ARCHITECTURE.md) is the binding contract for the Godot code (autoload APIs, signals, JSON fields, folder ownership). This document is the readable map: what the parts are, how data and assets flow, and where each tool fits. Where the two differ, the root file wins for code contracts.

## Contents
1. [System overview](#1-system-overview)
2. [Repository layout](#2-repository-layout)
3. [Runtime: autoloads, events and modes](#3-runtime-autoloads-events-and-modes)
4. [Procedural character pipeline](#4-procedural-character-pipeline)
5. [Data contracts](#5-data-contracts)
6. [Look and rendering](#6-look-and-rendering)
7. [Audio pipeline](#7-audio-pipeline)
8. [Concept art and review loop](#8-concept-art-and-review-loop)
9. [Asset library and documentation tooling](#9-asset-library-and-documentation-tooling)
10. [Verification gates](#10-verification-gates)
11. [Design decisions](#11-design-decisions)

## 1. System overview

![System architecture](img/architecture.png)

*Design inputs and JSON contracts feed the Godot project; tools build assets that the game loads; tests and the art review gate everything.*

Three ideas run through the whole system:

1. **Data first.** Cases, dialogue, districts, looks, props, characters and audio cues are JSON with a `schema` field. Code loads them; it never hard-codes case content.
2. **Deterministic and procedural first.** Characters, textures and generative music are built by scripts from a recipe and a seed. The same input gives byte-identical output (verified by hash). Paid generators (Meshy) are the last rung of a ladder, not the default.
3. **Everything talks through `Events`.** Gameplay modules do not hold references to each other's nodes; they emit and connect on one signal bus.

![The asset ladder](img/asset-ladder.png)

## 2. Repository layout

```text
baby-lewis/
  README.md  ARCHITECTURE.md        front page; binding code contract
  spec/                             design docs 01-16 (read-only)
  art/
    bible/                          look bible, character and district bibles
    prompts/                        look, character, prop prompt JSON (image generation)
    reviews/                        rubric, review notes, mood frames, Clara reel frames
    audio/prompts/                  copy-paste prompts for Flow Music
    concepts/agy/                   Gemini (agy) test images
  game/                             Godot 4.7 project (res://)
    autoload/                       Defs Events Settings Game Casebook DialogRunner LookManager
    scripts/                        player, camera, locomotion, combat, ai3d, characters, investigation, dialog, vfx ...
    scenes/                         main, player, camera rig, lookdev street, characters (Clara, reel, test)
    data/                           cases, dialog, characters (+ garments), look, audio cues
    assets/                         characters (GLB, textures, clips), props catalogue
    vfx/                            shaders, materials, effect definitions
    tests/                          headless suites
  tools/
    chars/                          Blender + MPFB2 character pipeline, reel, determinism check
    audio/                          cue prompts, intake, generative score, Lyria scaffold
    art/                            agy image wrapper
    docs/                           render_graphics.py (brand and diagrams), check_links.py
    assets/                         build_library.py (+ tests)
    swarm-tracker/                  vendored multi-agent dashboard
    *.sh                            Godot install, run, tests, screenshots, build, bench, QA
  assets/
    brand/                          logo, banner, icons, favicons (SVG + PNG)
    library/                        manifest.json + INDEX.md (the tracking index)
    _incoming/                      raw downloads, git-ignored
  docs/                             this documentation suite (+ img/ diagrams, logs, swarm docs)
```

## 3. Runtime: autoloads, events and modes

Seven autoloads, registered in this order in `game/project.godot`.

```mermaid
flowchart TB
  subgraph Autoloads
    Defs[Defs: constants, tables]
    Events((Events: signal bus))
    Settings[Settings: quality presets, accessibility]
    Game[Game: state and mode]
    Casebook[Casebook: clues, facts, items, composure]
    Dialog[DialogRunner: dialog/v1 player]
    Look[LookManager: look/v1 presets, wetness]
  end
  CaseJSON[(cases/*.json mystery/v1)] --> Casebook
  DialogJSON[(dialog/*.dialog.json)] --> Dialog
  LookJSON[(look/*.json)] --> Look
  Dialog -- check, apply_effect --> Casebook
  Casebook -- clue_found fact_set composure_changed --> Events
  Dialog -- dialog_line dialog_choices --> Events
  Game -- mode_changed --> Events
  Look -- look_applied --> Events
  Events --> UI[dialog UI, deduction board, clue spots]
  Events --> Cam[camera rigs]
  Settings -. quality .-> Look
```

**Modes.** `Game` tracks the play mode: `explore`, `examine`, `dialog`, `deduction`, `brawl`, `chase`, `stealth`. Each mode requests a camera rig through `Events.camera_rig_requested` (over-the-shoulder, combat wide, chase, dialogue shots, examine orbit).

**State sketch.**

```mermaid
stateDiagram-v2
  [*] --> TITLE
  TITLE --> PLAYING: new_game
  PLAYING --> PAUSED: toggle_pause
  PAUSED --> PLAYING
  PLAYING --> INTERMISSION: complete_level
  INTERMISSION --> PLAYING: start_level
  PLAYING --> VICTORY: case solved
  PLAYING --> TITLE: quit_to_title
```

Simplified sketch (see `game/autoload/game.gd` for the legal transitions). The template also has `GAME_OVER`; the design has no game over (composure replaces it), so adapting `Game` away from lives and weapons is a tracked wave-1 integration item in the root contract.

**Contract signals** (full table in the root file): `clue_found`, `fact_set`, `deduction_attempted`, `accusation_made`, `composure_changed`, `dialog_started/ended/line/choices`, `mode_changed`, `camera_rig_requested`, `clue_spot_focused`, `look_applied`, `chase_ended`, `suspicion_changed`.

**Engine skeleton reused from the game factory:** locomotion, camera rigs, combat frame data, AI, animation graph, VFX, level loader. Several are JavaScript-parity ports (`fdlibm.gd`, `js_compat.gd`) so tests can assert the same numbers as the factory reference.

## 4. Procedural character pipeline

![Character pipeline](img/character-pipeline.png)

*A JSON recipe becomes a rigged GLB in Blender, imports into Godot with a shared humanoid bone map, and is reviewed under three lighting setups.*

| Stage | File | What it does |
|---|---|---|
| Recipe | `game/data/characters/<id>.json` (`character/v1`) | age, build, face targets, skin, hair, garments, rig, budgets, seed |
| Validate | `tools/chars/schema_validate.py`, `validate_recipe.sh` | schema check; exit 2 on a bad recipe |
| Build (crowd/NPC) | `tools/chars/build_character.py` | MPFB2 human, `game_engine` rig, offset-shell coat, lathe hat, spring-chain bones, decimate to budget; fails (exit 3) if triangle or bone budgets are exceeded |
| Build (hero) | `tools/chars/hero_build.py`, `hero_geo.py`, `hero_tex.py`, `texgen.py` | The code-built Clara, no longer shipped in the game (the player is the Meshy model, `tools/chars/meshy_cleanup.py`): separate head, body, skin-under layer, redingote shell, four swept tails, cape, swept skirt cone with flounce, petticoat, boots, bonnet, ribbons, hair, eyes, 15 visemes + 8 expressions as shape keys, and procedural textures |
| Garments | `game/data/characters/garments/*.json` | per-garment recipe and spring settings |
| Determinism | `tools/chars/check_determinism.sh` | three builds must hash identically |
| Godot import | `*.glb.import` + `game/data/characters/*.bonemap.tres` | retargets the MPFB rig and the CC0 UAL clip rig to Godot's humanoid profile on import |
| Runtime | `game/scripts/characters/` | `CharacterLoader` (spawn, clips, springs), `ClaraRig` (clip library, AnimationTree, spring groups, thigh and calf colliders, sockets), `ClaraMeshy` (the playable Clara, built from those parts), `FaceShapes` |
| Reel | `tools/chars/clara_reel.sh`, `clara_reel.gd` | renders poses x lamp, fog and interior setups in Godot under a private Xvfb on the real GPU; builds contact sheets |

Measured (from `*.build.json` and `docs/p1a-log.md`): the code-built Clara had 46,992 triangles (budget 60,000) and 77 bones (budget 80), height 1.68 m, with spring chains for four coat tails, eight skirt links and two bonnet ribbons. The crowd test figure has 11,885 triangles and 31 bones, builds in about 7 seconds, and its GLB hash is stable across builds.

**Licences.** MPFB2 code is GPLv3 and is used only as a tool; its output assets are CC0. Locomotion clips are CC0 (Quaternius Universal Animation Library). Records: `game/assets/characters/LICENSES.md`, `docs/p1a-log.md`.

## 5. Data contracts

All files carry `"schema": "<name>/v1"`; ids are `snake_case`; cross-file references use `kind:id` (`clue:metal_cup`, `fact:not_cholera`, `item:coin`, `flag:paid_okafor`).

| Schema | Location | Purpose |
|---|---|---|
| `mystery/v1` | `game/data/cases/*.json` | locations, npcs, items, spots, clues, facts, deductions, accusations, gates, composure |
| `dialog/v1` | `game/data/dialog/*.dialog.json` | speakers, nodes (line or choice), barks; `press`, `present`, `reveals`, `if`, `effects`, `shot`, `anim`, `notes` |
| `character/v1` | `game/data/characters/*.json` | procedural recipe (see section 4) |
| `look/v1` | `game/data/look/*.json` | environment, fog, glow, tonemap, grade LUT |
| `district/v1` | `game/data/districts/*.json` | street plan (facade segments, courts, lamps, pump, notices, clutter, fog banks), built by `game/scripts/level/district_builder.gd`; clue spots not yet |
| `props/v1` | `game/assets/props/catalog.json` | 65 planned props with class, budget, method, status |
| `audio/v1` | `game/data/audio/cues.json` | 10 music cues: mood, tempo, mode, duration, loop, stems |
| `assets-library/v1` | `assets/library/manifest.json` | the tracking index (section 9) |

Case 1 as built (`case01_water_is_clean.json`) uses **maps keyed by id**, not arrays: `clues`, `facts`, `spots`, `npcs`, `locations`, `items`. This is the form the Casebook loads; the factory schema wins over the older array sketch. See [`STORY.md`](STORY.md#3-the-case-graph) for the graph.

## 6. Look and rendering

- Godot 4.7, Forward+, Jolt physics; photoreal PBR with soft bloom and a light anime touch.
- `LookManager` applies a `look/v1` preset (AgX tonemap, volumetric fog albedo `#6E7F86`, glow, ambient floor `#1B2430`, colour LUT `victorian-gaslight.cube`) and a global `wetness` shader uniform.
- Shaders in `game/vfx/shaders/victorian/`: wet surface, brick soot blend, window interior, Thames water, soft bloom post, character soft (anime ramp, rim, catchlight). Clara has dedicated skin, eye, hair (Kajiya-Kay style) and coat materials.
- Headless GPU screenshots: `tools/shot.sh` renders one real GPU frame via a private Xvfb (no desktop window).
- Look rules and the recorded gaps (G1 to G11) live in [`art/bible/look-bible.md`](../art/bible/look-bible.md).

## 7. Audio pipeline

```mermaid
flowchart LR
  Cues[(cues.json audio/v1)] --> Prompts[make_flow_prompts.py] --> MD[flow-cues.md]
  MD -- by hand --> Flow[Flow Music Lyria 3.5]
  Flow -- WAV or MP3 --> Incoming[assets/_incoming/audio]
  Incoming --> Intake[intake.py: trim, -18 LUFS, loop check, OGG, provenance]
  Cues --> Score[score.py: seeded MIDI, timidity, ogg]
  Cues -. optional paid .-> Lyria[lyria_generate.py dry-run by default]
  Intake --> Game[Godot audio buses]
  Score --> Game
```

Status: scaffold only. No audio file exists yet. Songs are meant to be made by hand in Flow Music; `score.py` is the deterministic fallback; the Lyria script is a dry-run placeholder whose model id is unverified. Ambience, foley and dialogue blips are planned procedural work (phase P6). Runbook: [`docs/audio-and-agy-runbook.md`](audio-and-agy-runbook.md).

## 8. Concept art and review loop

1. A prompt JSON in `art/prompts/` (with the shared `style_suffix.json`) is sent to an image model: Meshy `text_to_image` (nano-banana, 3 credits each) for the mood frames, or `agy` (Gemini image, plan quota) through `tools/art/agy_image.py`.
2. The frame lands in `art/reviews/shots/` and is scored against the rubric in [`art/reviews/README.md`](../art/reviews/README.md): ten weighted criteria (palette fidelity, value structure, fog and depth, materials, silhouette, anime restraint, period correctness, composition, originality, production fit), a pass bar per asset kind, and auto-fail conditions.
3. The review note lists at most five fixes by impact; prompts are updated and failing frames re-rolled once.

Credit accounting from the repo: 30 credits for round 1 and 12 for round 2 (3 each), balance 936 to 894 per `spec/16`.

## 9. Asset library and documentation tooling

![Asset library flow](img/library-flow.png)

- `tools/assets/build_library.py` indexes every file the repo tracks or would track (not ignored), classifies it by path, records path, size, sha256, status, source tool, credits and review score, and writes `assets/library/manifest.json` and `INDEX.md`. It copies nothing. `--check` fails if the files on disk are stale; `tools/assets/test_build_library.py` tests determinism and schema.
- `tools/docs/render_graphics.py` generates every logo, icon and diagram in `assets/brand/` and `docs/img/` (SVG, then PNG with Inkscape). `tools/docs/check_links.py` checks Markdown links and Mermaid blocks.

## 10. Verification gates

| Gate | Command | Notes |
|---|---|---|
| Godot suites | `tools/run_tests.sh [filter]` | headless; runs the top-level suite plus dialog, investigation and characters runners |
| Character determinism | `tools/chars/check_determinism.sh game/data/characters/crowd_man_01.json` | needs Blender + MPFB2 |
| Library | `python3 tools/assets/build_library.py --check` and `python3 tools/assets/test_build_library.py` | |
| Docs | `python3 tools/docs/check_links.py` | links resolve, Mermaid fences balanced, PNG/SVG valid |
| Audio | `tools/audio/test_audio.sh` | |
| Art | rubric in `art/reviews/README.md` | concept 70, Meshy output 75, district screenshot 80 |

Planned gates (factory side): `mystery.validate` and `mystery.simulate`, `dialog.validate` and `dialog.simulate`, `district.validate`, `props.validate`, `library.license-audit`. Per project policy, heavy Linux builds and test runs are routed to the build host when reachable.

## 11. Design decisions

| Decision | Why | Alternative rejected |
|---|---|---|
| Procedural-first assets (spec/16) | Free, deterministic, reviewable; existing art is the specification | Meshy for everything: about 3,400 credits and style drift |
| MPFB2 + one shared humanoid rig | All characters share clips; BoneMap retarget is a five-line table | Per-character rigs and manual retargeting |
| Composure instead of game over | Keeps a mystery moving; wrong guesses cost options, not progress | Fail state and reload |
| Two independent routes to every gating fact | Missed clues never block the story | Single-path cases |
| JSON contracts with `schema` and validators | Writers and tools work without code; bots can prove solvability | Hard-coded content |
| D1 look with D3 variant | One identity with tonal range | Five separate district looks |
| Teal reserved for Clara | A silhouette and colour anchor in fog | Free use of teal |
