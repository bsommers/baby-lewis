extends Node
## DialogRunner — runs `dialog/v1` JSON (data/dialog/*.dialog.json) against the Casebook
## (ARCHITECTURE.md section 3.5). Contract stub written in wave 0; full implementation: W1-C.
## UI and the camera director never read dialog JSON directly; they listen to Events.dialog_*.

const DIALOG_DIR: String = "res://data/dialog"

var dialog_id: String = ""
var dialog_data: Dictionary = {}
var node_id: String = ""


func is_running() -> bool:
	return dialog_id != ""


## Loads data/dialog/<id>.dialog.json, emits Events.dialog_started and the first line/choices.
func start(id: String, start_node: String = "") -> bool:
	var path: String = "%s/%s.dialog.json" % [DIALOG_DIR, id]
	if not FileAccess.file_exists(path):
		push_warning("DialogRunner: %s not found" % path)
		return false
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(parsed) != TYPE_DICTIONARY or parsed.get("schema", "") != "dialog/v1":
		push_warning("DialogRunner: %s is not dialog/v1" % path)
		return false
	dialog_id = id
	dialog_data = parsed
	node_id = start_node if start_node != "" else String(parsed.get("start", ""))
	Events.dialog_started.emit(dialog_id)
	push_warning("DialogRunner node traversal not implemented yet (W1-C)")
	return true


## Advance past the current line (follows `next`).
func advance() -> void:
	push_warning("DialogRunner.advance not implemented yet (W1-C)")


## Pick choice index i of the current choices node (only choices whose `if` passes are offered).
func choose(i: int) -> void:
	push_warning("DialogRunner.choose not implemented yet (W1-C)")


## Press the current statement (follows the node's `press`).
func press() -> bool:
	push_warning("DialogRunner.press not implemented yet (W1-C)")
	return false


## Present a clue against the current node; returns false if the player lacks it.
func present(clue_id: String) -> bool:
	push_warning("DialogRunner.present not implemented yet (W1-C)")
	return false


func stop() -> void:
	if dialog_id == "":
		return
	var id: String = dialog_id
	var last: String = node_id
	dialog_id = ""
	dialog_data = {}
	node_id = ""
	Events.dialog_ended.emit(id, last)


## Returns a random bark line for the given dialog and bark key ("" if none).
func bark(id: String, key: String = "idle") -> String:
	return ""
