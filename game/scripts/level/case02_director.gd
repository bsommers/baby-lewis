class_name Case02Director
extends Node
## Plays Case 2 end to end: loads the case, puts the player in a location scene (scenes/case02/<id>.tscn), travels
## between locations (room doors, street ends) behind the case file's gates, talks to NPC markers through
## DialogRunner, and runs the boiler pressure timer and the explosion once the player is inside the Works.
## The scenes stay passive; every cross-scene rule lives here.

signal location_changed(id: String)
signal travel_refused(id: String, reason: String)
signal exploded

const CASE_ID: String = "case02_chocolate_factory"
const SCENE_DIR: String = "res://scenes/case02"
const TALK_RANGE: float = 2.6
const VALVE_RANGE: float = 2.6
## Anyone below this has left the world by some hole, and is put back.
const FALL_LIMIT: float = -4.0
## Gauge dial max and burst pressure, so the needle sits in the red when the timer is.
const GAUGE_MAX: float = 80.0
## Street-end travel: location -> [{to, z}] (z along the street; a trigger spans the road).
const STREET_LINKS: Dictionary = {
	"palace_yard": [{"to": "works_gate", "z": -46.0, "label": "Hail a cab to Bermondsey"}],
	"works_gate": [{"to": "palace_yard", "z": 12.5, "label": "Back to Westminster"}, {"to": "boiling_house", "z": -46.0, "label": "Into the Works"}],
}
const VALVE_STAND: Vector3 = Vector3(1.5, 0.0, -1.0)

@export var player_path: NodePath = ^"../Player"
@export var world_path: NodePath = ^"World"
@export var start_location: String = ""
@export var autostart: bool = true

var location_id: String = ""
var scene: Node3D = null
var pressure: BoilerPressure = null
var beat: ExplosionBeat = null
var prompt_text: String = ""
var _player: Node3D = null
var _world: Node = null
var _case: Dictionary = {}


func _ready() -> void:
	_player = get_node_or_null(player_path) as Node3D
	_world = get_node_or_null(world_path)
	if _world == null:
		_world = self
	if _player != null:
		_player.add_to_group("player")
	if autostart:
		start()


func start() -> bool:
	if not Casebook.load_case(CASE_ID):
		push_error("Case02Director: cannot load %s" % CASE_ID)
		return false
	_case = Casebook.case_data
	var first: String = start_location
	if first == "":
		first = String(_case.get("start", "palace_yard"))
	return go(first, true)


func is_gated(id: String) -> PackedStringArray:
	var missing: PackedStringArray = []
	for cond: String in ((_case.get("gates", {}) as Dictionary).get("locations", {}) as Dictionary).get(id, []):
		if not Casebook.check(cond):
			missing.append(cond)
	return missing


## Travels to a location. Returns false (and says why) when a gate is shut or the scene is missing.
func go(id: String, force: bool = false) -> bool:
	var path: String = "%s/%s.tscn" % [SCENE_DIR, id]
	if not ResourceLoader.exists(path):
		travel_refused.emit(id, "no such place")
		return false
	if not force:
		var missing: PackedStringArray = is_gated(id)
		if not missing.is_empty():
			var why: String = "You are not ready to go there yet."
			travel_refused.emit(id, why)
			Events.message.emit(why)
			return false
	_free_scene()
	scene = (load(path) as PackedScene).instantiate() as Node3D
	_world.add_child(scene)
	location_id = id
	var level: Node = scene.get_node_or_null("Level")
	if level != null and level.has_signal("exit_requested"):
		level.connect("exit_requested", _on_exit)
	_add_street_links(level)
	if _player != null:
		_player.global_position = scene.call("spawn_position") + Vector3(0, 0.1, 0)
		if "velocity" in _player:
			_player.set("velocity", Vector3.ZERO)
	if id == "boiling_house" or id == "boiler_house":
		_ensure_timer()
	location_changed.emit(id)
	return true


func _free_scene() -> void:
	if scene != null and is_instance_valid(scene):
		scene.get_parent().remove_child(scene)
		scene.queue_free()
	scene = null


func _on_exit(exit_id: String) -> void:
	go(exit_id)


