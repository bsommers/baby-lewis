# 08 — Assets: brick buildings, photoreal textures, props

## Sourcing strategy (cheapest that meets the look)
| Asset class | Primary source | Meshy role |
|---|---|---|
| Building shells (walls, windows, doors, roofs) | **Procedural modular kit** (Blender script plus JSON grammar) skinned with CC0 PBR | none |
| Building ornaments (cornices, shop fronts, signage, lamp heads, railings, chimney pots) | Meshy text/image-to-3D, then remesh | primary |
| Ground (setts, cobbles, flagstones, mud, foreshore) | CC0 PBR (Poly Haven / ambientCG) plus our grime variants | none |
| Props (barrels, crates, carts, pump, lamps, furniture) | Meshy | primary |
| Characters | Meshy from our concepts (`05`) | primary |
| Water, fog, sky | shaders plus backdrop cards | none |

## 1. Brick building kit (`buildings.*`)
A modular kit on a **0.5 m grid**, with a storey height of 3.2 m (ground floor 3.6 m).

**Modules** (each with LOD0/LOD1/LOD2 plus a collision box):
`wall_plain`, `wall_window_sash` (6-over-6, 2-over-2), `wall_window_bay`, `wall_door_georgian` (fanlight), `shopfront_{narrow,wide}`, `corner_{in,out}`, `pilaster`, `string_course`, `cornice`, `parapet`, `roof_slate_{ridge,gable,mansard}`, `chimney_stack_{2,4,6}`, `area_railing`, `area_steps`, `downpipe`, `cellar_flap`, `stucco_ground_floor`.

**Grammar.** A building lot in `district/v1` is `{lot, footprint, storeys, style, seed}`. The generator picks modules per bay:
```
facade  := groundFloor upperFloor{storeys-1} cornice roof
bay     := window | blind | door (ground only) | shopfront (ground only)
style   := georgian_terrace | early_victorian_shop | warehouse | workhouse
```
Variation comes from the seed: window rhythm, brick colour (yellow stock / red), soot level, stucco on/off, signage and broken panes.

**Materials.** All modules share a few trim sheets and tiling sets:
- `brick_london_stock` (yellow-brown, mostly sooted), `brick_red_flemish`, each with mortar-recess normal/height, AO and roughness.
- A vertex-colour or mask channel blends `soot`, `damp_base` (rising damp, about 1 m), `moss`, `poster_glue`.
- Windows have a glass shader with dirt and interior mapping (a fake room behind each window, some lit warm).
- Anti-tiling uses stochastic sampling plus macro variation noise (world-space).

**Outputs.** `assets/buildings/kit/*.glb` (one GLB per module, or one GLB with named nodes), `assets/buildings/kit.json` (module catalogue: sockets, bounds, LODs), and per-district baked `MultiMesh`es or merged meshes for draw-call budget.

## 2. Photoreal textures (`textures.*`)
- **Fetch:** generalise `tools/fetch_textures.mjs` into `textures.fetch` (Poly Haven, ambientCG). Write `assets/textures/<set>/<name>_{albedo,normal_gl,rough,ao,height}.<ext>` plus `MANIFEST.json` with licence (CC0) and source URL.
- **Variant:** `textures.variant` bakes wet, sooted and grimed variants procedurally (ImageMagick or a numpy pass): darken albedo, drop roughness for wet, multiply soot masks.
- **From photo:** `textures.from-image` (`img2pbr`) turns our own reference photos or generated images into a seamless tile plus estimated normal/rough/AO. Run it on the build host.
- **Meshy retexture:** for props, `meshy_retexture` with the shared **look suffix**:
  > `, Victorian London 1854, weathered, soot-stained, damp, physically based materials, realistic proportions, soft cinematic lighting, subtle painterly finish`
- **Budgets:** tiling sets at 2K (hero ground 4K), props at 1K–2K. Ship as VRAM-compressed (BPTC/ASTC) via Godot import settings. Keep the source in the asset library, not in git.

## 3. Prop catalogue (`props.*`)
`assets/props/catalog.json` (`props/v1`):
```json
{
  "schema": "props/v1",
  "props": [
    { "id": "broad_st_pump", "class": "hero", "district": ["soho"],
      "source": "meshy", "method": "image-to-3d",
      "concept": "assets/concepts/props/broad_st_pump.png",
      "prompt": "cast-iron Victorian street water pump with long curved handle, fluted column, lion-head spout",
      "targetTris": 8000, "texRes": 2048, "realHeightM": 2.4,
      "collision": "convex", "status": "planned" }
  ]
}
```
`class`: `hero` (≤ 15k tris, 2K), `standard` (≤ 5k, 1K), `clutter` (≤ 1.5k, 512, instanced).

**Slice prop list (≈60).** Grouped by district; each line is one catalogue entry with variants.
- *Street:* gas lamp post (2 styles), Broad St pump, horse trough, iron bollard, cellar flap, hand cart, costermonger barrow, handcart wheel, crate stack, sack pile, barrel (3), bucket, broom, laundry line set, wall posters (decals), cholera notice board, street sign plates, boot-scraper, coal-hole cover.
- *Pub:* bar counter, beer engine pumps, pewter tankards, stools, settle bench, table (2), oil lamp, fireplace set, kegs, dartboard, chalkboard.
- *Print shop:* hand press (Albion/Columbian-style, generic), type cases, composing stick, ink rollers, paper stacks, drying lines with sheets, desk, lantern.
- *Riverfront:* wooden jib crane, bollards, mooring ring, rope coil, anchor, lighter (boat), Thames sailing barge (hulk, background), crates, tea chests, sacks, gangplank, brazier, ship's lantern, oars, net, chain, timber piles.
- *Clue items:* metal cup, half-burnt ledger, new-minted coins, hatpin, notebook, arsenic packet.

**Batch flow** (`props.plan` → Meshy MCP → `props.ingest`):
1. `props.plan --district soho` lists `planned` entries, estimates credits (preview + refine + remesh) and writes `assets/props/batch-<n>.json`.
2. An agent runs the batch through the Meshy MCP tools: `meshy_text_to_3d` or `meshy_image_to_3d` → `meshy_text_to_3d_refine` → `meshy_remesh` (target tris) → `meshy_resize` (real height) → `meshy_download_model` to `assets/_incoming/meshy/`. Every credit-spending call asks for approval (`09`).
3. `props.ingest` runs `meshy.mcp-intake` → `meshy.import` (no rig) → `textures` shrink → collision generation → updates `status: imported` with provenance (task id, plan, licence).
4. `props.sheet` renders a contact sheet under the look preset for review. Rejects go back to `planned` with notes.

## Provenance and licence
- Every Meshy asset records `{source: "meshy", taskId, plan, visibility, prompt, createdAt, licence}`. The licence follows our Meshy plan (paid plan: commercial use; confirm in Meshy's ToS). The factory's `meshy.import` already derives this when `plan` is supplied, and **we always supply it**.
- CC0 textures keep their source URL.
- `library.license-audit` must be clean before any public release.
- Meshy deletes task outputs after **3 days** *(verify)*: download the same day.

## Storage
Binaries live in the private asset library (`library.*`, sha256-addressed, GitHub Release blobs), not in the game repo. The game repo holds catalogues, manifests and small placeholder files. `assets/_incoming/` is git-ignored.
