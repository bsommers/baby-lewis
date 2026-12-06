# ARCHITECTURE — Fog & Gaslight (the swarm contract)

This is the contract every wave 1/2 agent works against. Design intent lives in `spec/` (read-only for agents). If code and this file disagree, fix the code or open a change to this file. Never change a signal, method signature, JSON field or owned path silently.

Status: wave 0 contract (W0-B, 2026-12-05); sections 4.1, 4.6 to 4.8 and 5 refreshed 2026-12-06 to match what is built. Readable overview with diagrams: [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md).

## 1. Engine and project layout

- **Godot 4.7, GDScript, Forward+, Jolt physics.** The Godot project root is `game/` (`res://` = `game/`). The repo root holds tooling, docs, spec and asset intake.
- Scaffolded with `factory new` (Godot path, `templates/godot-project`: autoloads, test runner, tools, swarm docs). The `templates/godot-action3d` skeleton (player, camera rigs, locomotion3d, combat3d, ai3d, animgraph, level, vfx and their tests) was then overlaid into `game/`, because `factory new` does not take the action3d template yet.
- **Genre overlay pending.** The factory genre `mystery-action-3d` (spec/03, W0-C) is being built in parallel. When it lands, apply it with `factory sync` or the overlay command. It adds `scripts/investigation/`, `scripts/dialog/`, `scripts/chase/`, the demo district and the `victorian-gaslight` look preset. Where the overlay and this file disagree, merge into the contract below; don't let the overlay replace autoload APIs that agents already depend on.

```
baby-lewis/
├── spec/                     design docs (read-only; never edit or delete)
├── ARCHITECTURE.md           this contract
├── README.md
├── .claude/settings.json     Meshy permission rules (spec/09 §5)
├── tools/                    factory tools: run_tests.sh, godot.sh, install_godot.sh, shot.sh, build.sh, bench.sh, qa.sh, swarm-tracker/
├── docs/                     swarm docs (SWARM.md, PLAYBOOK.md, LEARNINGS.md), MESHY-MCP.md (W0-A)
├── assets/_incoming/         raw downloads (Meshy, textures) before intake; git-ignored
├── assets-src/               source files that are small enough for git (Blender grammar JSON, notes)
├── art/                      Fable-owned look bible, character bibles, prompts, reviews (spec/15)
└── game/                     Godot project (res://)
    ├── project.godot
    ├── export_presets.cfg
    ├── autoload/             Defs, Events, Settings, Game, Casebook, DialogRunner, LookManager
    ├── scenes/               main.tscn, player.tscn, camera_rig.tscn, districts/, ui/
    ├── scripts/
    │   ├── player.gd, camera_rig.gd, camera/, locomotion/, animgraph/   (action3d skeleton)
    │   ├── combat/, ai3d/, boss/, limb/, level/, vfx/                     (action3d skeleton)
    │   ├── investigation/    clue_spot.gd, deduction_board.gd             (genre overlay / W1-D)
    │   ├── dialog/           dialog UI + camera director                  (W1-C)
    │   ├── chase/            chase path follower, stealth checks          (W2-F)
    │   └── districts/        district loader / block-out builder          (W2-B/C)
    ├── vfx/                  shaders (fog, wet surface, character_soft, post)
    ├── data/
    │   ├── cases/*.json            mystery/v1
    │   ├── dialog/*.dialog.json    dialog/v1
    │   ├── districts/*.json        district/v1
    │   └── look/*.json             look/v1
    ├── assets/
    │   ├── props/catalog.json      props/v1
    │   ├── models/, buildings/, textures/, characters/   (imported assets, via the asset library)
    └── tests/                run_all.gd, test_case.gd, test_*.gd (+ action3d suites in subfolders)
```

Run tests: `tools/run_tests.sh [filter]` (headless; runs every `game/tests/test_*.gd`). Install Godot first with `tools/install_godot.sh`. Heavy runs (tests, shots, exports, benches) go on the build host via `tools/remote/` when available. Host names never go into repo files.

