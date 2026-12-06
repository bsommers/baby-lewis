# Game-factory upstream candidates

[Docs index](README.md) | [Skill that keeps this list current](../.claude/skills/game-factory-upstream/SKILL.md)

*Fog & Gaslight* is a test bed for the sibling repo `game-factory` (`~/src/fun/game-factory`). Anything we build here that a later game could reuse should go back there, so the next game starts further along (spec/16 section 9). This file lists what is worth upstreaming and where it would live. **Nothing here has been copied or changed in game-factory**; the destination paths are suggestions based on a read-only look at its layout.

## What game-factory looks like (read-only survey)

| Area | Location in game-factory | Notes |
|---|---|---|
| Skills | `skills/<name>.md` with frontmatter (`name`, `description`, `triggers`, `needs`, `outputs`, `model`, `cost`, `capabilities`, `kits`), indexed by `skills/INDEX.json` | 35 skills, for example `meshy-intake-generate`, `headless-gpu-screenshots`, `compose-music-sfx`, `write-docs-site`, `animated-models` |
| Capabilities | `factory-core/<area>/` and `factory-core/capabilities/core.mjs`; four surfaces (CLI, API, MCP, guide) with tests | areas include `meshy`, `anim`, `camera3d`, `combat3d`, `library`, `rendering`, `styles` |
| Tools | `tools/*.sh`, `tools/brand/gen.mjs`, `tools/models/`, `tools/blender_ipc/`, `tools/render/` | `tools/brand/gen.mjs` is the neon brand generator |
| Templates | `templates/godot-project`, `templates/godot-action3d`, `templates/genres/*`, `templates/asset-library` | genre `mystery-action-3d` was planned (spec/03) |
| Styles | `styles/presets`, `styles/themes`, with JSON schemas | `victorian-gaslight` look preset is part of the genre overlay |
| Docs | `docs/LEARNINGS-<GAME>.md`, `docs/FACTORY-TOOLS.md`, `docs/STYLES.md` | one learnings file per game; this game's is still to be written (`docs/LEARNINGS-BABY-LEWIS.md`) |

## Candidates

Readiness: **ready** = works and has a test or a measured result; **generalise** = needs the game-specific parts parameterised; **idea** = pattern only.

