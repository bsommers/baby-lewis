---
name: game-factory-upstream
description: Use whenever you build, change or finish tooling, a skill, a script, a schema, a template, a review rubric or a doc generator in baby-lewis (Fog & Gaslight) that another game could reuse, and at the end of every phase. Decides whether to upstream it to game-factory (~/src/fun/game-factory), records it in docs/GAME-FACTORY-UPSTREAM.md, and lists the current candidates.
---

# Always consider upstreaming to game-factory

This repo is a test bed for `~/src/fun/game-factory`. Reusable work belongs there so the next game starts further along (`spec/16` section 9). **Never edit game-factory from this repo.** Record the candidate here and prepare a separate change or PR there when the owner asks.

## When to run this check

- You finished a script, tool, schema, template, shader, skill, rubric or generator that is not specific to Case 1 or Clara.
- You learned a gotcha, measurement or licence finding (it goes into a learnings doc).
- A phase ends (P1a to P7).
- You are about to say "done" on tooling work.

## Steps

1. **Classify.** Ask: would a different game, character or case use this unchanged or with parameters? If it only makes sense for Fog & Gaslight content (Clara's coat, Case 1 clues), it is not a candidate; its generic *pattern* may be.
2. **Look up the destination** (read-only survey, `~/src/fun/game-factory`):
   - skills: `skills/<name>.md` + `skills/INDEX.json`
   - capabilities: `factory-core/<area>/` (four surfaces: CLI, API, MCP, guide; with tests)
   - tools: `tools/` (shell, Python, Node); templates: `templates/`; styles: `styles/presets`, `styles/themes`
   - docs: `docs/LEARNINGS-<GAME>.md`, `docs/FACTORY-TOOLS.md`
3. **Add or update a row** in [`docs/GAME-FACTORY-UPSTREAM.md`](../../../docs/GAME-FACTORY-UPSTREAM.md): source paths, suggested destination, readiness (ready, generalise, idea), why reusable.
4. **Prepare for upstream** with the checklist below. Do the cheap parts now (parameterise, add a no-GPU test); leave the move for an explicit owner request.
5. **Keep it in sync:** update the candidate list and the status log, then run `python3 tools/assets/build_library.py` so the library index sees the change.

## Checklist for a candidate

- [ ] No game-specific names, paths or constants; arguments or config instead.
- [ ] Deterministic where it generates (same input, same bytes; a hash check).
- [ ] A test that needs no GPU and no paid service.
- [ ] A skill file with frontmatter (`name`, `description`, `triggers`, `needs`, `outputs`, `model`, `cost`).
- [ ] All factory surfaces covered if it becomes a capability.
- [ ] Provenance and licence of bundled data recorded.
- [ ] A LEARNINGS entry (what worked, what failed, measured cost).
- [ ] No host names, secrets or credit balances in the files.

## Current candidates (summary; the full table is in docs/GAME-FACTORY-UPSTREAM.md)

| Candidate | Source | Suggested destination |
|---|---|---|
| Procedural character pipeline | `tools/chars/build_character.py`, schema, determinism check | `tools/chars/`, capability `chars.procedural` |
| Hero and garment builder | `tools/chars/hero_build.py`, `hero_geo.py` | capability `chars.garment` |
| Deterministic texture helpers | `tools/chars/texgen.py`, `hero_tex.py` | `tools/textures/`, `textures.procedural` |
| Godot character runtime | `game/scripts/characters/*.gd`, bone maps | `templates/godot-project/scripts/characters/` |
| Character reel | `tools/chars/clara_reel.sh` | `tools/chars/reel.sh`, skill `headless-gpu-screenshots` |
| Concept review rubric | `art/reviews/README.md` | `docs/RUBRIC-CONCEPT-REVIEW.md`, skill `review-concept-art` |
| Look and character bible templates | `art/bible/` | `templates/art-bible/` |
| Asset library index | `tools/assets/build_library.py` | `tools/assets/`, `templates/asset-library` |
| Brand and diagram generator | `tools/docs/render_graphics.py` | extend `tools/brand/gen.mjs` with themes |
| Docs link checker | `tools/docs/check_links.py` | `tools/docs/` |
| Audio scaffolding | `tools/audio/*.py`, `cues.json` | `tools/audio/`, `audio.score`, `audio.intake` |
| agy image wrapper | `tools/art/agy_image.py` | `tools/art/`, skill `agy-concept-images` |
| Mystery genre content and tests | `game/autoload/casebook.gd`, `dialog_runner.gd`, tests | `templates/genres/mystery-action-3d/` |
| Victorian look preset | `game/vfx/shaders/victorian/`, `game/data/look/` | `styles/presets/victorian-gaslight/` |
| Learnings and routing rules | `docs/p1a-log.md`, `spec/15`, `spec/16` | `docs/LEARNINGS-BABY-LEWIS.md`, `docs/PREFERENCES-PROCEDURAL-FIRST.md` |

## Rules

- Read-only on game-factory unless the owner explicitly asks for the upstream change.
- Credits and approvals: upstreaming never spends Meshy credits or calls paid APIs.
- Do not claim something is upstreamed until a commit or PR in game-factory exists; use the status log in the doc.