## 2. Ground rules

- **Talk through `Events`.** Modules don't hold references to each other's nodes. They emit and connect on the `Events` bus or call an autoload's public API.
- **Data first.** Cases, dialog, districts, looks and props are JSON with a `schema` field. Code loads them; it never hard-codes case content. Validators (`mystery.validate`, `dialog.validate`, `district.validate`, `props.validate`, `look.validate` in the factory) gate merges.
- **Static typing** in GDScript (typed vars, typed returns). Keep `tools/run_tests.sh` green; never weaken a test to pass.
- **Additive changes only to shared files.** New signals go at the end of the relevant section in `events.gd` with a doc comment. Renames or removals need a change to this file first.

## 3. Autoloads

Registered in `game/project.godot` in this order: `Defs`, `Events`, `Settings`, `Game`, `Casebook`, `DialogRunner`, `LookManager`. `Defs`, `Events`, `Settings` and `Game` come from the factory template. `Casebook`, `DialogRunner` and `LookManager` are wave 0 contract stubs with working load/state code and `push_warning` placeholders where the owner fills them in.

### 3.1 Events (`autoload/events.gd`) — signal bus
Template signals (kept; some are shooter-flavoured and unused here): `player_hurt(dmg)`, `player_died`, `enemy_killed(kind, pos)`, `pickup_taken(kind, amount)`, `health_changed(hp, lives)`, `door_opened(id)`, `level_completed(stats)`, `message(text)`, `state_changed(new_state, old_state)`, `level_loaded(id)`, `level_requested(id)`, `settings_changed`, `paused_changed(is_paused)`, `sfx(sound_name, pos)`, `music(track)`, `enemy_alerted(kind, pos)`, `enemy_hurt(kind, pos)`, `noise(pos, radius)`, and others (weapon/ammo/crosshair, unused).

Fog & Gaslight contract signals:

| Signal | Emitted by | Meaning |
|---|---|---|
| `clue_found(clue_id: String, source: String)` | Casebook | clue added; source `examine` / `dialog` / `pickup` |
| `fact_set(fact_id: String)` | Casebook | a fact became true |
| `deduction_attempted(deduction_id: String, ok: bool)` | Casebook | deduction board result |
| `accusation_made(accusation_id: String, ok: bool)` | Casebook | accusation result |
| `composure_changed(value: int, max_value: int)` | Casebook | composure (replaces fail state, spec/06) |
| `dialog_started(dialog_id)` / `dialog_ended(dialog_id, end_node)` | DialogRunner | dialog lifecycle |
| `dialog_line(dialog_id, node_id, speaker, text, shot, anim)` | DialogRunner | a line to show; `shot`/`anim` are director hints |
| `dialog_choices(dialog_id, node_id, choices: Array)` | DialogRunner | available choices (`if` already filtered) |
| `mode_changed(new_mode, old_mode)` | Game | `explore` / `examine` / `dialog` / `deduction` / `brawl` / `chase` / `stealth` |
| `camera_rig_requested(rig: String)` | any mode owner | `explore` / `combat` / `chase` / `dialog` / `examine` |
| `clue_spot_focused(spot_id, focused: bool)` | clue_spot.gd | shimmer / prompt in range |
| `look_applied(preset_id)` | LookManager | look preset applied |
| `chase_ended(chase_id, caught: bool)` | chase | chase outcome |
| `suspicion_changed(value: float)` | stealth | 0..1 suspicion meter |

### 3.2 Defs (`autoload/defs.gd`)
Constants and tables (levels, SFX and music names). Wave 1 replaces the shooter level table with district ids (`soho`, `river`).

### 3.3 Settings (`autoload/settings.gd`)
User options in `user://settings.cfg` plus Low/Medium/High/Ultra quality presets. Public: `get_value(section, key)`, `set_value(section, key, value, apply_now=true)`, `preset()`, `load_settings()`, `save()`, `reset_to_defaults()`, `apply()`, `apply_to_viewport(vp)`, `apply_to_environment(env)`, `apply_to_light(light)`. Emits `Events.settings_changed`. Accessibility options from spec/06 (subtitles, hold-to-toggle, counter assist, high-contrast shimmer, motion blur, fog-density floor, Keen Eye) are added here as keys under an `accessibility` section.