func _add_street_links(level: Node) -> void:
	for link: Dictionary in STREET_LINKS.get(location_id, []):
		var half: float = 3.0
		if level != null and "data" in level:
			half = float((level.get("data") as Dictionary).get("road_half_width", 3.0))
		var area: Area3D = Area3D.new()
		area.name = "Travel_" + String(link["to"])
		area.position = Vector3(0, 1.0, float(link["z"]))
		area.set_meta("to", String(link["to"]))
		area.set_meta("label", String(link["label"]))
		area.add_to_group("travel")
		var cs: CollisionShape3D = CollisionShape3D.new()
		var box: BoxShape3D = BoxShape3D.new()
		box.size = Vector3(half * 2.0, 3.0, 1.5)
		cs.shape = box
		area.add_child(cs)
		area.body_entered.connect(_on_travel_body.bind(String(link["to"])))
		scene.add_child(area)
		_add_street_sign(link, half)


## A signboard on two posts across the road at the street end, lit by a lantern, so the way on can be seen from afar.
## Its text faces whoever walks toward it: the road runs along -Z, so ends at the far (negative) end face +Z.
func _add_street_sign(link: Dictionary, half: float) -> void:
	var z: float = float(link["z"])
	var yaw: float = 0.0 if z < 0.0 else PI
	var back: float = 1.0 if z < 0.0 else -1.0
	var sign_root: Node3D = Node3D.new()
	sign_root.name = "Sign_" + String(link["to"])
	sign_root.position = Vector3(0, 0, z + back * 2.0)
	scene.add_child(sign_root)
	var wood: StandardMaterial3D = StandardMaterial3D.new()
	wood.albedo_color = Color(0.13, 0.09, 0.06)
	wood.roughness = 0.85
	for sx: float in [-1.0, 1.0]:
		_sign_box(sign_root, Vector3(sx * (half - 0.15), 1.7, 0), Vector3(0.14, 3.4, 0.14), wood)
	_sign_box(sign_root, Vector3(0, 3.1, 0), Vector3(half * 2.0 - 0.3, 0.7, 0.1), wood)
	var text: Label3D = Label3D.new()
	text.text = String(link["label"]).to_upper()
	text.font_size = 64
	text.outline_size = 0
	text.pixel_size = 0.0075
	text.modulate = Color(0.95, 0.88, 0.68)
	text.shaded = false
	text.position = Vector3(0, 3.1, 0.07)
	sign_root.add_child(text)
	sign_root.rotation.y = yaw
	var lamp: OmniLight3D = OmniLight3D.new()
	lamp.position = Vector3(0, 2.6, 0.6)
	lamp.light_color = Color("#FFC98A")
	lamp.light_energy = 2.0
	lamp.omni_range = 6.0
	sign_root.add_child(lamp)


func _sign_box(parent: Node3D, at: Vector3, size: Vector3, mat: Material) -> void:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = at
	parent.add_child(mi)


func _on_travel_body(body: Node3D, to: String) -> void:
	var chase: CraleChase = get_node_or_null(^"../Chase") as CraleChase
	if body is CharacterBody3D and not (chase != null and chase.running()):
		go.call_deferred(to)


# ---------- talking ----------
func npc_gate_missing(npc_id: String) -> PackedStringArray:
	var missing: PackedStringArray = []
	for cond: String in ((_case.get("gates", {}) as Dictionary).get("npcs", {}) as Dictionary).get(npc_id, []):
		if not Casebook.check(cond):
			missing.append(cond)
	return missing


func nearest_npc() -> Node3D:
	if scene == null or _player == null:
		return null
	var best: Node3D = null
	var best_d: float = TALK_RANGE
	for n: Node in get_tree().get_nodes_in_group("npc"):
		if n is Node3D and scene.is_ancestor_of(n):
			var d: float = (n as Node3D).global_position.distance_to(_player.global_position)
			if d <= best_d:
				best_d = d
				best = n as Node3D
	return best


func talk() -> bool:
	if DialogRunner.is_running():
		return false
	var npc: Node3D = nearest_npc()
	if npc == null:
		return false
	var missing: PackedStringArray = npc_gate_missing(String(npc.name))
	if not missing.is_empty():
		var accuse_first: bool = missing == PackedStringArray(["flag:case_solved"])
		Events.message.emit("Be sure of your charge first: accuse him in your casebook (J)." if accuse_first \
				else "They will not talk to you yet.")
		return false
	return DialogRunner.start(String(npc.get_meta("dialog", "")))


