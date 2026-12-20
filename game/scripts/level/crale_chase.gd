class_name CraleChase
extends Node
## Case 2's last act. Crale stands in the boiler house until the confrontation makes him run. He bolts out of the
## yard door and down the Works street; his progress is a clock that runs wherever Clara is, so time spent at the
## valve first is head start for him. The case ends when both he and the boiler are settled.

signal chase_started(first: String)
signal chase_over(caught: bool)
signal case_ended(caught: bool, saved: bool)

const DIALOG: String = "crale_confrontation"
const BODY_GLB: String = "res://assets/characters/mr_crale.glb"
## The Works street: Clara comes out of the works at CLARA_Z; he sets off from START_Z for the gate at END_Z.
const CLARA_Z: float = -42.0
const START_Z: float = -36.0
const END_Z: float = 12.0
## His speed in m/s (she runs at 5.2 and sprints at 8).
const SPEED: float = 4.0
const CATCH_RANGE: float = 1.4
## Seconds left on the boiler once the choice is made. Going after him first means coming back for the valve.
const BOILER_CHASE_FIRST: float = 45.0
const BOILER_VALVE_FIRST: float = 30.0

@export var director_path: NodePath = ^"../Director"

var started: bool = false
var over: bool = false
var caught: bool = false
var ended: bool = false
## "crale" or "valve": what the player chose to deal with first.
var first: String = ""
var elapsed: float = 0.0
## How far down the street he is, which carts and stalls slow (elapsed alone no longer says).
var _z: float = START_Z
var _shortcut_used: bool = false
var body: Node3D = null
var _director: Case02Director = null


func _ready() -> void:
	_director = get_node(director_path) as Case02Director
	_director.location_changed.connect(_on_location)
	Events.dialog_ended.connect(_on_dialog_ended)
	if _director.location_id != "":
		_on_location(_director.location_id)
	# Dev shortcut: `-- --chase` starts the run on the Works street, to look at the course.
	if "--chase" in OS.get_cmdline_user_args():
		_dev_chase.call_deferred()


func _dev_chase() -> void:
	begin("crale")
	_director.go("works_gate", true)


func running() -> bool:
	return started and not over


## Where he is along the Works street.
func street_z() -> float:
	return minf(_z, END_Z)


## The line the HUD shows while there is something left to do.
func objective() -> String:
	if not started or ended:
		return ""
	var parts: PackedStringArray = []
	if not over:
		if _director.location_id == "works_gate" and body != null:
			var gap: float = body.global_position.distance_to((_director.get("_player") as Node3D).global_position)
			parts.append("Catch Crale (%d m)" % int(gap))
		else:
			parts.append("Crale is getting away down the yard")
	if _boiler_state() == "":
		parts.append("Knock the wedge out of the valve")
	return "\n".join(parts)


func _on_dialog_ended(dialog_id: String, _end_node: String) -> void:
	if dialog_id != DIALOG or started or not bool(Casebook.flags.get("crale_runs", false)):
		return
	begin("valve" if bool(Casebook.flags.get("chase_valve_first", false)) else "crale")


func begin(choice: String) -> void:
	if started:
		return
	started = true
	first = choice
	elapsed = 0.0
	_z = START_Z
	# He has confessed, and told her about the valve. The case was solved by her accusation, which came first.
	Casebook.add_clue("wedged_valve", "dialog")
	var boiler: BoilerPressure = _director.pressure
	if boiler != null:
		boiler.set_seconds_left(BOILER_VALVE_FIRST if choice == "valve" else BOILER_CHASE_FIRST)
	var marker: Node3D = _marker()
	if marker != null:
		marker.remove_from_group("npc")
	Events.message.emit("The gauge first. Hale goes after Crale, and is losing ground." if choice == "valve" \
			else "He is out by the yard door. Catch him! Hale has the gauge, but not for long.")
	chase_started.emit(choice)


func _physics_process(delta: float) -> void:
	step(delta)


func step(delta: float) -> void:
	if not started or ended:
		return
	if not over:
		elapsed += delta
		_z += SPEED * ChaseCourse.slow_at(_z) * delta
		_move_body(delta)
	if over:
		_check_end()