### 3.4 Game (`autoload/game.gd`) — flow state
Template state machine: `State { TITLE, PLAYING, PAUSED, INTERMISSION, GAME_OVER, VICTORY }`; `set_state(to)`, `can_transition(to)`, `toggle_pause()`, `new_game(id, skill)`, `start_level(id)`, `restart_level()`, `complete_level(extra)`, `quit_to_title()`, `set_level_parent(node)`, `current_level()`. Wave 1 adapts it: levels become districts, lives/weapons go away (no game over, spec/06), and it gains `mode: String`, `set_mode(mode)` (emits `mode_changed` and the matching `camera_rig_requested`) and a save/load that includes `Casebook.snapshot()`.

### 3.5 Casebook (`autoload/casebook.gd`) — case knowledge
State: `case_id`, `case_data` (parsed mystery/v1), `clues {id: {source}}`, `facts`, `items {id: count}`, `flags`, `composure` (0..`MAX_COMPOSURE` = 5).

| Method | Notes |
|---|---|
| `load_case(id) -> bool` | loads `res://data/cases/<id>.json`, requires `schema == "mystery/v1"` |
| `reset()` | |
| `add_clue(clue_id, source="examine") -> bool` | false if already known; emits `clue_found` |
| `has_clue(id)`, `set_fact(id)`, `has_fact(id)` | `set_fact` emits `fact_set` once |
| `add_item(id, n=1)`, `item_count(id)` | |
| `change_composure(delta)` | emits `composure_changed` |
| `check(cond) -> bool` | `fact:` / `clue:` / `item:` / `flag:` prefix; leading `!` negates; `""` is true |
| `apply_effect(effect)` | `fact:x`, `clue:x`, `item:x`, `item:-x`, `flag:x`, `composure:-1` |
| `try_deduction(deduction_id, inputs: PackedStringArray) -> bool` | **W1-D**: compare with case `requires`, set yielded fact, else lose composure |
| `accuse(accusation_id, evidence: PackedStringArray) -> bool` | **W1-D** |
| `snapshot() -> Dictionary`, `restore(d)` | for saves |

### 3.6 DialogRunner (`autoload/dialog_runner.gd`) — dialog/v1 player
State: `dialog_id`, `dialog_data`, `node_id`. Methods: `start(id, start_node="") -> bool` (loads `res://data/dialog/<id>.dialog.json`), `advance()`, `choose(i)`, `press() -> bool`, `present(clue_id) -> bool`, `stop()`, `bark(id, key="idle") -> String`, `is_running()`. **W1-C** implements traversal: evaluate `if` with `Casebook.check`, apply `effects` with `Casebook.apply_effect`, write `reveals` with `Casebook.add_clue(id, "dialog")`, and emit `dialog_line` / `dialog_choices` / `dialog_ended`. UI and the camera director only listen to signals.

### 3.7 LookManager (`autoload/look_manager.gd`) — look/v1 presets
State: `preset_id`, `preset`, `wetness` (0..1, global shader uniform). Methods: `load_preset(id) -> bool` (loads `res://data/look/<id>.json`), `apply_to(env: Environment, attrs: CameraAttributes = null)`, `set_district(district_id)` (per-district overrides such as fog density), `set_wetness(v)`. **W1-F** implements apply. Order: LookManager sets the art values, then `Settings.apply_to_environment(env)` switches effects off for lower quality presets.

## 4. Data contracts

Schemas live in the factory (`spec/v4/schemas/`). Every file carries `"schema": "<name>/v1"`. Ids are `snake_case`, unique per file; cross-file references use `kind:id` (`clue:metal_cup`, `fact:not_cholera`, `item:coin`, `flag:met_finn`).