# ---------- clues ----------
## The nearest clue spot the player is looking at, or null.
func focused_spot() -> Node3D:
	if scene == null or _player == null:
		return null
	var best: Node3D = null
	var best_d: float = INF
	for n: Node in scene.get_children():
		if n is Area3D and n.has_method("examine") and bool(n.get("focused")):
			var d: float = (n as Node3D).global_position.distance_to(_player.global_position)
			if d < best_d:
				best_d = d
				best = n as Node3D
	return best


func examine(spot: Node3D) -> void:
	var item: String = String(((_case.get("spots", {}) as Dictionary).get(String(spot.name), {}) as Dictionary).get("item", ""))
	var had: int = Casebook.item_count(item) if item != "" else 0
	var added: PackedStringArray = spot.call("examine")
	var lines: PackedStringArray = []
	if item != "" and Casebook.item_count(item) > had:
		lines.append("Taken: %s." % String(((_case.get("items", {}) as Dictionary).get(item, {}) as Dictionary).get("name", item)))
	for id: String in added:
		var clue: Dictionary = (_case.get("clues", {}) as Dictionary).get(id, {})
		lines.append("%s. %s" % [String(clue.get("name", id)), String(clue.get("text", ""))])
	if lines.is_empty():
		lines.append("Nothing more to learn here.")
	Events.message.emit("\n".join(lines))


## What E does here: an unread clue first, then a person, then re-reading, then the valve.
func interact() -> bool:
	if DialogRunner.is_running():
		return false
	var spot: Node3D = focused_spot()
	if spot != null and not bool(spot.get("examined")):
		examine(spot)
		return true
	if talk():
		return true
	if spot != null:
		examine(spot)
		return true
	return try_free_valve()


# ---------- the boiler ----------
func _ensure_timer() -> void:
	if pressure != null:
		return
	pressure = BoilerPressure.new()
	pressure.name = "BoilerPressure"
	pressure.add_to_group("boiler")
	add_child(pressure)
	beat = ExplosionBeat.new()
	beat.name = "ExplosionBeat"
	add_child(beat)
	pressure.burst.connect(_on_burst)
	pressure.warning.connect(func(s: float) -> void: Events.message.emit("The boiler is groaning. %d seconds." % int(s)))
	pressure.valve_freed.connect(func() -> void: Events.message.emit("The wedge is out. The valve screams and the needle falls."))
	beat.finished.connect(func() -> void: exploded.emit())


func _on_burst() -> void:
	Casebook.flags["exploded"] = true
	Events.message.emit("The boiler bursts.")
	beat.trigger()


## Frees the wedged valve when the player knows about it and stands at it.
func try_free_valve() -> bool:
	if location_id != "boiler_house" or pressure == null or pressure.freed or pressure.has_burst:
		return false
	if not Casebook.has_clue("wedged_valve"):
		Events.message.emit("Nothing here tells you what is wrong with the valve.")
		return false
	if _player == null or _player.global_position.distance_to(scene.to_global(VALVE_STAND)) > VALVE_RANGE:
		return false
	Casebook.set_fact("valve_freed")
	return true


func _physics_process(_delta: float) -> void:
	if scene != null and _player != null and _player.global_position.y < FALL_LIMIT:
		_player.global_position = scene.call("spawn_position") + Vector3(0, 0.1, 0)
		if "velocity" in _player:
			_player.set("velocity", Vector3.ZERO)


func _process(_delta: float) -> void:
	if location_id == "boiler_house" and pressure != null and scene != null:
		var level: Node = scene.get_node_or_null("Level")
		if level != null and level.has_method("set_gauge_pressure"):
			level.call("set_gauge_pressure", pressure.pressure / pressure.burst_pressure * GAUGE_MAX)
	prompt_text = _prompt()


func _prompt() -> String:
	if scene == null or _player == null or DialogRunner.is_running():
		return ""
	var spot: Node3D = focused_spot()
	var npc: Node3D = nearest_npc()
	if spot != null and (npc == null or not bool(spot.get("examined"))):
		return "[E] %s" % String(spot.call("prompt_text"))
	if npc != null:
		return "[E] Speak to %s" % String(npc.name).capitalize()
	if location_id == "boiler_house" and pressure != null and not pressure.freed and not pressure.has_burst \
			and Casebook.has_clue("wedged_valve") \
			and _player.global_position.distance_to(scene.to_global(VALVE_STAND)) <= VALVE_RANGE:
		return "[E] Knock out the wedge"
	return ""


func _unhandled_input(event: InputEvent) -> void:
	if InputMap.has_action("interact") and event.is_action_pressed("interact"):
		if interact():
			get_viewport().set_input_as_handled()
