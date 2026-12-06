# 10 — game-factory tooling to build

Everything here goes into `~/src/fun/game-factory` and follows its rules (`AGENTS.md`): each capability is `{name, summary, inputSchema, outputSchema, handler}` in `factory-core/<area>/capabilities.mjs`, registered in `factory-core/index.mjs`, with a risk class in `risk.mjs`, available on CLI/HTTP/MCP/import, and tested under `test/`. Output is deterministic where it can be.

## New and extended capability areas
| Area | Capability | Risk | What it does |
|---|---|---|---|
| meshy | `meshy.mcp-doctor` | read | Validates the Meshy MCP setup (key file mode/format without printing it, wrapper present, pinned version, client registration, permission rules) |
| meshy | `meshy.mcp-intake {dir, plan, out}` | write | Ingests `meshy_output/` downloads and metadata → `meshy.import` with full provenance; idempotent by sha256 |
| buildings | `buildings.kit-gen {style, out, lods}` | exec | Blender headless: emit modular brick kit modules (GLB per module + `kit.json`) |
| buildings | `buildings.facade {lot, seed}` | read | Grammar → module placement list (pure JS, testable, deterministic) |
| buildings | `buildings.bake {district}` | write | Merge or MultiMesh placements per district; LOD and collision |
| buildings | `buildings.validate` | read | Sockets line up, no gaps or overlaps, storey heights, grid alignment |
| textures | `textures.fetch` | net | Generalised `fetch_textures.mjs` (Poly Haven, ambientCG) with manifest and licences |
| textures | `textures.variant {set, kinds:[wet,soot,grime,damp]}` | write | Procedural material variants |
| textures | `textures.from-image` | exec | Photo → seamless PBR (img2pbr), on the build host |
| textures | `textures.audit` | read | Resolution budgets, normal convention (GL), missing maps, licence present |
| props | `props.validate` / `props.plan` / `props.ingest` / `props.sheet` | read / read / write / exec | Catalogue schema; batch plan plus credit estimate; post-download intake; contact sheet under a look preset |
| dialog | `dialog.validate` / `dialog.simulate` / `dialog.graph` / `dialog.export` / `dialog.import` | read / read / read / write / write | See `07` |
| mystery | `mystery.validate {case}` | read | Schema; every gating fact has ≥ 2 independent routes; no cycles; all clue ids exist in dialog or clue spots |
| mystery | `mystery.simulate {case, dialogs, seeds}` | read | A bot plays the case graph abstractly and reports the minimum and maximum steps to solve and any dead ends |
| look | `look.validate` / `look.apply {preset, project}` | read / write | `look/v1` JSON → Godot `Environment` + `CameraAttributes` + post resources; the same JSON drives three.js for the web path |
| look | `look.shots {project, district, cams}` | exec | Headless GPU screenshot set per camera bookmark, plus a contact sheet (on `tools/shot.sh`) |
| district | `district.validate` / `district.blockout` | read / write | `district/v1` (extends `level3d`): street graph, lots, lamps, fog volumes, props, nav; block-out scene generation |

## Templates and presets
- `templates/genres/mystery-action-3d/` (see `03`) and the `--genre mystery-action-3d` flag for the Godot path. `bin/factory-scaffold.sh` currently routes genres to `--web`; extend it so a genre can declare `engine: godot` in its `genre.json`.
- `styles/presets/victorian-gaslight/` (`style.json` validated by `style.schema.json`): palette, fog, bloom, tonemap, character shader parameters, prompt look suffix for Meshy, reference rules. Add it to `docs/STYLES.md`.
- Godot shaders under `templates/godot-action3d/vfx/` (or genre overlay): `character_soft.gdshader`, `wet_surface.gdshader`, `brick_soot_blend.gdshader`, `thames_water.gdshader`, `window_interior.gdshader`, `post_soft_bloom.gdshader`.
- `tools/meshy/` wrappers (from `09`). Add `--with meshy` to scaffold them, the permission block and the gitignore lines.

## Schemas (`spec/v4/schemas/`)
`mystery-case.schema.json`, `dialog.schema.json`, `district.schema.json`, `prop-catalog.schema.json`, `look.schema.json`, `building-kit.schema.json`. Each gets golden vectors in `spec/vectors/` and a test.

## Guide routing
Add router entries in `factory-core/guide/` so `factory guide route "victorian mystery game"` (and "detective", "noir", "foggy city", "brick buildings", "dialog tree", "meshy mcp") rank the new skills and capabilities.

## Docs
- `docs/GENRE-MYSTERY-ACTION-3D.md`, `docs/MESHY-MCP.md`, `docs/BUILDINGS.md`, `docs/DIALOG.md`, `docs/LOOK-PRESETS.md`.
- Update `README.md` layout table, `docs/GENRES.md`, `docs/STYLES.md`, `docs/SECURITY.md` (key file row), `CHANGELOG.md`.
- After the slice: `docs/LEARNINGS-BABY-LEWIS.md` and `examples/baby-lewis/`.

## Tests (must pass before merge)
- Unit: grammar determinism (same seed → byte-identical placement list), schema vectors, validators catch each seeded defect (dangling dialog node, single-route fact, overlapping modules, wrong normal convention).
- Surface parity: every new capability via CLI, HTTP, MCP and import (`factory-core/parity`).
- `meshy.mcp-intake` against a fixture `meshy_output/` (no network). `meshy.mcp-doctor` against fixture key files (wrong mode, symlink, bad prefix → fail; the key is never in output).
- Godot headless: genre template builds, the demo case can be solved by the bot, and `look.shots` produces non-empty, non-black images.
