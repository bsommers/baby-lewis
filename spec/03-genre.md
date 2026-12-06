# 03 — New factory genre: `mystery-action-3d`

The factory has two genre starters today, both web 2.5D (`brawler-2.5d`, `fighter-2.5d`). This adds the first **Godot 3D** genre starter. It is reusable for any third-person investigation and action game (noir, Victorian, steampunk, modern procedural).

## What `factory new <dir> "<Title>" --genre mystery-action-3d` gives you
Godot scaffold (`templates/godot-action3d/`) plus the genre overlay `templates/genres/mystery-action-3d/`:

| Part | Content |
|---|---|
| `scenes/district_demo.tscn` | One lit street block (procedural brick kit facades, two gas lamps, fog volume, wet cobbles), with the player spawn and one NPC |
| `scripts/player/` | Third-person controller on `locomotion3d` JSON (walk, run, sprint, crouch, climb-up, vault, dodge), `camera3d` rigs: explore / combat / chase / dialog |
| `scripts/investigation/` | `clue_spot.gd` (examine prompt, close-up camera, writes to the casebook), `casebook.gd` (autoload), `deduction_board.gd` (UI that links clues into deductions, validated against the case JSON) |
| `scripts/dialog/` | `dialog_player.gd`: runs `dialog/v1` JSON with conditions on casebook facts, lines that reveal clues, choices, and a "press" or "present evidence" mechanic |
| `scripts/combat/` | `combat3d` moves for the light brawler (jab, cross, shove, grab, counter, dodge, improvised weapon), `ai3d` thug/runner archetypes |
| `scripts/chase/` | Chase path follower for the runner AI, obstacle pacing, "lose the tail" stealth checks |
| `data/cases/demo_case.json` | 4 clues, 2 deductions, 1 accusation; passes `mystery.validate` |
| `data/dialog/demo.dialog.json` | One interview; passes `dialog.validate` |
| `data/look/victorian-gaslight.json` | Look preset (see `04`): environment, fog, tonemap, bloom, post |
| `tests/` | GUT/headless tests: case solvable, dialog reachable, camera rigs within limits, controller moves |
| `docs/GENRE.md` | How to extend it, copied from factory `docs/GENRE-MYSTERY-ACTION-3D.md` |

Style preset applied: **`victorian-gaslight`** (new; see `10`). The look is generic enough that you can swap the preset to `noir-rain` or `steampunk-brass` later.

## Genre definition (for `docs/GENRES.md`)
| `--genre` | Family | What you get | Doc |
|---|---|---|---|
| `mystery-action-3d` | 3d / mystery-action | Godot 4.7 third-person investigation + brawl/chase: casebook, deduction board, `dialog/v1` player, `mystery/v1` case graph, combat3d brawler moves, fog/gas-light look preset `victorian-gaslight`, demo district | `GENRE-MYSTERY-ACTION-3D.md` |

New family label: **mystery-action** (3D investigation + action). Add it to the families list in `GENRES.md`.

## Core loops the genre bakes in
```
explore district ──► find clue spot ──► examine (close-up, casebook entry)
      ▲                                      │
      │                                      ▼
  chase / brawl ◄── confront suspect ◄── deduction board (link clues → deduction)
      │                                      │
      └──► new area / new witness ◄── dialog (press / present evidence)
```

## Data contracts (schemas in the factory `spec/v4/schemas/`)
- `mystery-case.schema.json` (`mystery/v1`): clues, facts, deductions (`requires: [clue|fact ids]`, `yields: fact`), accusations, gating of locations and NPCs on facts.
- `dialog.schema.json` (`dialog/v1`): see `07`.
- `district.schema.json` (`district/v1`): street graph, building lots (kit + grammar seed), lamp positions, fog volumes, prop placements, nav hints. Extends `level3d`.
- `prop-catalog.schema.json` (`props/v1`): see `08`.
- `look.schema.json` (`look/v1`): see `04`.

## Genre skill
`skills/make-mystery-action-3d.md` (see `11`) is the router entry for "make a detective / mystery / noir / Victorian 3D game".

## Reference game
`baby-lewis` becomes `examples/baby-lewis/` in the factory after the slice: it holds what the factory lifted from it, a sample case, sample dialog and look preset screenshots.
