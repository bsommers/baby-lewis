extends Node
## LookManager — applies `look/v1` presets (data/look/*.json) to the active WorldEnvironment,
## CameraAttributes and post stack (ARCHITECTURE.md section 3.6). Contract stub written in wave 0;
## full implementation: W1-F (look-dev). Quality scaling stays in Settings; LookManager sets the art values
## and then calls Settings.apply_to_environment() so quality presets can switch effects off.

const LOOK_DIR: String = "res://data/look"

var preset_id: String = ""
var preset: Dictionary = {}
## Global wetness 0..1 (spec/04 wetness system). Shaders read it as a global uniform.
var wetness: float = 0.0


func load_preset(id: String) -> bool:
	var path: String = "%s/%s.json" % [LOOK_DIR, id]
	if not FileAccess.file_exists(path):
		push_warning("LookManager: %s not found" % path)
		return false
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(parsed) != TYPE_DICTIONARY or parsed.get("schema", "") != "look/v1":
		push_warning("LookManager: %s is not look/v1" % path)
		return false
	preset_id = id
	preset = parsed
	return true


## Applies the loaded preset to `env` (and `attrs` when given). Implemented by W1-F.
func apply_to(env: Environment, attrs: CameraAttributes = null) -> void:
	push_warning("LookManager.apply_to not implemented yet (W1-F)")
	Events.look_applied.emit(preset_id)


## Per-district override (e.g. fog density 0.035 Soho / 0.05 river). Implemented by W1-F.
func set_district(district_id: String) -> void:
	pass


func set_wetness(v: float) -> void:
	wetness = clampf(v, 0.0, 1.0)
