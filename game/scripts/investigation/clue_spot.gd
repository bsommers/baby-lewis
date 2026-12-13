extends Area3D
## Clue spot: an examine prompt in the world (spec/06, ARCHITECTURE 3.5).
## The spot shimmers (focused) when the player is within `focus_radius` and looking at it, or within
## `keen_radius` with Keen Eye on. Pressing `interact` while focused examines it: every clue the spot
## holds is written to the Casebook (`Casebook.add_clue(id, "examine")`, which emits `clue_found`).
## Clues come from `clue_ids`, or, when empty, from the active case's `spots.<spot_id>.clues`.
## A spot whose case `requires` refs do not hold stays inert.

@export var spot_id: String = ""
@export var clue_ids: PackedStringArray = []
@export var prompt: String = ""
@export var focus_radius: float = 2.0
@export var keen_radius: float = 6.0
## cos of the max angle between the view direction and the spot (0.8 ≈ 37°).
@export var look_cos: float = 0.8
@export var keen_eye: bool = false
@export var player_group: StringName = &"player"

var focused: bool = false
var examined: bool = false


## Pure focus test (unit-tested): in range and looking at it, or within Keen Eye range.
static func is_focused_at(spot_pos: Vector3, viewer_pos: Vector3, viewer_forward: Vector3,
		radius: float, keen_r: float, keen: bool, cos_limit: float) -> bool:
	var to_spot: Vector3 = spot_pos - viewer_pos
	var d: float = to_spot.length()
	if keen and d <= keen_r:
		return true
	if d > radius:
		return false
	if d < 0.001:
		return true
	return viewer_forward.normalized().dot(to_spot / d) >= cos_limit


## Clue ids this spot gives, from the export or the active case.
func resolve_clues() -> PackedStringArray:
	if not clue_ids.is_empty():
		return clue_ids
	var spots: Dictionary = Casebook.case_data.get("spots", {})
	return PackedStringArray((spots.get(spot_id, {}) as Dictionary).get("clues", []))


func is_available() -> bool:
	var spot: Dictionary = (Casebook.case_data.get("spots", {}) as Dictionary).get(spot_id, {})
	for r: String in spot.get("requires", []):
		if not Casebook.check(r):
			return false
	return true


func prompt_text() -> String:
	if prompt != "":
		return prompt
	var spot: Dictionary = (Casebook.case_data.get("spots", {}) as Dictionary).get(spot_id, {})
	return String(spot.get("prompt", "Examine"))


## Writes this spot's clues to the Casebook. Returns the clues that were new.
func examine() -> PackedStringArray:
	var added: PackedStringArray = []
	if not is_available():
		return added
	for c: String in resolve_clues():
		if Casebook.add_clue(c, "examine"):
			added.append(c)
	var item: String = String((Casebook.case_data.get("spots", {}) as Dictionary).get(spot_id, {}).get("item", ""))
	if item != "" and not examined and Casebook.item_count(item) == 0:
		Casebook.add_item(item)
	examined = true
	return added


func set_focused(v: bool) -> void:
	if v == focused:
		return
	focused = v
	Events.clue_spot_focused.emit(spot_id, v)


func _physics_process(_delta: float) -> void:
	var cam: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	var players: Array[Node] = get_tree().get_nodes_in_group(player_group) if is_inside_tree() else []
	if cam == null or players.is_empty() or not (players[0] is Node3D):
		set_focused(false)
		return
	var p: Node3D = players[0]
	# Third person: range and facing are judged on the ground plane, or a spot at chest height is never
	# "looked at" from the player's feet.
	var flat: Vector3 = Vector3(1.0, 0.0, 1.0)
	set_focused(is_available() and is_focused_at(global_position * flat, p.global_position * flat,
		-cam.global_transform.basis.z * flat, focus_radius, keen_radius, keen_eye, look_cos))


func _unhandled_input(event: InputEvent) -> void:
	if focused and InputMap.has_action("interact") and event.is_action_pressed("interact"):
		examine()
		get_viewport().set_input_as_handled()
