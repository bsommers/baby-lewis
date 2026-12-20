<p align="center"><img src="assets/brand/banner.png" alt="Fog & Gaslight: a lady-detective action mystery, London 1854" width="100%"></p>

# Fog & Gaslight

A third-person action mystery set in London, 1854 (working repo name `baby-lewis`). You play **Clara Vane**, a print-shop compositor who sells crime columns under a man's name and has to solve the cases first. Fog, gas lamps, wet setts, the Broad Street pump and the Thames riverfront; investigation and deduction first, a brawl or a chase to test the answer. Godot 4.7, scaffolded with game-factory. Every character, name and plot is original.

**Status (early):** Clara is built as a procedural, rigged, animated 3D character; Case 1, "The Water Is Clean", exists as validated data with one of four dialogues written; 10 mood frames are scored (mean 74); a first Broad Street block is playable; hero props, the riverfront and audio files are planned. Details: [creative brief, section 7](docs/CREATIVE-BRIEF.md#7-what-is-built-and-what-is-planned).

<p align="center">
<img src="art/reviews/shots/moods/01_soho_pump_wide.png" alt="Mood frame: Broad Street pump at night after rain" width="49%">
<img src="art/reviews/shots/moods/02_clara_lamp_rim_r2.png" alt="Mood frame: Clara in a teal redingote under a gas lamp" width="49%">
</p>
<p align="center"><img src="art/reviews/clara-reel-r1/clara-contact-sheet.png" alt="Clara animation reel contact sheet" width="70%"></p>

*Mood frames 01 and 02 (round 2) and Clara's first reel. Scores and notes: [art/reviews](art/reviews/2026-12-06-mood-frames-round1.md).*

## Start here

| I am... | Read |
|---|---|
| a writer or creative partner | [Creative brief](docs/CREATIVE-BRIEF.md), then [Story](docs/STORY.md) |
| an engineer | [Architecture (docs)](docs/ARCHITECTURE.md), [root contract](ARCHITECTURE.md), [How to](docs/HOWTO.md) |
| an art reviewer | [Look bible](art/bible/look-bible.md), [rubric](art/reviews/README.md), [cast bibles](art/bible/characters/README.md) |
| after the asset list | [Asset library index](assets/library/INDEX.md) ([manifest.json](assets/library/manifest.json)) |
| on the game factory | [Upstream candidates](docs/GAME-FACTORY-UPSTREAM.md) |

All documentation: [docs/README.md](docs/README.md). Design spec: [spec/](spec/README.md).

![Architecture](docs/img/architecture.png)

## Quick start

```sh
tools/install_godot.sh     # project-local Godot into .tools/
tools/run_tests.sh         # headless tests
tools/godot.sh --path game # open / run the game
```

Running the game starts Case 2 (`game/scenes/case02_main.tscn`). The Broad Street block from Case 1 is `game/scenes/main.tscn`: run it with `tools/godot.sh --path game res://scenes/main.tscn`. To jump straight to the Crale chase on the Works street, run `tools/godot.sh --path game -- --chase`.

Other commands (each is explained in [docs/HOWTO.md](docs/HOWTO.md)):

```sh
python3 tools/assets/build_library.py --check   # asset library is current
python3 tools/docs/render_graphics.py           # regenerate logo, icons, diagrams
python3 tools/docs/check_links.py               # docs links, Mermaid, images
tools/chars/clara_reel.sh out/reel              # render Clara's animation reel (GPU + Xvfb)
```

## Repository map

| Path | Contents |
|---|---|
| `spec/` | design docs (read-only) |
| `art/` | look bible, character bibles, prompts, review rubric, mood frames, reel frames |
| `game/` | the Godot project |
| `tools/` | character pipeline (`chars/`), audio, art, docs and asset tooling, run and test scripts |
| `assets/brand/` | logo, banner, icons, favicons |
| `assets/library/` | generated manifest and index of everything made |
| `docs/` | documentation suite and logs |

<p align="center"><img src="assets/brand/icons/icon-characters.png" width="48" alt="characters"> <img src="assets/brand/icons/icon-art.png" width="48" alt="art"> <img src="assets/brand/icons/icon-audio.png" width="48" alt="audio"> <img src="assets/brand/icons/icon-tools.png" width="48" alt="tools"> <img src="assets/brand/icons/icon-story.png" width="48" alt="story"> <img src="assets/brand/icons/icon-assets.png" width="48" alt="assets"> <img src="assets/brand/icons/icon-docs.png" width="48" alt="docs"></p>

## Principles

Procedural first (code, CC0, LLM recipes, then paid generators), deterministic builds, data-first cases and dialogue, credits are money, existing art is the specification. See [docs/PURPOSE.md](docs/PURPOSE.md).
