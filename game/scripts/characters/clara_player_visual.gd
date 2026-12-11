extends Node3D
## The player's visible Clara. Child of player.tscn's `Model` (which the controller turns to the facing yaw):
## spawns ClaraMeshy and drives her AnimationTree from the parent body's locomotion state and speed.
## The placeholder capsule stays if the model cannot be spawned.

const PLACEHOLDERS: PackedStringArray = ["Visual", "Nose"]
const ROLL_TAIL: float = 0.15  ## s of roll left after the dodge movement stops, to stand up
const RUNNING: float = 1.0  ## m/s: faster than this on touchdown she runs on instead of crouching
const AIR: PackedStringArray = ["jump", "fall"]
const FILL_LAYER: int = 1 << 10  ## render layer only Clara is on, for her own fill light

var clara: Node3D

var _body: Node
var _playback: AnimationNodeStateMachinePlayback
var _rolling: bool = false
var _airborne: bool = false
var _landing: bool = false


func _ready() -> void:
	_body = get_parent().get_parent()
	if not _body.is_node_ready():
		await _body.ready  # children are ready first; the controller builds its config in its own _ready
	clara = ClaraMeshy.spawn()
	if clara == null:
		push_error("clara_player_visual: cannot spawn Clara; keeping the placeholder")
		return
	add_child(clara)
	_add_fill()
	var tree: AnimationTree = clara.get_node("AnimationTree") as AnimationTree
	_playback = tree.get("parameters/playback") as AnimationNodeStateMachinePlayback
	# the clip is far longer than a dodge: retime it so the roll ends with the movement
	var roll: AnimationNodeAnimation = (tree.tree_root as AnimationNodeStateMachine).get_node("roll") as AnimationNodeAnimation
	roll.use_custom_timeline = true
	roll.stretch_time_scale = true
	roll.timeline_length = float((_body.call("get_config") as Dictionary)["dodge"]["duration"]) + ROLL_TAIL
	for n: String in PLACEHOLDERS:
		var p: Node3D = get_parent().get_node_or_null(n) as Node3D
		if p != null:
			p.visible = false


## Cool rim from above and behind her shoulder (the model faces +Z here), seen by no other mesh.
func _add_fill() -> void:
	for n: Node in clara.find_children("*", "VisualInstance3D", true, false):
		(n as VisualInstance3D).layers |= FILL_LAYER
	for spec: Array in [[Vector3(0.9, 2.3, -0.9), Color("#8FB4D8"), 1.4], [Vector3(-1.0, 1.7, -1.4), Color("#FFD2A0"), 0.5]]:
		var fill: OmniLight3D = OmniLight3D.new()
		fill.position = spec[0]
		fill.light_color = spec[1]
		fill.light_energy = spec[2]
		fill.omni_range = 3.5
		fill.light_cull_mask = FILL_LAYER
		fill.light_volumetric_fog_energy = 0.0
		add_child(fill)


func _physics_process(_delta: float) -> void:
	if clara == null:
		return
	var out: Dictionary = _body.get("output")
	if out.is_empty():
		return
	var tree: AnimationTree = clara.get_node("AnimationTree") as AnimationTree
	tree.set("parameters/locomotion/blend_position", float(out["speed"]))
	var state: String = String(out["locomotionState"])
	var running: bool = float(out["speed"]) > RUNNING
	var airborne: bool = AIR.has(state)
	if airborne != _airborne:
		_airborne = airborne
		if airborne:
			_playback.travel("jump_start" if state == "jump" else "jump")  # a walk off a ledge has no take-off
			_landing = false
		else:
			_landing = not running
			_playback.travel("jump_land" if _landing else "locomotion")
	elif _landing and running:
		_landing = false
		_playback.start("locomotion")  # travel() would wait for the landing to finish
	var rolling: bool = state == "dodge"
	if rolling != _rolling:
		_rolling = rolling
		if rolling:
			_playback.travel("roll")  # returns to locomotion by itself when the retimed clip ends