func _move_body(delta: float) -> void:
	var player: Node3D = _director.get("_player") as Node3D
	if _director.location_id == "works_gate" and body != null:
		body.position = Vector3(ChaseCourse.lane_x(street_z()), 0, street_z())
		var flat: Vector3 = player.global_position - body.global_position
		if Vector2(flat.x, flat.z).length() <= CATCH_RANGE:
			_finish(true)
			return
	elif _director.location_id == "boiler_house" and body != null:
		var door: Node3D = _director.scene.get_node_or_null("Level/Exit_works_gate") as Node3D
		if door != null:
			var to: Vector3 = Vector3(door.position.x, 0.0, door.position.z) - body.position
			body.rotation.y = atan2(to.x, to.z)
			body.position = body.position.move_toward(body.position + to, SPEED * delta)
			if to.length() < 0.4:
				_drop_body()
	if street_z() >= END_Z:
		_finish(false)


## Over the wall at the end of the court and out of the lane ahead of him, if she is quick enough.
func _try_shortcut(player: Node3D) -> void:
	if _shortcut_used or not ChaseCourse.at_court_end(player.global_position):
		return
	_shortcut_used = true
	if ChaseCourse.COURT_COME_OUT.z <= street_z() + 2.0:
		Events.message.emit("Over the wall and out of the lane, but he is already past.")
		return
	player.global_position = ChaseCourse.COURT_COME_OUT
	Events.message.emit("Through the court and over the wall: you come out ahead of him!")


func _finish(did_catch: bool) -> void:
	over = true
	caught = did_catch
	if body != null:
		if caught:
			_play("Idle")
		else:
			_drop_body()
	Events.message.emit("You have him by the collar. Hale's constables are not far behind." if caught \
			else "Crale is through the gate and into a cab.")
	Events.chase_ended.emit("crale", caught)
	chase_over.emit(caught)


## "saved", "lost", or "" while the boiler is still in play (the blast is allowed to finish first).
func _boiler_state() -> String:
	if Casebook.has_fact("valve_freed"):
		return "saved"
	if bool(Casebook.flags.get("exploded", false)) \
			and (_director.beat == null or _director.beat.state == ExplosionBeat.State.DONE):
		return "lost"
	return ""


func _check_end() -> void:
	var boiler: String = _boiler_state()
	if boiler == "":
		return
	ended = true
	Casebook.flags["case_ended"] = true
	case_ended.emit(caught, boiler == "saved")


func _marker() -> Node3D:
	if _director.scene == null or _director.location_id != "boiler_house":
		return null
	return _director.scene.get_node_or_null("crale") as Node3D


## Every visit builds the scene afresh, so he is put back wherever the story has him.
func _on_location(id: String) -> void:
	body = null
	if id == "boiler_house" and not started:
		_spawn_body((_marker() as Node3D).position, "Idle")
		body.rotation.y = -PI * 0.5
		return
	if id == "boiler_house" and _marker() != null:
		_marker().remove_from_group("npc")
	if not running():
		return
	if id == "works_gate":
		var player: CharacterBody3D = _director.get("_player") as CharacterBody3D
		player.global_position = Vector3(0, 0.1, CLARA_Z)
		var rig: Node = player.get_node_or_null(player.get("camera_rig_path"))
		if rig != null and rig.get("core") != null:
			rig.get("core").set("yaw", PI)
		ChaseCourse.build(_director.scene)
		_spawn_body(Vector3(0, 0, street_z()), "Sprint")


func _spawn_body(at: Vector3, clip: String) -> void:
	body = CharacterLoader.spawn(BODY_GLB)
	if body == null:
		push_error("CraleChase: cannot spawn Crale")
		return
	body.name = "CraleBody"
	body.position = at
	_director.scene.add_child(body)
	_dress()
	_play(clip)


## The street is dark: give him a light at his back to chase.
func _dress() -> void:
	var rim: OmniLight3D = OmniLight3D.new()
	rim.position = Vector3(0.3, 2.1, -0.8)
	rim.light_color = Color("#FFC98A")
	rim.light_energy = 3.0
	rim.omni_range = 3.5
	body.add_child(rim)


func _play(clip: String) -> void:
	var ap: AnimationPlayer = body.get_node("AnimationPlayer") as AnimationPlayer
	ap.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	ap.play(clip)


func _drop_body() -> void:
	body.queue_free()
	body = null
