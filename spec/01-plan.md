# 01 — Plan
> **Superseded in part (2026-12-06):** ordering and credit budget are replaced by [16-revised-plan-procedural-first.md](16-revised-plan-procedural-first.md).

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

## Credit budget (revised 2026-12-06, owner to confirm)
Balance 2026-12-06: **894 credits** (584 monthly, 310 permanent). 42 spent since 936 (ten mood frames and four re-rolls). Monthly credits reset 2026-12-21; whether unused monthly credits roll over is unverified, so assume they do not and plan to use them before then.

Price basis (Meshy tool guide, checked 2026-10-12): image-to-3D with smart topology (meshy-t2.5 or t2) plus texture 15; meshy-7.1 plus texture 30; text-to-3D preview 5 (lite/t2) or 20 (7.1), refine 10; remesh 5; rig 5 (walking and running clips included); animation preset 3 per clip; text-to-motion 3 (swift) or 10 (prime); resize 1; image 3 (nano-banana) or 9 (nano-banana-pro).

| Group | What | Est. credits |
|---|---|---|
| Characters, Clara | concept sheet 27, mesh 30 to 45, remesh 5, rig 5, about 35 preset clips 105, about 10 text-to-motion gaps 30 to 100, retexture 10, 25% retries | 250 to 330 |
| Characters, 4 named NPCs | concept 18, mesh 23, remesh 5, rig 5, about 4 unique clips 12 (the rest retarget from Clara in Godot) | about 65 each, 260 |
| Characters, thugs and crowd (6) | lite mesh, remesh, rig, no custom clips | about 28 each, 170 |
| Props, 64-seed list | 12 hero on 7.1 (about 47 each), 52 standard/clutter on lite (about 27 each); 20 clutter from CC0 or procedural saves about 540 | 1,450 to 2,000 |
| Building ornaments | about 30 hero pieces (cornices, shopfronts, signage, lamp heads); shells are procedural | 700 to 800 |
| Backdrops and concepts | skyline plates, ten district concept frames, character sheets for crowd | about 150 |
| Contingency | 15% | about 450 |
| **Total** | | **about 3,400 to 4,200** |

Against 894 in hand the gap is roughly 2,500 to 3,300. Sequence so the first 894 buys a playable slice and everything else waits for the refresh or a top-up:
1. W2-A0b pipeline spike: one crowd character through mesh, rig, two clips, Godot import and cloth bones (about 45). Gate before spending on Clara.
2. Clara (about 280), then inspector, Okafor, Finn, Slade (about 260). Subtotal about 585.
3. Remaining about 260: Soho hero props (about 5) and the pump, lamp head and shopfront ornaments.
4. After the 2026-12-21 refresh (+626): crowd, remaining props, ornaments. Top up or substitute CC0 for the rest.
