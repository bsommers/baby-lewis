extends "res://tests/test_base.gd"
## Voice playback: DialogStage plays <dialog>.<node>.ogg with the line; a missing file is silent, not an error.

const STAGE: GDScript = preload("res://scripts/dialog/dialog_stage.gd")

var stage: Node
var started: Array = []
var missing: Array = []


func before_each() -> void:
	started = []
	missing = []
	stage = STAGE.new()
	stage.voice_started.connect(func(k: String) -> void: started.append(k))
	stage.voice_missing.connect(func(k: String) -> void: missing.append(k))
	tree.root.add_child(stage)


func after_each() -> void:
	stage.voice.stop()
	stage.voice.stream = null
	stage.free()
	await tree.create_timer(0.2).timeout  # let the audio server drop the playback before the runner quits


func _line(dialog_id: String, node_id: String) -> void:
	tree.root.get_node("Events").dialog_line.emit(dialog_id, node_id, "x", "x", "", "")


func test_missing_file_is_silent() -> void:
	_line("no_such_dialog", "n1")
	check(missing == ["no_such_dialog.n1"], "voice_missing emitted")
	check(started.is_empty() and not stage.voice.playing, "nothing plays")


func test_line_plays_its_file_and_stops() -> void:
	_line("steward_interview", "n1")
	check(started == ["steward_interview.n1"], "voice_started emitted (missing %s)" % [missing])
	check(stage.voice.stream != null and stage.voice.stream.get_length() > 1.0, "stream has audio")
	_line("no_such_dialog", "n1")
	check(not stage.voice.playing, "a line without a file cuts the previous voice")
	_line("steward_interview", "n1")
	tree.root.get_node("Events").dialog_ended.emit("steward_interview", "n1")
	check(not stage.voice.playing, "dialog end stops the voice")


## Every file in the voice folder belongs to a dialogue line and has a provenance record.
func test_voice_files_match_lines_and_provenance() -> void:
	var prov: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/audio/provenance.json"))
	var recorded: Dictionary = {}
	for r: Dictionary in prov["items"]:
		recorded[String(r["file"]).get_file().get_basename()] = r
	for f: String in DirAccess.get_files_at(STAGE.VOICE_DIR):
		if not f.ends_with(".ogg.import"):
			continue
		var key: String = f.trim_suffix(".ogg.import")
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/dialog/%s.dialog.json" % key.get_slice(".", 0)))
		check(d is Dictionary and d["nodes"].has(key.get_slice(".", 1)), "%s is a dialogue line" % key)
		check(recorded.has(key) and recorded[key]["ai_generated"] == true, "%s has provenance" % key)