### 4.1 Cases — `game/data/cases/<case_id>.json` (`mystery/v1`, spec/03, 06, 07)
As built, the case file is a set of **maps keyed by id** (not arrays); the factory schema (`spec/v4/schemas/mystery-case.schema.json`) wins over any older array sketch. Top level: `schema`, `id`, `title`, `notes`, `start` (location id), `composure {start}`.
- `locations{id: {name, scene, start?}}`; `npcs{id: {name, location, dialog, notes?}}`; `items{id: {name, initial}}`.
- `spots{id: {name, location, clues[], prompt}}`: physical clue locations (one location each).
- `clues{id: {name, text (casebook text), tag: who|what|where|when|how|why, source}}`. `source` is `dialog:<id>`, `spot:<id>`, or a list of them (two routes).
- `facts{id: {name, initial?, notes?}}`.
- `deductions[]`: `{id, name, text, requires: [clue:/fact: refs, 2–3], yields: "fact:<id>"}`; at least one input from dialog or examination.
- `accusations[]`: `{id, suspect, text, requires: [...], correct: bool}`; wrong accusations are red herrings that cost composure.
- `gates{locations{id: [conditions]}, npcs{id: [conditions]}}`: places and NPCs gated on `fact:`/`item:`/`clue:` conditions.
- Rules enforced by `mystery.validate` (factory): no cycles, all ids resolve (clues revealed by a dialog or a clue spot), **at least 2 independent routes to every gating fact**. `mystery.simulate` proves a bot can solve it on seeds 1–3.
- Slice: `case01_water_is_clean.json` (Case 1, spec/07): 5 locations, 4 NPCs, 9 spots, 14 clues, 5 facts, 8 deductions, 3 accusations. Graph: `docs/STORY.md`.

### 4.2 Dialog — `game/data/dialog/<dialog_id>.dialog.json` (`dialog/v1`, spec/07)
- Top level: `schema`, `id`, `speakers {id: {name}}`, `start`, `nodes {id: node}`, `barks {key: [lines]}`.
- Line node: `speaker`, `text` (≤ 200 chars), `next`, optional `shot` (`two_shot`, `ots_reverse`, `push_in`, …), `anim`, `reveals: ["clue:x"]`, `press: <node>`, `effects: [...]`, `if`, `notes` (writer notes; never in `text`).
- Choice node: `choices: [{text, next, if?, effects?, present?: "clue:x"}]`. `present` consumes nothing; it checks the player holds the clue.
- `next: "end"` ends the dialog. Voice keys are `<dialogId>.<nodeId>`.
- Gates: `dialog.validate` (dangling `next`, unreachable nodes, unknown ids checked against the case, line length, voice keys) and `dialog.simulate` (every case clue revealable).

### 4.3 Districts — `game/data/districts/<district_id>.json` (`district/v1`, extends `level3d`, spec/03, 04, 08)
- `id`, `look` (look preset id + overrides, e.g. fog density 0.035 Soho / 0.05 river), `streets` (street graph), `lots[]`: `{lot, footprint, storeys, style: georgian_terrace|early_victorian_shop|warehouse|workhouse, seed}`, `lamps[]` (position, style, `shadow` flag; ≤ 12 shadowed), `fogVolumes[]` (shape, extents, density), `props[]` (catalogue id + transform), `clueSpots[]` (spot id → clue id), `spawns`, `nav` hints, `cameraBookmarks` (for `look.shots`).
- Gates: `district.validate`, `buildings.validate`. Slice: `soho.json`, `river.json`.

### 4.4 Looks — `game/data/look/<preset_id>.json` (`look/v1`, spec/04)
- Environment and post values that map 1:1 to Godot `Environment` / `CameraAttributes`: tonemap (AgX, exposure, white), volumetric fog (density, albedo `#6E7F86`, anisotropy, length, detail spread, temporal reprojection), glow (levels, intensity, strength, bloom, blend, HDR threshold/scale), SSAO/SSIL/SSR, SDFGI, ambient floor colour (`#1B2430`), colour LUT path, custom post (vignette, grain, chromatic softness), DOF per mode, palette, character shading parameters (ramp blend, rim, catchlight), Meshy look suffix.
- Slice preset: `victorian-gaslight.json` (comes with the genre overlay / factory style preset). Gate: `look.validate`.

