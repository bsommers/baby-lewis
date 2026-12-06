# 01 — Plan

## Goal
Ship a playable vertical slice: **one case, two districts (Soho and the Thames riverfront), one night**. You can see and control the heroine, investigate clues, take part in two dialog scenes and one deduction, fight one street brawl and run one rooftop/wharf chase. The slice should look like the target look in screenshots. Build the reusable parts as game-factory capabilities as we go, not after.

## Principles (from the factory's LEARNINGS docs)
- **Contract first.** Write `ARCHITECTURE.md` (autoloads, signals, JSON schemas for cases, dialog, levels and props) before agents run in parallel. Swarm tasks get disjoint `owns`.
- **Data first.** Cases, dialog, combat moves, camera rigs, district layouts and prop placements are JSON validated against schemas. A headless JS reference (`mystery.*`, `dialog.*`) checks that they can be solved and reached, and the Godot runtime loads the same files.
- **Look-dev is a gate.** Every district has a screenshot set rendered headless (`tools/shot.sh`). Exposure, fog and bloom are tuned until the images match `04` and the reference board.
- **Credits are money.** Meshy calls that spend credits go through an approval prompt and a credit budget per wave (see `09`, `08`).
- **Heavy runs go on the build host** (`tools/remote/rexec.sh`). Host names stay out of committed files.

## Waves
Each wave runs agents in parallel with disjoint file ownership. Use Sonnet unless the entry says otherwise. Haiku handles mechanical edits. **Fable 5.2 handles imaginative visual and character work** (see [15-model-routing.md](15-model-routing.md)).

### Wave 0 — foundations (≈1–2 days)
| ID | Task | Owns | Model |
|---|---|---|---|
| W0-A | Set up the Meshy MCP server, key file, wrapper and permission rules (`09`), then run a smoke test with `meshy_check_balance` | `tools/meshy-mcp.sh`, `.claude/settings.json`, `docs/MESHY-MCP.md` | haiku |
| W0-B | Scaffold the game: `factory new ~/src/fun/baby-lewis "Fog & Gaslight"` with the Godot action3d template. Add `ARCHITECTURE.md` | `project.godot`, `scripts/autoload/*`, `ARCHITECTURE.md` | sonnet |
| W0-C | Factory: genre `mystery-action-3d` skeleton plus style preset `victorian-gaslight` (`03`, `10`) | factory `templates/genres/mystery-action-3d/`, `styles/presets/victorian-gaslight/` | sonnet |
| W0-D | Factory: `meshy.mcp-intake` (ingest `meshy_output/` into `meshy.import` with provenance) | factory `factory-core/meshy/mcp-intake*.mjs`, test | sonnet |

### Wave 1 — pipelines (≈3–4 days)
| ID | Task | Model |
|---|---|---|
| W1-A | `buildings.*`: modular brick facade kit generator (Blender plus JSON grammar), trim sheets, LODs (`08`, `10`) | sonnet |
| W1-B | `textures.*`: photoreal PBR intake (Poly Haven/ambientCG CC0 plus Meshy retexture), plus wet/soot/grime variants (`08`) | sonnet |
| W1-C | `dialog.*`: schema, validator, reachability sim and Godot runtime player (`07`) | sonnet |
| W1-D | `mystery.*`: case graph schema (clues → deductions → accusations), solvability validator (`06`, `07`) | sonnet |
| W1-E | `props.*`: catalogue schema, Meshy prompt templates, batch generation plan, budget checks (`08`) | sonnet |
| W1-V | **Visual exploration:** look bible (mood frames, palette variants, lighting studies per district), Meshy prompt library and look suffix, reference-board curation notes (`04`) | **fable** |
| W1-K | **Character crafting:** Clara + slice cast: personality → silhouette → costume → turnaround concept prompts, expression sheets, gesture vocabulary (`05`) | **fable** |
| W1-F | Look-dev shader pass: fog volumes, gas-lamp light profile, wet-cobble material, soft anime rim/bloom post (`04`) | sonnet |

### Wave 2 — content for the slice (≈5–7 days)
| ID | Task | Model |
|---|---|---|
| W2-A0 | Concept approval loop: generate turnarounds from W1-K prompts (`meshy_text_to_image`/`image_to_image`), critique, iterate until approved | **fable** (owner approves) |
| W2-A | Heroine plus 4 NPCs through Meshy (image → 3D → remesh → rig → animate), then `meshy.verify` and `meshy.rig-map` (`05`) | sonnet |
| W2-B | Soho district block-out, then the dressed version (Broad Street, a pump, a pub, a print shop, alleys) | sonnet |
| W2-C | Thames riverfront block-out, then the dressed version (wharf, stairs, warehouses, moored lighters, mudflats) | sonnet |
| W2-D | ~60 props through `props.*` (`08`) | fable writes hero-prop prompts; haiku runs batches; sonnet reviews ingest |
| W2-E | Case 1 data: clues, dialog, deduction board (`07`) | sonnet |
| W2-F | Combat/chase tuning with bots (`06`, `13`) | sonnet |
| W2-G | Ambience and music (`12`) | sonnet |

### Wave 3 — integrate and polish (≈3 days)
Integration pass, screenshot QA per district (fable judges look against the bible; sonnet fixes), performance budgets, packaging (`tools/build.sh`), the LEARNINGS doc for the factory, and a factory release.

## Definition of done for the slice
- `tools/run_tests.sh`, `node --test` (factory) and `mystery.validate`/`dialog.validate` are all green.
- The bot completes the case on three seeds (`13`).
- Screenshot set for each district passes the look-dev checklist (`04`, `13`).
- Holds 60 fps at 1440p on the target GPU and 30 fps on the minimum spec (`13`).
- Every imported asset has a provenance and licence record. `library.license-audit` is clean.
- The factory has the new genre, capabilities and skills, with tests on all four surfaces (CLI/HTTP/MCP/import), and `docs/LEARNINGS-BABY-LEWIS.md` is written.

## Credit budget (initial, owner to confirm)
| Wave | Use | Est. credits |
|---|---|---|
| 0 | smoke tests | < 50 |
| 2-A | 5 characters × (image-to-3D 20–30 + remesh 5 + rig 5 + ~8 anims × 3) | ≈ 300 |
| 2-D | 60 props × (preview 20 + refine 10 + remesh 5), ~30% retries | ≈ 2,300 |
| buildings | Meshy for hero ornaments only (cornices, signage, lamp heads) ~20 | ≈ 700 |
| **Total** |  | **≈ 3,400** *(verify against current pricing)* |

**Balance on 2026-12-05: 936 credits** (626 monthly, refreshes 2026-12-21; 310 permanent). That covers wave 0, the characters (W2-A) and about 20 hero props. The rest of the prop list needs a top-up, the next monthly refresh, or more CC0 and procedural props in place of Meshy ones.