| # | Candidate | Source in this repo | Suggested destination in game-factory | Readiness | Why it is reusable |
|---|---|---|---|---|---|
| 1 | Procedural character pipeline (recipe to rigged GLB, deterministic, budget-checked) | `tools/chars/build_character.py`, `schema_validate.py`, `validate_recipe.sh`, `check_determinism.sh`, `install_mpfb.sh`, `env.sh`; schema `game/data/characters/character.schema.json` | `tools/chars/` plus capability `factory-core/chars/` (`chars.procedural`) and schema in `spec/v4/schemas/character.schema.json`; skill `skills/procedural-characters.md` | ready | Zero credits, byte-identical output, shared humanoid rig; answers the "Meshy or procedural" question with data |
| 2 | Hero and garment builder (swept skirt, tails, cape, bonnet, shape keys, spring chains) | `tools/chars/hero_build.py`, `hero_geo.py`; garment JSON `game/data/characters/garments/*.json` | `tools/chars/hero/` plus capability `chars.garment` | generalise (Clara-specific constants, atlas tiles) | Clothing from recipes for any period costume |
| 3 | Deterministic texture helpers (hash noise, UV-space bake, fixed-zlib PNG writer) and hero textures | `tools/chars/texgen.py`, `hero_tex.py` | `tools/textures/texgen.py`, capability `textures.procedural` | ready (`texgen.py`), generalise (`hero_tex.py`) | Numpy only; byte-identical PNGs; wear masks |
| 4 | Godot character runtime: bone maps, loader, spring-bone setup, face shapes, rig assembly | `game/scripts/characters/{bone_maps,character_loader,clara_rig,face_shapes}.gd`, `game/data/characters/*.bonemap.tres` | `templates/godot-project/scripts/characters/` | ready (`bone_maps`, `character_loader`), generalise (`clara_*`) | Retarget any MPFB or UE-named rig to `SkeletonProfileHumanoid` on import; spring simulation pitfalls documented |
| 5 | Character reel and contact sheets under lamp, fog, interior setups | `tools/chars/clara_reel.sh`, `game/scripts/characters/clara_reel.gd`, `game/scenes/characters/clara_reel.tscn` | `tools/chars/reel.sh` plus an extension to skill `headless-gpu-screenshots` | generalise | A repeatable animation gate per character |
| 6 | Concept-art review rubric (10 weighted criteria, pass bars, auto-fails, review procedure) | `art/reviews/README.md`, review note format in `art/reviews/2026-12-06-mood-frames-round1.md` | `docs/RUBRIC-CONCEPT-REVIEW.md` plus skill `skills/review-concept-art.md` | ready | Turns "does it look right" into numbers and at most five fixes per round |
| 7 | Look bible and character bible templates (directions, gap table, palette, lighting recipes, six concepts then choose, silhouette test) | `art/bible/look-bible.md`, `art/bible/characters/*.md` | `templates/art-bible/` | generalise | Fixes style before assets exist; the silhouette and colour-reservation rules transfer |
| 8 | Asset library tracking index (manifest + INDEX, sha256, status, credits, scores, `--check`) | `tools/assets/build_library.py`, `test_build_library.py`, `assets/library/` | `tools/assets/build_library.py` and a section in `templates/asset-library` | ready | Repo-local, deterministic view that complements the factory's sha256 binary library |
| 9 | Brand and diagram generator (palette-driven SVG then PNG, icon kit, diagram boxes and arrows) | `tools/docs/render_graphics.py` | extend `tools/brand/gen.mjs` with a theme file (`styles/themes`) or add a Python twin | generalise (palette and wordmark are hard-coded) | The factory's version is neon-only; this one proves a custom palette |
| 10 | Docs link and asset checker (relative links, anchors, Mermaid fences, SVG and PNG validity) | `tools/docs/check_links.py` | `tools/docs/check_links.py`; wire into the docs-coherence test | ready | Same gate keeping-docs-in-sync asks for |
| 11 | Audio scaffolding (cue manifest `audio/v1`, Flow Music prompt generator, intake with loudness and loop-seam check and provenance, seeded generative score) | `tools/audio/*.py`, `tools/audio/test_audio.sh`, `game/data/audio/cues.json`, `docs/audio-and-agy-runbook.md` | `tools/audio/`, capabilities `audio.score`, `audio.intake`; update skill `compose-music-sfx` | ready (prompts, intake, score), idea (Lyria; model id unverified) | Handles the manual-by-necessity Flow Music step around an automated pipeline |
| 12 | `agy` concept-image wrapper with retry and provenance sidecar | `tools/art/agy_image.py` | `tools/art/agy_image.py`; skill `skills/agy-concept-images.md` | ready | Replaces paid `text_to_image` calls with plan quota; first call hit a 503, retries worked |
| 13 | Mystery genre content and tests (case data, dialogue, Casebook and DialogRunner, deduction board, clue spots) | `game/autoload/{casebook,dialog_runner}.gd`, `game/scripts/{investigation,dialog}/`, `game/data/{cases,dialog}/`, `game/tests/{investigation,dialog}/` | `templates/genres/mystery-action-3d/` | generalise (Case 1 content stays here) | The genre the factory planned; validated by a solver-style test |
| 14 | Victorian look preset and shaders (wet surface, brick soot blend, window interior, Thames water, soft bloom, character soft) | `game/vfx/shaders/victorian/`, `game/vfx/materials/victorian/`, `game/data/look/` | `styles/presets/victorian-gaslight/` | generalise | Gaslight and fog look recipe with measured settings |
| 15 | Learnings and decisions | `docs/p1a-log.md`, `art/reviews/2026-12-06-mood-frames-round1.md` (prompt lessons), `spec/16` | `docs/LEARNINGS-BABY-LEWIS.md`, `docs/PREFERENCES-PROCEDURAL-FIRST.md` | ready (text) | MPFB `detailed_helpers` trap, spring `advance()` timing, nano-banana border and hat issues, licence findings, the asset ladder |
| 16 | Model-routing and credit-gating rules | `spec/15-model-routing.md`, `spec/16` section 2 and 11, `.claude/settings.json` | `docs/PREFERENCES-PROCEDURAL-FIRST.md` | ready (text) | Ladder, approval, provenance and budget guardrails |

## Suggested order

1. Items 15 and 16 (text, no code): cheapest, preserves hard-won lessons.
2. Items 6, 8, 10, 12 (small, ready, game-agnostic).
3. Items 1, 3, 4, 11 (core tooling that any character-driven game wants).
4. Items 2, 5, 7, 9, 13, 14 after a second game or character confirms the shape.

## Per-candidate upstream checklist

Copy to a ticket when you pick one up. The same list is in the [skill](../.claude/skills/game-factory-upstream/SKILL.md).

- [ ] Strip game-specific names, paths and constants; take them as arguments or a config file.
- [ ] Make it deterministic where it generates; add a hash check.
- [ ] Add a test that runs without a GPU or paid service.
- [ ] Write the skill file (frontmatter, steps, inputs, outputs, cost, model).
- [ ] Expose it on every surface the factory supports (CLI, API, MCP, guide) if it becomes a capability.
- [ ] Record provenance and licence of any bundled data.
- [ ] Add a LEARNINGS entry and update `skills/INDEX.json`.
- [ ] Open a PR in game-factory; do not edit it from this repo.

## Status log

| Date | Change |
|---|---|
| 2026-12-06 | First list written (16 candidates). No upstream work done yet. |