### 4.5 Props — `game/assets/props/catalog.json` (`props/v1`, spec/08)
- `props[]`: `{id, class: hero|standard|clutter, district[], source: meshy|kit|cc0, method: text-to-3d|image-to-3d, concept, prompt, targetTris, texRes, realHeightM, collision: convex|box|trimesh|none, status: planned|generated|imported|rejected, notes?, provenance?}`.
- Budgets: hero ≤ 15k tris / 2K; standard ≤ 5k / 1K; clutter ≤ 1.5k / 512, instanced.
- Provenance on import: `{source: "meshy", taskId, plan, visibility, prompt, createdAt, licence}`; CC0 textures keep `sourceUrl`.
- Flow: `props.plan` → Meshy MCP (credit calls ask for approval) → `assets/_incoming/meshy/` → `props.ingest` (`meshy.mcp-intake` → `meshy.import`) → `status: imported`. Gate: `props.validate`.

### 4.6 Characters — `game/data/characters/<id>.json` (`character/v1`, schema `character.schema.json`)
Procedural recipe: `id`, `seed`, `body` (age, gender, height, build), `face` (targets, jitter, eye scale), `skin`, `hair`, `clothing[]` (garment ids from `garments/*.json` plus colour), `rig` (`kind`, fingers, spring chains), `budgets {tris, bones}`, and for hero characters a `hero` block, `colliders`, `sockets`, `animation`. Built by `tools/chars/build_character.py` (hero branch `hero_build.py`) into `game/assets/characters/<id>.glb` plus `<id>.build.json` (measured tris, bones, chains, shape keys). Same recipe and seed must give the same GLB hash (`tools/chars/check_determinism.sh`). Godot retargets via `game/data/characters/*.bonemap.tres` referenced in each `.glb.import`. Built: `crowd_man_01`, `clara_vane`.

### 4.7 Audio cues — `game/data/audio/cues.json` (`audio/v1`)
`style`, `loudness_lufs`, `cues[]`: `{id, role: theme|loop|…, mood, bpm, mode, duration_s, loop, stems[], instruments, brief}`. `tools/audio/make_flow_prompts.py` generates `art/audio/prompts/flow-cues.md` from it; `intake.py` and `score.py` produce game-ready OGG with a provenance record. No audio files exist yet.

### 4.8 Library — `assets/library/manifest.json` (`assets-library/v1`)
Generated by `tools/assets/build_library.py`; fields `id, type, path, status (concept|approved|built|planned), source, credits, review_score, git_tracked, sha256, size_bytes, notes`. References only; no binaries are copied. `--check` is the staleness gate.

## 5. Folder ownership (waves 1 and 2)

`owns` are disjoint. Read anything; write only what you own. Shared files (`events.gd`, `project.godot`, `defs.gd`) take additive edits only, as noted. Ask the integration owner (wave 3) for anything else.

