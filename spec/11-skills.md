# 11 — New factory skills

Skills live in `game-factory/skills/<name>.md` with the existing front-matter (`name, description, triggers, needs, outputs, model, cost, capabilities`), are listed in `skills/INDEX.json`, and are covered by the skill coverage test (`COVERAGE-ALLOW.json` only for deliberate gaps). Each has: When to use, Steps, Gotchas, Verification.

| Skill | Triggers (sample) | Model | Capabilities | Summary |
|---|---|---|---|---|
| `make-mystery-action-3d` | detective game, mystery game, victorian, noir, investigation 3d | sonnet | `project.new`, `mystery.*`, `dialog.*`, `look.apply` | Genre router: scaffold, write the case contract, plan the swarm |
| `meshy-mcp-setup` | meshy mcp, connect meshy, meshy api key, meshy server | haiku | `meshy.mcp-doctor` | Key file, wrapper, registration, permissions, smoke test (from `09`) |
| `meshy-mcp-batch` | batch generate props, meshy batch, generate assets with meshy | sonnet | `props.plan`, `props.ingest`, `meshy.mcp-intake`, `meshy.verify` | Run a planned batch through the MCP tools with credit caps, download same day, ingest |
| `brick-buildings` | brick buildings, victorian street, terraced houses, building kit, facades, warehouses | sonnet | `buildings.*`, `textures.variant` | Modular kit + grammar → districts; trim sheets, soot/damp masks, interior-mapped windows |
| `photoreal-textures` | photoreal textures, pbr from photo, wet cobbles, grime, weathering | sonnet | `textures.*` | Fetch CC0, make variants, photo→PBR, audit budgets; extends `photoreal-pbr-levels` |
| `fog-and-gaslight-lookdev` | fog, volumetric fog, gas lamps, night city, soft bloom, anime tint | fable (look bible, shot critique) / sonnet (shader + settings) | `look.*` | Look preset JSON, Godot env/fog/glow tuning loop with screenshot gates |
| `dialog-trees` | dialog, conversation, branching dialogue, interrogation, barks | sonnet | `dialog.*` | Write, validate, simulate and export `dialog/v1`; VO keys; style rules |
| `mystery-case-design` | clues, deduction, case file, whodunit, casebook | sonnet | `mystery.*` | Case graph authoring with the two-route rule, bot solvability |
| `period-props` | props, victorian props, set dressing, clutter | fable (hero-prop prompts) / haiku (batch) / sonnet (review) | `props.*` | Catalogue entries, prompt + look suffix, class budgets, contact-sheet review |
| `stylized-photoreal-characters` | character shader, anime tint, rim light, hair highlight, skirt cloth | fable (design, concepts, critique) / sonnet (rig, shader, QA) | `meshy.rig-map`, `anim.*` | Concept → Meshy → rig → cloth chains → character shader → turntable QA |
| `visual-exploration` | concept art, mood board, look bible, art direction, explore visuals | fable | `look.shots`, `props.sheet` | Divergent-then-convergent visual exploration: mood frames, palette/lighting studies, prompt library, critique loop against the bible |
| `character-crafting` | character design, costume, turnaround, expression sheet, character bible | fable | `meshy.mcp-intake` | Character bible → silhouette/costume → turnaround prompts → expression and gesture sheets → approval |
| `water-and-riverfront` | river, thames, docks, wharf, tide, water shader | sonnet | `look.*`, `district.*` | Murky water shader, tide states, foreshore decals, mooring props |

## Skill body template (example: `brick-buildings`)
```markdown
---
name: brick-buildings
description: Build period brick streets from a modular kit and a facade grammar, skinned with sooted PBR brick and interior-mapped windows.
triggers: [brick buildings, victorian street, terraced houses, building kit, facades, warehouse, georgian terrace]
needs: [Blender 4.x+, Node 22+, Godot 4.7]
outputs: [assets/buildings/kit/*.glb, assets/buildings/kit.json, districts/*.json]
model: sonnet
cost: medium
capabilities: [buildings.kit-gen, buildings.facade, buildings.bake, buildings.validate, textures.variant]
---
# brick-buildings
## When to use
Any game that needs believable streets of masonry buildings without hand-modelling each one.
## Steps
1. `buildings.kit-gen --style georgian_terrace --lods 3` (on the build host).
2. Author lots in `district/v1` (footprint, storeys, style, seed); `buildings.facade` previews placements.
3. `buildings.validate`, then `buildings.bake --district soho`.
4. Apply `brick_london_stock` + soot/damp masks; enable interior windows.
5. `look.shots --district soho`; compare against the look checklist.
## Gotchas
- Keep everything on the 0.5 m grid or sockets drift.
- Mortar needs a height or parallax term; a normal map alone reads flat under grazing lamp light.
- Merge per block, not per district: large merged meshes defeat culling.
## Verification
`buildings.validate` ok, same seed gives the same output, the district screenshot shows no tiling at 5 m or 40 m.
```
