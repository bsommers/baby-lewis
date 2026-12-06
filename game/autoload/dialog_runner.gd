extends Node
## DialogRunner — runs `dialog/v1` JSON (data/dialog/*.dialog.json) against the Casebook
## (ARCHITECTURE.md section 3.6, spec/07). Same rules as the factory's `dialog.simulate`:
## - line node: a false `if` skips it (no reveals/effects) and follows `next`; otherwise `reveals` go to
##   Casebook.add_clue(id, "dialog"), `effects` to Casebook.apply_effect, then Events.dialog_line.
## - choice node: choices whose `if` passes (and whose `present` clue is held) are offered through
##   Events.dialog_choices; choose(i) applies the choice's effects and follows its `next`.
## - press() follows the line's `press`; present(clue) follows the line's `present` map or picks the
##   offered choice that presents that clue. `next: "end"` ends the dialog (Events.dialog_ended).
## UI and the camera director never read dialog JSON; they listen to Events.dialog_* and the hint signals below.

## Director hints, emitted with each line when the node sets them (also carried by Events.dialog_line).
signal shot_requested(dialog_id: String, node_id: String, shot: String, speaker: String)
signal anim_requested(dialog_id: String, node_id: String, speaker: String, anim: String)
## A bark line was picked (world UI shows it over the NPC).
signal bark_said(dialog_id: String, key: String, text: String)

const DIALOG_DIR: String = "res://data/dialog"
const END: String = "end"
const MAX_SKIPS: int = 256

var dialog_id: String = ""
var dialog_data: Dictionary = {}
var node_id: String = ""
## Choices offered at the current choice node: [{index (in the JSON), text, present}]. choose(i) takes a position in this list.
var offered: Array = []
## Seedable RNG for barks (tests set a seed).
var bark_rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _cache: Dictionary = {}  # dialog id -> parsed JSON


func is_running() -> bool:
	return dialog_id != ""


## True when the current node waits for choose()/present() rather than advance().
func is_choosing() -> bool:
	return is_running() and _node().has("choices")


## True when the current line can be pressed.
func can_press() -> bool:
	return is_running() and String(_node().get("press", "")) != ""


## Clue refs ("clue:x") the current node accepts in present(); only those the player holds count when presenting.
func presentable() -> PackedStringArray:
	var out: PackedStringArray = []
	if not is_running():
		return out
	var n: Dictionary = _node()
	if n.get("present") is Dictionary:
		for k: String in n["present"].keys():
			out.append(k)
	for c: Dictionary in offered:
		if String(c.get("present", "")) != "":
			out.append(String(c["present"]))
	return out


## Loads data/dialog/<id>.dialog.json (null if missing or not dialog/v1). Cached.
func load_dialog(id: String) -> Variant:
	if _cache.has(id):
		return _cache[id]
	var path: String = "%s/%s.dialog.json" % [DIALOG_DIR, id]
	if not FileAccess.file_exists(path):
		push_warning("DialogRunner: %s not found" % path)
		return null
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(parsed) != TYPE_DICTIONARY or parsed.get("schema", "") != "dialog/v1":
		push_warning("DialogRunner: %s is not dialog/v1" % path)
		return null
	_cache[id] = parsed
	return parsed


## Loads data/dialog/<id>.dialog.json, emits Events.dialog_started and the first line/choices.
func start(id: String, start_node: String = "") -> bool:
	var d: Variant = load_dialog(id)
	if d == null:
		return false
	return start_data(d, start_node)


## Starts an already-parsed dialog/v1 Dictionary (tests, tools, generated dialogs).
func start_data(data: Dictionary, start_node: String = "") -> bool:
	if data.get("schema", "") != "dialog/v1" or not data.get("nodes") is Dictionary:
		push_warning("DialogRunner: not a dialog/v1 dictionary")
		return false
	if is_running():
		stop()
	dialog_id = String(data.get("id", ""))
	if dialog_id == "":
		push_warning("DialogRunner: dialog has no id")
		return false
	dialog_data = data
	node_id = ""
	offered = []
	Events.dialog_started.emit(dialog_id)
	_enter(start_node if start_node != "" else String(data.get("start", "")))
	return true


## Advance past the current line (follows `next`). Ignored while choosing.
func advance() -> void:
	if not is_running() or is_choosing():
		return
	_enter(String(_node().get("next", "")))


## Pick position i of the offered choices (Events.dialog_choices order).
func choose(i: int) -> void:
	if not is_choosing() or i < 0 or i >= offered.size():
		push_warning("DialogRunner.choose(%d): no such offered choice" % i)
		return
	var c: Dictionary = (_node()["choices"] as Array)[int(offered[i]["index"])]
	_apply_effects(c.get("effects", []))
	_enter(String(c.get("next", "")))


## Press the current statement (follows the node's `press`).
func press() -> bool:
	if not can_press():
		return false
	_enter(String(_node()["press"]))
	return true