| Task | Owns (write) |
|---|---|
| W0-A Meshy MCP | `tools/meshy-mcp.sh`, `tools/meshy/`, `.claude/settings.json`, `docs/MESHY-MCP.md` |
| W0-B scaffold (done) | `ARCHITECTURE.md`, `README.md`, `.gitignore`, `game/project.godot`, `game/autoload/*` (initial stubs) |
| W1-A buildings | `assets-src/buildings/`, `game/assets/buildings/`, `game/scripts/buildings/` |
| W1-B textures | `game/assets/textures/`, `assets-src/textures/` |
| W1-C dialog | `game/autoload/dialog_runner.gd`, `game/scripts/dialog/`, `game/scenes/ui/dialog*`, `game/tests/test_dialog*.gd` |
| W1-D mystery | `game/autoload/casebook.gd`, `game/scripts/investigation/`, `game/scenes/ui/casebook*`, `game/scenes/ui/deduction*`, `game/tests/test_casebook*.gd`, `game/tests/test_deduction*.gd` |
| W1-E props | `game/assets/props/catalog.json`, `game/assets/props/batch-*.json`, `game/tests/test_props*.gd` |
| W1-F look-dev | `game/autoload/look_manager.gd`, `game/vfx/`, `game/data/look/`, `game/tests/test_look*.gd` |
| W1-V visual exploration (fable) | `art/bible/look-bible.md`, `art/bible/districts/`, `art/prompts/look-*.json`, `art/reviews/` |
| W1-K character crafting (fable) | `art/bible/characters/`, `art/prompts/char-*.json` |
| W2-A0 / W2-A characters | `game/assets/characters/`, `game/scripts/characters/` (W2-A); concepts under `art/concepts/characters/` (W2-A0) |
| W2-B Soho | `game/data/districts/soho.json`, `game/scenes/districts/soho*`, `game/scripts/districts/` (shared with W2-C: W2-B owns the loader, W2-C adds only river files) |
| W2-C riverfront | `game/data/districts/river.json`, `game/scenes/districts/river*`, `game/vfx/thames_water.gdshader` (by agreement with W1-F) |
| W2-D props content | `game/assets/props/` except `catalog.json` schema changes; `art/prompts/prop-*.json` (fable) |
| W2-E case 1 data | `game/data/cases/`, `game/data/dialog/` |
| W2-F combat/chase | `game/scripts/combat/`, `game/scripts/chase/`, `game/scripts/ai3d/`, `game/data/combat/`, `game/tests/test_combat*.gd`, `game/tests/test_chase*.gd` |
| W2-G audio | `game/assets/audio/`, `game/scripts/audio/` |
| Player / camera / input (first wave 1 agent that needs it; assign one) | `game/scripts/player.gd`, `game/scripts/camera*`, `game/scripts/locomotion/`, `game/scenes/player.tscn`, `game/scenes/camera_rig.tscn`, the `[input]` section of `project.godot` |
| `game/autoload/game.gd`, `defs.gd`, `settings.gd` | wave 1 integration owner (one agent); others request changes |
| `art/**` | fable (art-director role) only; everyone else reads |
| `spec/**` | owner only; agents never write |

**As built (2026-12-06).** Waves 0 to 2 ran partly; work since then (phases P1a and P1b of `spec/16`) added owners that the wave table does not list:

| Area | Owns (write) | Status |
|---|---|---|
| Procedural characters | `tools/chars/`, `game/data/characters/`, `game/assets/characters/`, `game/scripts/characters/`, `game/scenes/characters/`, `game/tests/characters/` | built (crowd man, Clara) |
| Audio tooling | `tools/audio/`, `game/data/audio/`, `art/audio/prompts/` | scaffold; no audio files |
| Concept art tooling | `tools/art/`, `art/concepts/` | agy wrapper |
| Docs and brand | `docs/` (suite), `assets/brand/`, `tools/docs/` | this suite |
| Asset library | `assets/library/`, `tools/assets/` | generated; never hand-edit |
| Case 1 and dialogue data | `game/data/cases/`, `game/data/dialog/`, `game/tests/investigation/`, `game/tests/dialog/` | case done; 1 of 4 dialogues |
| Autoloads | `Casebook`, `DialogRunner`, `LookManager` now have working load and state code (no longer stubs); `game/autoload/game.gd`, `defs.gd`, `settings.gd` still owned by the integration owner | built |

Districts (`game/data/districts/`), props content, combat and chase content, and audio assets are still planned; their wave rows above remain the intended owners. The `art/**` rule changed: Fable is out of credits, so art direction runs on Sonnet (Opus only on request); see `spec/15`.

