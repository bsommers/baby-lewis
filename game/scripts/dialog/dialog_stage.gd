extends Node
## Plays a dialogue's staging: the `anim` tag of each line on the speaking actor, and the line's voice file.
##
## Usage: add one DialogStage to the scene, then `register_actor("okafor", animation_player)` for every
## speaker that has a body (Clara's id in dialogues is "clara"). It listens to DialogRunner and Events.
## - Animation: tag -> clip through data/dialog/anim_map.json. One-shot clips fall back to the talk loop.
## - Voice: res://assets/audio/voice/<dialog>.<node>.ogg. A missing file is not an error (the line stays
##   subtitle-only); `voice_missing` is emitted so the build can count the gaps.

signal voice_started(key: String)
signal voice_missing(key: String)
signal clip_started(speaker: String, clip: String)

const MAP_PATH: String = "res://data/dialog/anim_map.json"
const VOICE_DIR: String = "res://assets/audio/voice"
const BLEND: float = 0.25

var map: Dictionary = {}
var actors: Dictionary = {}  # speaker id -> AnimationPlayer
var voice: AudioStreamPlayer
var _talking: Dictionary = {}  # speaker id -> true while a one-shot is playing


func _ready() -> void:
	map = load_map()
	voice = AudioStreamPlayer.new()
	voice.bus = &"Master"
	add_child(voice)
	DialogRunner.anim_requested.connect(_on_anim)
	Events.dialog_line.connect(_on_line)
	Events.dialog_ended.connect(_on_ended)


static func load_map() -> Dictionary:
	var p: Variant = JSON.parse_string(FileAccess.get_file_as_string(MAP_PATH))
	return p if p is Dictionary else {}


func register_actor(speaker_id: String, player: AnimationPlayer) -> void:
	actors[speaker_id] = player
	if not player.animation_finished.is_connected(_on_clip_finished.bind(speaker_id)):
		player.animation_finished.connect(_on_clip_finished.bind(speaker_id))


## The clip and loop flag for a tag (falls back to the map's default).
func resolve(tag: String) -> Dictionary:
	var tags: Dictionary = map.get("tags", {})
	return tags.get(tag, map.get("default", {"clip": "Idle_Talking", "loop": true}))


func voice_path(key: String) -> String:
	return "%s/%s.ogg" % [VOICE_DIR, key]


func _on_anim(_dialog_id: String, _node_id: String, speaker: String, tag: String) -> void:
	play_tag(speaker, tag)


func play_tag(speaker: String, tag: String) -> bool:
	var ap: AnimationPlayer = actors.get(speaker)
	if ap == null:
		return false
	var r: Dictionary = resolve(tag)
	var clip: String = String(r.get("clip", ""))
	if not ap.has_animation(clip):
		return false
	var anim: Animation = ap.get_animation(clip)
	anim.loop_mode = Animation.LOOP_LINEAR if bool(r.get("loop", true)) else Animation.LOOP_NONE
	_talking[speaker] = not bool(r.get("loop", true))
	ap.play(clip, BLEND)
	clip_started.emit(speaker, clip)
	return true


func _on_clip_finished(_clip: StringName, speaker: String) -> void:
	if not _talking.get(speaker, false):
		return
	_talking[speaker] = false
	var ap: AnimationPlayer = actors.get(speaker)
	var d: Dictionary = map.get("default", {})
	if ap != null and ap.has_animation(String(d.get("clip", ""))):
		ap.play(String(d["clip"]), BLEND)


func _on_line(dialog_id: String, node_id: String, _speaker: String, _text: String, _shot: String, _anim: String) -> void:
	var key: String = "%s.%s" % [dialog_id, node_id]
	var path: String = voice_path(key)
	if ResourceLoader.exists(path):
		voice.stream = load(path) as AudioStream
		voice.play()
		voice_started.emit(key)
	else:
		voice.stop()
		voice_missing.emit(key)


func _on_ended(_dialog_id: String, _last: String) -> void:
	voice.stop()
	var rest: String = String(map.get("rest", "Idle"))
	for sp: String in actors:
		var ap: AnimationPlayer = actors[sp]
		_talking[sp] = false
		if ap.has_animation(rest):
			ap.get_animation(rest).loop_mode = Animation.LOOP_LINEAR
			ap.play(rest, BLEND)
