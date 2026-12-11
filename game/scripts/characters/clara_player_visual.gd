extends Node3D
## The player's visible Clara. Child of player.tscn's `Model` (which the controller turns to the facing yaw):
## spawns ClaraMeshy and drives her AnimationTree from the parent body's locomotion state and speed.
## The placeholder capsule stays if the model cannot be spawned.

const PLACEHOLDERS: PackedStringArray = ["Visual", "Nose"]
const ROLL_TAIL: float = 0.15  ## s of roll left after the dodge movement stops, to stand up

var clara: Node3D

var _body: Node
var _playback: AnimationNodeStateMachinePlayback
var _rolling: bool = false


func _ready() -> void:
	_body = get_parent().get_parent()
	if not _body.is_node_ready():
		await _body.ready  # children are ready first; the controller builds its config in its own _ready
	clara = ClaraMeshy.spawn()
	if clara == null:
		push_error("clara_player_visual: cannot spawn Clara; keeping the placeholder")
		return
	add_child(clara)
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


func _physics_process(_delta: float) -> void:
	if clara == null:
		return
	var out: Dictionary = _body.get("output")
	if out.is_empty():
		return
	var tree: AnimationTree = clara.get_node("AnimationTree") as AnimationTree
	tree.set("parameters/locomotion/blend_position", float(out["speed"]))
	var rolling: bool = String(out["locomotionState"]) == "dodge"
	if rolling != _rolling:
		_rolling = rolling
		if rolling:
			_playback.travel("roll")  # returns to locomotion by itself when the retimed clip ends