Input actions to add (spec/06): `interact` (E / pad A), `sprint` (Shift / L3), `light_attack` (LMB / X), `heavy_attack` (RMB / Y), `counter` (Space / B), `dodge` (Alt, C / RB), `casebook` (Tab / View), `deduction_board` (Q), `pause`. The template's shooter actions (`fire`, `aim`, `reload`, `weapon_*`, `shoulder_swap` on Q, `jump` on Space, `crouch` on C) conflict and are removed by the player/input owner.

## 6. Asset rules

- **Raw downloads go to `assets/_incoming/`** (repo root, git-ignored): Meshy downloads in `assets/_incoming/meshy/`, texture fetches in `assets/_incoming/textures/`. Download Meshy outputs the same day (Meshy deletes task outputs after about 3 days, *verify*).
- **Binaries live in the private asset library** (`library.*` in the factory, sha256-addressed). The game repo holds catalogues, manifests, `.import` settings and small placeholders, not large GLBs or texture sets.
- **Provenance is required** for every imported asset (Meshy: task id, plan, visibility, prompt, createdAt, licence; CC0: source URL and licence). Always pass `plan` to `meshy.import`. `library.license-audit` must be clean before any release.
- **Credits are money.** Every credit-spending Meshy tool is on the `ask` list in `.claude/settings.json`. Don't move tools from `ask` to `allow`. Batch runs need the owner to approve the `props.plan` estimate first. Fable explores with text and cheap `meshy_text_to_image` previews only.
- **Secrets.** The Meshy key lives outside the repo (`~/.meshy-api-key.env`, see spec/09). `*.env`, `.meshy*` and `meshy_output/` are git-ignored, and reading key files is denied. Never echo a key into logs, commits or prompts.
- **Originality.** No likeness to any TV show's characters, story or look (spec/02).
- Texture budgets: tiling 2K (hero ground 4K), props 1K–2K, VRAM-compressed on import. Normal maps are OpenGL convention.

## 7. Model routing (spec/15)

| Model | Tasks |
|---|---|
| **Fable 5.2** (`model: "fable"`, prompt starts with `[allow-expensive-model]`) | Look bible, mood frames, palette and lighting studies, district identity, character bibles, silhouettes, costumes, expression and gesture sheets, concept and Meshy prompt crafting (including the look suffix), hero-prop design, critique of concepts, Meshy outputs and screenshots. Outputs are files under `art/`; replies are short. |
| **Sonnet 5.5** | Capabilities, Godot scripts, shaders (implementing Fable's specs), integration, debugging, code review, planning and research agents. |
| **Haiku 5.5** | Meshy batch execution from an approved `props.plan`, file moves, lint and format fixes, intake runs. |
| **Opus 5.5** | Only architecture decisions or a high-risk security audit (e.g. the Meshy key wrapper before first real use). |

Divergent first: each Fable exploration produces at least 6 directions before narrowing to 2–3 for owner approval.

## 8. Verification gates (spec/13)

`tools/run_tests.sh` green; `mystery.validate` / `mystery.simulate --seeds 1,2,3`; `dialog.validate` / `dialog.simulate`; `district.validate`, `buildings.validate`; `props.validate`, `meshy.verify`, `textures.audit`; `library.license-audit`; `meshy.mcp-doctor` and a secret scan; bot completes Case 1 on 3 seeds; look-dev screenshot QA per district. Gates are never weakened to get green.


## Wave 1 integration notes (2026-12-05)
- Case data is `game/data/cases/case01_water_is_clean.json` (mystery/v1 maps, not the arrays described in section 4.1; the schema in game-factory `spec/v4/schemas/mystery-case.schema.json` wins).
- Dialog code lives in `game/scripts/dialog/`, tests in `game/tests/dialog/`; look tests are `game/tests/test_look.gd`. Subfolder suites are run by `tools/run_tests.sh`.
- ai3d/animgraph parity suites were removed (they need factory-only fixtures).
- W1-F shared-file changes applied 2026-12-06: `[shader_globals] wetness` in project.godot, `*.cube` in export include_filter, `lamp_shadows` (4/8/12/16) in Settings quality presets.
- Fable art tasks (look bible, character bibles) paused by a usage limit; resume after 1am ET.