## Present a clue ("x" or "clue:x") against the current node; false if the player lacks it or nothing reacts.
func present(clue_id: String) -> bool:
	if not is_running():
		return false
	var id: String = clue_id.trim_prefix("clue:")
	var ref: String = "clue:" + id
	if not Casebook.has_clue(id):
		return false
	var n: Dictionary = _node()
	if n.get("present") is Dictionary and (n["present"] as Dictionary).has(ref):
		_enter(String(n["present"][ref]))
		return true
	for i: int in offered.size():
		if String(offered[i].get("present", "")) == ref:
			choose(i)
			return true
	return false


func stop() -> void:
	if dialog_id == "":
		return
	var id: String = dialog_id
	var last: String = node_id
	dialog_id = ""
	dialog_data = {}
	node_id = ""
	offered = []
	Events.dialog_ended.emit(id, last)


## Returns a random bark line for the given dialog and bark key ("" if none) and emits bark_said.
func bark(id: String, key: String = "idle") -> String:
	var d: Variant = dialog_data if id == dialog_id and is_running() else load_dialog(id)
	if d == null:
		return ""
	var lines: Variant = (d as Dictionary).get("barks", {}).get(key, [])
	if not lines is Array or (lines as Array).is_empty():
		return ""
	var text: String = String(lines[bark_rng.randi_range(0, lines.size() - 1)])
	bark_said.emit(id, key, text)
	return text


## Voice / localisation key of the current line: <dialogId>.<nodeId>.
func voice_key() -> String:
	return "%s.%s" % [dialog_id, node_id] if is_running() else ""


# --------------------------------------------------------------------------- internals
func _node() -> Dictionary:
	var nodes: Dictionary = dialog_data.get("nodes", {})
	var n: Variant = nodes.get(node_id, {})
	return n if n is Dictionary else {}


func _enter(nid: String) -> void:
	var nodes: Dictionary = dialog_data.get("nodes", {})
	for _i: int in MAX_SKIPS:
		if not is_running():
			return
		if nid == END or nid == "":
			if nid == "":
				push_warning("DialogRunner: %s.%s has no next" % [dialog_id, node_id])
			stop()
			return
		if not nodes.has(nid) or not nodes[nid] is Dictionary:
			push_warning("DialogRunner: %s has no node %s" % [dialog_id, nid])
			stop()
			return
		var n: Dictionary = nodes[nid]
		# A line whose `if` fails is skipped entirely.
		if n.has("text") and String(n.get("if", "")) != "" and not Casebook.check(String(n["if"])):
			nid = String(n.get("next", ""))
			continue
		node_id = nid
		offered = []
		for r: Variant in n.get("reveals", []):
			Casebook.add_clue(String(r).trim_prefix("clue:"), "dialog")
		_apply_effects(n.get("effects", []))
		if n.has("text"):
			_emit_line(n)
			if not is_running() or node_id != nid:
				return  # a listener already advanced or stopped the dialog
		if n.has("choices"):
			var choices: Array = n["choices"]
			for k: int in choices.size():
				var c: Dictionary = choices[k]
				var pres: String = String(c.get("present", ""))
				if Casebook.check(String(c.get("if", ""))) and (pres == "" or Casebook.has_clue(pres.trim_prefix("clue:"))):
					offered.append({"index": k, "text": String(c.get("text", "")), "present": pres})
			if offered.is_empty():
				push_warning("DialogRunner: %s.%s offers no choice (dead end)" % [dialog_id, nid])
				stop()
				return
			Events.dialog_choices.emit(dialog_id, node_id, offered.duplicate(true))
		return
	push_warning("DialogRunner: %s skipped more than %d lines" % [dialog_id, MAX_SKIPS])
	stop()


func _emit_line(n: Dictionary) -> void:
	var sp_id: String = String(n.get("speaker", ""))
	var speakers: Dictionary = dialog_data.get("speakers", {})
	var speaker: String = String(speakers.get(sp_id, {}).get("name", sp_id)) if sp_id != "" else ""
	var shot: String = String(n.get("shot", ""))
	var anim: String = String(n.get("anim", ""))
	var id: String = dialog_id
	var nid: String = node_id
	if shot != "":
		shot_requested.emit(id, nid, shot, sp_id)
	if anim != "":
		anim_requested.emit(id, nid, sp_id, anim)
	Events.dialog_line.emit(id, nid, speaker, String(n["text"]), shot, anim)


## Effects use the Casebook grammar; a '+' before the id ("fact:+x", "composure:+1") is accepted and dropped.
func _apply_effects(effects: Variant) -> void:
	if not effects is Array:
		return
	for e: Variant in effects:
		var s: String = String(e)
		var kind: String = s.get_slice(":", 0)
		var rest: String = s.substr(kind.length() + 1)
		Casebook.apply_effect(kind + ":" + rest.trim_prefix("+"))
