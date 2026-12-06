extends Node
## Events — the cross-module signal bus (ARCHITECTURE section 4).
## Modules emit and connect here instead of holding references to each other.
## Signals marked "contract" are required by ARCHITECTURE.md; the rest are additive helpers.

# --- contract signals -------------------------------------------------------
signal player_hurt(dmg: int)
signal player_died
signal enemy_killed(kind: String, pos: Vector3)
signal pickup_taken(kind: String, amount: int)
signal weapon_changed(id: String)
signal ammo_changed(cur: int, reserve: int)
signal health_changed(hp: int, lives: int)
signal door_opened(id: String)
signal secret_found
signal level_completed(stats: Dictionary)
signal message(text: String)

# --- additive signals (game flow / settings / tooling) ----------------------
## Game state machine changed (`Game.State` values as ints).
signal state_changed(new_state: int, old_state: int)
## A level scene finished building and is in the tree.
signal level_loaded(id: String)
## Request to load a level (UI -> Game); Game handles it.
signal level_requested(id: String)
## Score changed (total).
signal score_changed(score: int)
## Player picked up a key ("gold" / "silver").
signal key_taken(color: String)
## Settings were changed and applied.
signal settings_changed
## Pause toggled.
signal paused_changed(is_paused: bool)
## Play a named sound effect (names from Defs.SFX) at a position (Vector3.INF = non-positional).
signal sfx(sound_name: String, pos: Vector3)
## Change music track (names from Defs.MUSIC; "" stops).
signal music(track: String)

# --- integration additions (integ-lead) -------------------------------------
## Hit feedback for the HUD: kill = the shot killed, head = headshot.
signal hit_marker(kill: bool, head: bool)
## Current weapon spread in radians (crosshair size).
signal crosshair_spread(radians: float)
## An enemy noticed the player / got hurt / a locked door was tried (audio + HUD).
signal enemy_alerted(kind: String, pos: Vector3)
signal enemy_hurt(kind: String, pos: Vector3)
signal door_locked(id: String)
## Loud noise at a position (radius in metres) so enemies can hear shots.
signal noise(pos: Vector3, radius: float)

# --- Fog & Gaslight contract (ARCHITECTURE.md section 3) --------------------
## Casebook: a clue was added (id from the case JSON, source = "examine" | "dialog" | "pickup").
signal clue_found(clue_id: String, source: String)
## Casebook: a fact became true (from a deduction, dialog effect or script).
signal fact_set(fact_id: String)
## Deduction board: a deduction was made (true) or a wrong link was tried (false).
signal deduction_attempted(deduction_id: String, ok: bool)
## Accusation resolved.
signal accusation_made(accusation_id: String, ok: bool)
## Composure changed (0..max). Replaces a fail state (spec/06).
signal composure_changed(value: int, max_value: int)
## Dialog lifecycle (DialogRunner emits these; UI and camera director listen).
signal dialog_started(dialog_id: String)
signal dialog_line(dialog_id: String, node_id: String, speaker: String, text: String, shot: String, anim: String)
signal dialog_choices(dialog_id: String, node_id: String, choices: Array)
signal dialog_ended(dialog_id: String, end_node: String)
## Mode changes: "explore" | "examine" | "dialog" | "deduction" | "brawl" | "chase" | "stealth".
signal mode_changed(new_mode: String, old_mode: String)
## Camera rig request: "explore" | "combat" | "chase" | "dialog" | "examine".
signal camera_rig_requested(rig: String)
## A clue spot is in range / was examined (clue_spot.gd).
signal clue_spot_focused(spot_id: String, focused: bool)
## Look preset applied (LookManager).
signal look_applied(preset_id: String)
## Chase / stealth outcomes.
signal chase_ended(chase_id: String, caught: bool)
signal suspicion_changed(value: float)
