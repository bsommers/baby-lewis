extends Node3D
## Builds one interior from a `room/v1` JSON (data/rooms/): walls with door openings, floor, ceiling, windows,
## gas jets, props (vats, boiler, gauge, valve, pipes ...) and steam banks, with solid collision for everything the
## player can walk into. Deterministic for a given file.
## The room is centred on x/z = 0, floor top at y = 0. Walls are named by the side of the room they stand on:
## "north" = -Z, "south" = +Z, "west" = -X, "east" = +X. A door's `pos` is the world x (north/south) or z (west/east).
## A wall is built in its own frame: local +Z points into the room, local x runs along the wall, slab at z in [-T, 0].

signal exit_requested(exit_id: String)

const BRICK: Array[Material] = [
	preload("res://vfx/materials/victorian/brick_sooted.tres"),
	preload("res://vfx/materials/victorian/brick_red_sooted.tres"),
]
const WINDOW: Shader = preload("res://vfx/shaders/victorian/window_interior.gdshader")
const WORN: Shader = preload("res://vfx/shaders/victorian/worn_surface.gdshader")

const WALL_T: float = 0.4
const WALL_YAW: Dictionary = {"north": 0.0, "south": 180.0, "west": 90.0, "east": -90.0}
const GAUGE_SWEEP_DEG: float = 270.0

@export_file("*.json") var room_path: String = "res://data/rooms/boiling_house.json"
@export var look_preset: String = "victorian-gaslight"
@export var look_district: String = "interior"
@export var post_enabled: bool = true

var data: Dictionary = {}

var _body: StaticBody3D
var _meshes: Dictionary = {}
var _mats: Dictionary = {}
var _windows: Dictionary = {}
var _walls: Dictionary = {}
var _sx: float = 0.0
var _sz: float = 0.0
var _h: float = 0.0


func _ready() -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(room_path))
	if typeof(parsed) != TYPE_DICTIONARY or (parsed as Dictionary).get("schema", "") != "room/v1":
		push_error("room_builder: %s is not room/v1" % room_path)
		return
	data = parsed
	LookManager.load_preset(look_preset)
	build()
	_environment()


func spawn_position() -> Vector3:
	return _v3(data.get("spawn", [0, 0, 0]))


## Half extents (x, z) of the walkable floor.
func half_extent() -> Vector2:
	return Vector2(_sx, _sz) * 0.5


func ceiling_height() -> float:
	return _h


func build() -> void:
	var size: Array = data["size"]
	_sx = float(size[0])
	_sz = float(size[1])
	_h = float(size[2])
	_body = StaticBody3D.new()
	_body.name = "Collision"
	add_child(_body)
	_floor_and_ceiling()
	for wall: String in WALL_YAW:
		_wall(wall)
	for w: Dictionary in data.get("windows", []):
		_window(w)
	var i: int = 0
	for l: Dictionary in data.get("lights", []):
		_gas_jet(l, i)
		i += 1
	for p: Dictionary in data.get("props", []):
		_prop(p)
	for f: Dictionary in data.get("fog_banks", []):
		_fog(self, _v3(f["pos"]), _v3(f["size"]), float(f["density"]), Color(String(f.get("color", "#C9B48E"))),
				String(f.get("emission", "")), String(f.get("shape", "box")))


## Move the needle of the PressureGauge prop. Needle sweeps 270 degrees over 0..max.
func set_gauge_pressure(psi: float) -> void:
	var g: Node3D = find_child("PressureGauge", true, false) as Node3D
	if g != null:
		_set_needle(g, psi)


# --- environment ---------------------------------------------------------------------------------

func _environment() -> void:
	var world: WorldEnvironment = WorldEnvironment.new()
	world.name = "WorldEnvironment"
	world.environment = Environment.new()
	world.camera_attributes = CameraAttributesPractical.new()
	add_child(world)
	LookManager.set_district(look_district)
	LookManager.apply_to(world.environment, world.camera_attributes)
	LookManager.set_wetness(float(data.get("wetness", 0.1)))
	var env: Environment = world.environment
	env.ambient_light_energy = float(data.get("ambient_energy", env.ambient_light_energy))
	env.tonemap_exposure = float(data.get("exposure", env.tonemap_exposure))
	var fog: Dictionary = data.get("fog", {})
	if not fog.is_empty():
		env.volumetric_fog_enabled = true
		env.volumetric_fog_density = float(fog.get("density", env.volumetric_fog_density))
		env.volumetric_fog_albedo = Color(String(fog.get("albedo", "#C9B48E")))
	if post_enabled:
		add_child(LookManager.make_post_layer())


# --- shell ---------------------------------------------------------------------------------------

func _floor_and_ceiling() -> void:
	var fl: Dictionary = data.get("floor", {})
	var kind: int = 0 if String(fl.get("material", "flags")) == "boards" else 3
	var floor_mat: Material = _worn("floor", kind, Color(String(fl.get("color", "#4A4038"))), 0.8, Color(0.10, 0.09, 0.08))
	var w: float = _sx + 2.0 * WALL_T
	var d: float = _sz + 2.0 * WALL_T
	_box(self, Vector3(0, -0.2, 0), Vector3(w, 0.4, d), floor_mat)
	_collide(Vector3(0, -0.5, 0), Vector3(w, 1.0, d))
	var ce: Dictionary = data.get("ceiling", {})
	var ceil_mat: Material = _worn("ceiling", 1, Color(String(ce.get("color", "#4A4036"))), 0.95, Color(0.12, 0.08, 0.06))
	_box(self, Vector3(0, _h + 0.15, 0), Vector3(w, 0.3, d), ceil_mat)
	_collide(Vector3(0, _h + 0.5, 0), Vector3(w, 1.0, d))
	var beam: Material = _worn("beam", 0, Color(0.16, 0.12, 0.09), 0.8, Color(0.10, 0.07, 0.05), 0.9)
	var gap: float = float(ce.get("beam_spacing", 2.6))
	var n: int = int(_sz / gap)
	for i: int in n + 1:
		_box(self, Vector3(0, _h - 0.14, -_sz * 0.5 + i * _sz / maxf(n, 1)), Vector3(_sx, 0.28, 0.24), beam)


func _wall_material() -> Material:
	var spec: Dictionary = data.get("wall", {})
	match String(spec.get("material", "brick_sooted")):
		"brick_red_sooted":
			return BRICK[1]
		"limewash":
			return _worn("limewash", 1, Color(String(spec.get("color", "#8C7A5E"))), 0.9, Color(0.40, 0.31, 0.22), 0.3)
		_:
			return BRICK[0]


func _wall_frame(wall: String) -> Node3D:
	var pos: Vector3 = Vector3.ZERO
	match wall:
		"north":
			pos = Vector3(0, 0, -_sz * 0.5)
		"south":
			pos = Vector3(0, 0, _sz * 0.5)
		"west":
			pos = Vector3(-_sx * 0.5, 0, 0)
		"east":
			pos = Vector3(_sx * 0.5, 0, 0)
	var f: Node3D = Node3D.new()
	f.name = "Wall_" + wall.capitalize()
	f.position = pos
	f.rotation_degrees.y = float(WALL_YAW[wall])
	add_child(f)
	_walls[wall] = f
	return f


## Wall-local x along the wall for a world coordinate (x for north/south, z for west/east).
static func _wall_t(wall: String, pos: float) -> float:
	return -pos if wall == "south" or wall == "west" else pos


func _wall(wall: String) -> void:
	var f: Node3D = _wall_frame(wall)
	var ns: bool = wall == "north" or wall == "south"
	var ext: float = (_sx + 2.0 * WALL_T) if ns else _sz
	var doors: Array[Dictionary] = []
	for o: Dictionary in data.get("openings", []):
		if String(o["wall"]) == wall:
			doors.append(o)
	doors.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return _wall_t(wall, float(a["pos"])) < _wall_t(wall, float(b["pos"])))
	var mat: Material = _wall_material()
	var cursor: float = -ext * 0.5
	for o: Dictionary in doors:
		var t: float = _wall_t(wall, float(o["pos"]))
		var w: float = float(o.get("width", 1.5))
		var dh: float = float(o.get("height", 2.4))
		_slab(f, cursor, t - w * 0.5, 0.0, _h, mat)
		_slab(f, t - w * 0.5, t + w * 0.5, dh, _h, mat)
		_door(f, wall, o, t, w, dh)
		cursor = t + w * 0.5
	_slab(f, cursor, ext * 0.5, 0.0, _h, mat)


func _slab(f: Node3D, t0: float, t1: float, y0: float, y1: float, mat: Material) -> void:
	if t1 - t0 < 0.01 or y1 - y0 < 0.01:
		return
	var c: Vector3 = Vector3((t0 + t1) * 0.5, (y0 + y1) * 0.5, -WALL_T * 0.5)
	var size: Vector3 = Vector3(t1 - t0, y1 - y0, WALL_T)
	_box(f, c, size, mat)
	_collide_node(f, c, size)


func _door(f: Node3D, wall: String, o: Dictionary, t: float, w: float, dh: float) -> void:
	var id: String = String(o["id"])
	var plank: Material = _worn("door", 0, Color(0.19, 0.14, 0.10), 0.7, Color(0.12, 0.08, 0.05), 0.9)
	var post: Material = _worn("doorpost", 0, Color(0.13, 0.10, 0.08), 0.8, Color(0.10, 0.07, 0.05), 0.9)
	var door: Node3D = Node3D.new()
	door.name = "Door_" + id
	f.add_child(door)
	_box(door, Vector3(t, dh * 0.5, -0.2), Vector3(w - 0.08, dh - 0.04, 0.1), plank)
	for py: float in [0.45, dh - 0.45]:
		_box(door, Vector3(t, py, -0.13), Vector3(w - 0.14, 0.1, 0.03), _iron())
	_box(door, Vector3(t + w * 0.5 - 0.22, 1.1, -0.1), Vector3(0.06, 0.06, 0.06), _std("brass", Color(0.45, 0.33, 0.12), 0.35, 0.8))
	for sx: float in [-1.0, 1.0]:
		_box(door, Vector3(t + sx * (w * 0.5 + 0.06), dh * 0.5, -0.1), Vector3(0.14, dh, 0.22), post)
	_box(door, Vector3(t, dh + 0.06, -0.1), Vector3(w + 0.38, 0.14, 0.22), post)
	_collide_node(f, Vector3(t, dh * 0.5, -WALL_T * 0.5), Vector3(w, dh, WALL_T))
	var label: String = String(o.get("label", "")).to_upper()
	if label != "":
		_label(door, label, Vector3(t, dh + 0.34, 0.02), w + 0.3, 0.16, Color(0.92, 0.87, 0.75))
	var area: Area3D = Area3D.new()
	area.name = "Exit_" + id
	area.transform = Transform3D(f.basis, f.transform * Vector3(t, dh * 0.5, 0.4))
	area.set_meta("exit", id)
	area.add_to_group(&"room_exit")
	var cs: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(w, dh, 0.8)
	cs.shape = box
	area.add_child(cs)
	area.body_entered.connect(_on_exit_entered.bind(id))
	add_child(area)


func _on_exit_entered(body: Node3D, id: String) -> void:
	if body is CharacterBody3D:
		exit_requested.emit(id)


func _window(w: Dictionary) -> void:
	var wall: String = String(w["wall"])
	var f: Node3D = _walls[wall]
	var t: float = _wall_t(wall, float(w["pos"]))
	var y: float = float(w.get("y", 2.8))
	var size: Vector2 = Vector2(float(w.get("width", 1.2)), float(w.get("height", 1.4)))
	var kind: String = String(w.get("kind", "dark"))
	if not _windows.has(kind):
		var m: ShaderMaterial = ShaderMaterial.new()
		m.shader = WINDOW
		m.set_shader_parameter(&"light_on", kind != "dark")
		m.set_shader_parameter(&"light_energy", {"dim": 0.35, "dawn": 0.6, "dark": 0.0}.get(kind, 0.0))
		m.set_shader_parameter(&"panes", Vector2(3, 4))
		m.set_shader_parameter(&"grime", 0.5)
		m.set_shader_parameter(&"unlit_level", 0.03)
		_windows[kind] = m
	var q: QuadMesh = QuadMesh.new()
	q.size = size
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = q
	mi.material_override = _windows[kind]
	mi.position = Vector3(t, y, 0.012)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	f.add_child(mi)
	var wood: Material = _worn("sash", 0, Color(0.30, 0.26, 0.20), 0.7, Color(0.18, 0.13, 0.09))
	_box(f, Vector3(t, y, 0.04), Vector3(size.x, 0.05, 0.05), wood)
	_box(f, Vector3(t, y - size.y * 0.5 - 0.05, 0.07), Vector3(size.x + 0.24, 0.1, 0.16), wood)
	for sx: float in [-1.0, 1.0]:
		_box(f, Vector3(t + sx * (size.x * 0.5 + 0.035), y, 0.045), Vector3(0.07, size.y, 0.09), wood)


# --- lights --------------------------------------------------------------------------------------

## A gas jet on a bracket (or a pendant when far from every wall): brass arm, bare amber flame, unshadowed warm light.
func _gas_jet(spec: Dictionary, idx: int) -> void:
	var at: Vector3 = _v3(spec["pos"])
	var n: Node3D = Node3D.new()
	n.name = "GasJet_%d" % idx
	n.position = at
	add_child(n)
	var brass: Material = _std("brass", Color(0.45, 0.33, 0.12), 0.35, 0.8)
	var reach: Dictionary = {
		Vector3.LEFT: at.x + _sx * 0.5, Vector3.RIGHT: _sx * 0.5 - at.x,
		Vector3.FORWARD: at.z + _sz * 0.5, Vector3.BACK: _sz * 0.5 - at.z,
	}
	var best: Vector3 = Vector3.LEFT
	for dir: Vector3 in reach:
		if float(reach[dir]) < float(reach[best]):
			best = dir
	var dist: float = float(reach[best])
	if dist < 0.9:
		_box(n, best * (dist * 0.5), Vector3(absf(best.x) * dist + 0.04, 0.04, absf(best.z) * dist + 0.04), brass)
	else:
		_cyl(n, Vector3(0, (_h - at.y) * 0.5, 0), 0.015, 0.015, _h - at.y, brass, 5)
	_box(n, Vector3(0, -0.07, 0), Vector3(0.08, 0.04, 0.08), brass)
	var flame: Material = _std("flame", Color("#FFB45A"), 0.5)
	(flame as StandardMaterial3D).emission_enabled = true
	(flame as StandardMaterial3D).emission = Color("#FFB45A")
	(flame as StandardMaterial3D).emission_energy_multiplier = 2.5
	_cyl(n, Vector3.ZERO, 0.0, 0.035, 0.14, flame, 5)
	var l: OmniLight3D = OmniLight3D.new()
	l.name = "Light"
	l.position = Vector3(0, 0.08, 0)
	l.light_color = Color(String(spec.get("color", "#FFB45A")))
	l.light_energy = float(spec.get("energy", 1.2))
	l.omni_range = float(spec.get("range", 6.0))
	l.light_volumetric_fog_energy = 1.5
	n.add_child(l)


# --- props ---------------------------------------------------------------------------------------

func _prop(spec: Dictionary) -> void:
	var kind: String = String(spec["kind"])
	var n: Node3D = Node3D.new()
	n.name = String(spec.get("name", "%s_%d" % [kind.capitalize().replace(" ", ""), get_child_count()]))
	n.position = _v3(spec["pos"])
	n.rotation_degrees.y = float(spec.get("yaw", 0.0))
	add_child(n)
	if spec.has("spot"):
		n.set_meta("spot", String(spec["spot"]))
		n.add_to_group(&"room_spot")
	match kind:
		"vat":
			_vat(n, spec, false)
		"tainted_vat":
			_vat(n, spec, true)
		"boiler":
			_boiler(n, spec)
		"gauge":
			_gauge(n, spec)
		"safety_valve":
			_safety_valve(n, spec)
		"pipe":
			_pipe_prop(n, spec)
		"barrel":
			_barrel(n)
		"churn":
			_churn(n)
		"trolley":
			_trolley(n)
		"notice_board":
			_notice_board(n, spec)
		"desk":
			_desk(n)
		"coal":
			_coal(n, spec)
		"melangeur":
			_melangeur(n, spec)
		"line_shaft":
			_line_shaft(n, spec)
		"flue":
			_flue(n, spec)
		"catwalk":
			_catwalk(n, spec)
		"hero":
			_hero(n, spec)
		_:
			push_warning("room_builder: unknown prop kind %s" % kind)


## A Meshy hero prop from res://assets/props/hero/ ("model"), with a box collider round it unless "collide" is false.
func _hero(n: Node3D, spec: Dictionary) -> void:
	var m: Node3D = HeroProp.spawn(n, String(spec["model"]))
	if m == null or not bool(spec.get("collide", true)):
		return
	var b: AABB = HeroProp.bounds(m)
	_collide_node(n, b.get_center(), b.size)


func _vat(n: Node3D, spec: Dictionary, tainted: bool) -> void:
	var r: float = float(spec.get("radius", 1.0))
	var h: float = float(spec.get("height", 1.1))
	var copper: Material = _std("copper", Color("#B8733A"), 0.35, 0.85)
	var brass: Material = _std("brass", Color(0.45, 0.33, 0.12), 0.35, 0.8)
	_cyl(n, Vector3(0, 0.2, 0), r * 0.92, r * 0.92, 0.4, BRICK[1], 18)
	_cyl(n, Vector3(0, 0.4 + (h - 0.42) * 0.5, 0), r, r * 0.97, h - 0.42, copper, 24)
	_torus(n, Vector3(0, h, 0), r - 0.02, r + 0.05, copper)
	var milk_col: Color = Color("#D6C79F") if tainted else Color("#EBDDBF")
	var milk: StandardMaterial3D = StandardMaterial3D.new()
	milk.albedo_color = milk_col
	milk.roughness = 0.2
	milk.emission_enabled = true
	milk.emission = milk_col
	milk.emission_energy_multiplier = 0.12
	_cyl(n, Vector3(0, h - 0.04, 0), r - 0.04, r - 0.04, 0.04, milk, 24)
	_box(n, Vector3(r + 0.07, 0.62, 0), Vector3(0.2, 0.07, 0.07), brass)  # draw-off tap
	_cyl(n, Vector3(r + 0.02, 0.62, 0), 0.04, 0.04, 0.1, brass, 8).rotation_degrees.z = 90.0
	if bool(spec.get("stirrer", true)):
		var iron: Material = _iron()
		_cyl(n, Vector3(0, h + 0.7, 0), 0.04, 0.04, 1.8, iron, 8)
		_box(n, Vector3(0, h + 0.1, 0), Vector3(r * 1.7, 0.04, 0.1), iron)
		for sx: float in [-1.0, 1.0]:
			_box(n, Vector3(sx * r * 0.7, h - 0.02, 0), Vector3(0.05, 0.2, 0.1), iron)
		_cyl(n, Vector3(0, h + 1.4, 0), 0.18, 0.18, 0.12, iron, 12).rotation_degrees.z = 90.0
	if bool(spec.get("steam", true)):
		_fog(n, Vector3(0, h + 0.65, 0), Vector3(r * 2.6, 1.4, r * 2.6), 0.5, Color("#EFE4CC"), "", "ellipsoid")
	_collide_cyl(n, Vector3(0, h * 0.5, 0), r + 0.05, h)
	if tainted:
		var off: Array = spec.get("bottle", [0.0, -r - 0.45])
		_bottle(n, Vector3(float(off[0]), 0.0, float(off[1])))
		var slick: StandardMaterial3D = StandardMaterial3D.new()
		slick.albedo_color = Color("#8A6A3A")
		slick.roughness = 0.1
		_cyl(n, Vector3(r * 0.35, h - 0.015, r * 0.2), r * 0.3, r * 0.3, 0.012, slick, 14)
		_label(n, "NO. 3", Vector3(0, 0.75, r * 0.98), 0.4, 0.14, Color(0.95, 0.92, 0.82))


func _bottle(n: Node3D, at: Vector3) -> void:
	var b: Node3D = Node3D.new()
	b.name = "BrownBottle"
	b.position = at
	n.add_child(b)
	var glass: StandardMaterial3D = StandardMaterial3D.new()
	glass.albedo_color = Color(0.17, 0.08, 0.03)
	glass.roughness = 0.12
	glass.metallic = 0.2
	_cyl(b, Vector3(0, 0.11, 0), 0.05, 0.055, 0.22, glass, 10)
	_cyl(b, Vector3(0, 0.27, 0), 0.02, 0.04, 0.1, glass, 10)
	_cyl(b, Vector3(0, 0.335, 0), 0.025, 0.025, 0.04, _std("cork", Color(0.45, 0.33, 0.2), 0.9), 8)
	_box(b, Vector3(0, 0.1, 0.054), Vector3(0.07, 0.09, 0.005), _std("scraped_label", Color(0.55, 0.5, 0.4), 0.95))


func _boiler(n: Node3D, spec: Dictionary) -> void:
	var length: float = float(spec.get("length", 8.0))
	var r: float = float(spec.get("radius", 1.05))
	var yc: float = float(spec.get("axis_height", 1.95))
	var iron: Material = _std("boiler_iron", Color(0.11, 0.11, 0.125), 0.55, 0.7)
	var band: Material = _std("boiler_band", Color(0.16, 0.16, 0.17), 0.5, 0.7)
	var half: float = length * 0.5
	_cyl(n, Vector3(0, yc, 0), r, r, length, iron, 28).rotation_degrees.z = 90.0
	for i: int in range(1, int(length / 1.3)):
		_cyl(n, Vector3(-half + i * 1.3, yc, 0), r + 0.025, r + 0.025, 0.1, band, 28).rotation_degrees.z = 90.0
	_box(n, Vector3(-0.1, (yc + 0.1) * 0.5, 0), Vector3(length - 0.2, yc + 0.1, 2.0 * r + 0.5), BRICK[0])
	_cyl(n, Vector3(-length * 0.15, yc + r + 0.25, 0), 0.4, 0.46, 0.6, iron, 16)  # steam dome
	_cyl(n, Vector3(-length * 0.15, yc + r + 0.58, 0), 0.43, 0.43, 0.07, band, 16)
	_cyl(n, Vector3(length * 0.3, yc + r + 0.05, 0), 0.26, 0.28, 0.12, band, 12)  # manhole cover
	var plate: Vector3 = Vector3(-half - 0.06, (yc + r * 0.9) * 0.5, 0)
	_box(n, plate, Vector3(0.12, yc + r * 0.9, 2.0 * r + 0.5), iron)
	var glow: StandardMaterial3D = StandardMaterial3D.new()
	glow.albedo_color = Color("#FF5A1E")
	glow.emission_enabled = true
	glow.emission = Color("#FF5A1E")
	glow.emission_energy_multiplier = 3.5
	for sz: float in [-0.5, 0.5]:
		var z: float = sz * r
		_box(n, Vector3(-half - 0.16, 0.95, z), Vector3(0.08, 0.62, 0.72), band)
		_box(n, Vector3(-half - 0.21, 0.78, z), Vector3(0.02, 0.07, 0.6), glow)  # firedoor ajar
		_box(n, Vector3(-half - 0.14, 0.3, z), Vector3(0.05, 0.32, 0.62), _std("ashpit", Color(0.04, 0.04, 0.045), 0.7, 0.5))
		for k: int in 3:
			_box(n, Vector3(-half - 0.18, 0.2 + k * 0.1, z), Vector3(0.02, 0.025, 0.55), glow)
		_box(n, Vector3(-half - 0.45, 0.04, z), Vector3(0.7, 0.08, 0.95), iron)  # hearth plate
	_label(n, "NO. 2", Vector3(-half - 0.14, 1.75, 0), 0.45, 0.14, Color(0.78, 0.6, 0.28), -90.0)
	var fire: OmniLight3D = OmniLight3D.new()
	fire.name = "Firebox"
	fire.position = Vector3(-half - 0.9, 0.9, 0)
	fire.light_color = Color("#FF5A1E")
	fire.light_energy = float(spec.get("glow_energy", 3.0))
	fire.omni_range = float(spec.get("glow_range", 9.0))
	fire.shadow_enabled = true
	fire.light_volumetric_fog_energy = 2.0
	n.add_child(fire)
	_collide_node(n, Vector3(0, (yc + r) * 0.5, 0), Vector3(length + 0.3, yc + r, 2.0 * r + 0.5))


func _gauge(n: Node3D, spec: Dictionary) -> void:
	var top: float = float(spec.get("max", 80.0))
	var red_from: float = float(spec.get("red_from", 55.0))
	var brass: Material = _std("brass", Color(0.45, 0.33, 0.12), 0.35, 0.8)
	var face: Material = _std("dial", Color("#EBDDBF"), 0.6)
	var red: StandardMaterial3D = StandardMaterial3D.new()
	red.albedo_color = Color("#B01E22")
	red.emission_enabled = true
	red.emission = Color("#B01E22")
	red.emission_energy_multiplier = 1.2
	var ink: Material = _std("ink", Color(0.04, 0.03, 0.03), 0.8)
	_box(n, Vector3(0, 0, -0.04), Vector3(0.62, 0.62, 0.05), _iron())
	_cyl(n, Vector3(0, 0, -0.005), 0.27, 0.27, 0.07, brass, 24).rotation_degrees.x = 90.0
	_cyl(n, Vector3(0, 0, 0.032), 0.235, 0.235, 0.008, face, 24).rotation_degrees.x = 90.0
	var ticks: int = 8
	for i: int in ticks + 1:
		var v: float = top * i / ticks
		var a: float = deg_to_rad(GAUGE_SWEEP_DEG * 0.5 - GAUGE_SWEEP_DEG * v / top)
		var pivot: Node3D = Node3D.new()
		pivot.rotation.z = a
		n.add_child(pivot)
		_box(pivot, Vector3(0, 0.2, 0.038), Vector3(0.012, 0.04, 0.004), red if v >= red_from else ink)
	var steps: int = 14
	for i: int in steps + 1:
		var v: float = red_from + (top - red_from) * i / steps
		var a: float = deg_to_rad(GAUGE_SWEEP_DEG * 0.5 - GAUGE_SWEEP_DEG * v / top)
		var pivot: Node3D = Node3D.new()
		pivot.rotation.z = a
		n.add_child(pivot)
		_box(pivot, Vector3(0, 0.165, 0.038), Vector3(0.03, 0.035, 0.004), red)
	_label(n, "LBS", Vector3(0, -0.1, 0.04), 0.16, 0.05, Color(0.04, 0.03, 0.03))
	var needle: Node3D = Node3D.new()
	needle.name = "Needle"
	needle.position = Vector3(0, 0, 0.045)
	n.add_child(needle)
	_box(needle, Vector3(0, 0.08, 0), Vector3(0.012, 0.19, 0.006), _std("needle", Color(0.03, 0.03, 0.03), 0.4, 0.5))
	_box(needle, Vector3(0, -0.03, 0), Vector3(0.008, 0.06, 0.006), _std("needle", Color(0.03, 0.03, 0.03), 0.4, 0.5))
	_cyl(needle, Vector3(0, 0, 0.004), 0.025, 0.025, 0.012, brass, 10).rotation_degrees.x = 90.0
	n.set_meta("max", top)
	n.set_meta("red_from", red_from)
	_set_needle(n, float(spec.get("pressure", 0.0)))


func _set_needle(g: Node3D, psi: float) -> void:
	var top: float = float(g.get_meta("max", 80.0))
	g.set_meta("pressure", psi)
	(g.get_node("Needle") as Node3D).rotation_degrees.z = GAUGE_SWEEP_DEG * 0.5 - GAUGE_SWEEP_DEG * clampf(psi / top, 0.0, 1.0)


## A dead-weight lever safety valve with a freshly filed iron wedge driven under the lever, pinning it shut.
func _safety_valve(n: Node3D, spec: Dictionary) -> void:
	var s: float = float(spec.get("scale", 1.5))
	n.scale = Vector3.ONE * s
	var iron: Material = _iron()
	var brass: Material = _std("brass", Color(0.45, 0.33, 0.12), 0.35, 0.8)
	var steel: Material = _std("filed_steel", Color(0.62, 0.62, 0.64), 0.28, 0.9)
	_cyl(n, Vector3(0, 0.03, 0), 0.17, 0.17, 0.06, brass, 12)
	_cyl(n, Vector3(0, 0.22, 0), 0.1, 0.12, 0.32, brass, 12)
	_cyl(n, Vector3(0, 0.4, 0), 0.07, 0.07, 0.06, brass, 10)
	_box(n, Vector3(-0.3, 0.25, 0), Vector3(0.05, 0.4, 0.14), iron)  # fulcrum standard
	var lever: Node3D = Node3D.new()
	lever.name = "Lever"
	lever.position = Vector3(-0.3, 0.45, 0)
	n.add_child(lever)
	_box(lever, Vector3(0.75, 0, 0), Vector3(1.5, 0.045, 0.07), iron)
	_cyl(lever, Vector3(1.25, -0.16, 0), 0.12, 0.12, 0.28, iron, 12)  # the dead weight
	_cyl(lever, Vector3(1.25, 0.0, 0), 0.015, 0.015, 0.1, iron, 6)
	_box(n, Vector3(0.62, 0.05, 0), Vector3(0.1, 0.1, 0.16), iron)  # stop-stud on the boiler
	if bool(spec.get("wedged", true)):
		var wedge: MeshInstance3D = _box(n, Vector3(0.56, 0.24, 0), Vector3(0.07, 0.36, 0.11), steel)
		wedge.name = "Wedge"
		wedge.rotation_degrees.z = -9.0
		for i: int in 4:  # fresh file marks: bright scratches across the wedge flank
			var mark: MeshInstance3D = _box(n, Vector3(0.52, 0.15 + i * 0.05, 0.057), Vector3(0.05, 0.006, 0.004), _std("filings", Color(0.9, 0.9, 0.92), 0.2, 1.0))
			mark.rotation_degrees.z = -9.0 + 14.0 * (i % 2)
		_box(n, Vector3(0.48, 0.015, 0.1), Vector3(0.12, 0.012, 0.012), steel)  # filings on the plate
	n.set_meta("wedged", bool(spec.get("wedged", true)))


func _pipe_prop(n: Node3D, spec: Dictionary) -> void:
	var a: Vector3 = Vector3.ZERO
	var b: Vector3 = _v3(spec["to"]) - n.position
	var r: float = float(spec.get("radius", 0.06))
	var mat: Material = _std("lagging", Color(0.34, 0.30, 0.22), 0.9) if String(spec.get("material", "iron")) == "lagged" else _iron()
	var run: MeshInstance3D = _pipe(n, a, b, r, mat)
	run.name = "Run"
	var band: Material = _std("pipe_band", Color(0.07, 0.07, 0.08), 0.5, 0.7)
	for t: float in [0.0, 0.5, 1.0]:
		var flange: MeshInstance3D = _cyl(n, a.lerp(b, t), r * 1.45, r * 1.45, 0.06, band, 10)
		flange.basis = run.basis
	_sphere(n, b, r * 1.25, band)
	var leak: float = float(spec.get("leak", 0.0))
	if leak > 0.0:
		n.add_to_group(&"room_leak")
		n.set_meta("leak", leak)
		_fog(n, a.lerp(b, float(spec.get("leak_at", 0.5))) + Vector3(0, 0.25, 0), Vector3(1.6, 1.0, 1.6), leak, Color("#E8E2D4"), "", "ellipsoid")


func _barrel(n: Node3D) -> void:
	var wood: Material = _worn("barrelwood", 0, Color(0.20, 0.13, 0.08), 0.7, Color(0.15, 0.10, 0.06), 0.7)
	_cyl(n, Vector3(0, 0.24, 0), 0.34, 0.27, 0.48, wood)
	_cyl(n, Vector3(0, 0.71, 0), 0.27, 0.34, 0.46, wood)
	for y: float in [0.12, 0.42, 0.54, 0.84]:
		var rr: float = 0.34 if y > 0.3 and y < 0.7 else 0.31
		_cyl(n, Vector3(0, y, 0), rr, rr, 0.045, _iron())
	_collide_cyl(n, Vector3(0, 0.475, 0), 0.34, 0.95)


func _churn(n: Node3D) -> void:
	var tin: Material = _std("tin", Color(0.60, 0.58, 0.54), 0.4, 0.7)
	_cyl(n, Vector3(0, 0.33, 0), 0.2, 0.23, 0.66, tin, 14)
	_cyl(n, Vector3(0, 0.74, 0), 0.1, 0.2, 0.16, tin, 14)
	_cyl(n, Vector3(0, 0.84, 0), 0.115, 0.115, 0.04, tin, 14)
	_sphere(n, Vector3(0.12, 0.7, 0), 0.025, _std("lead_seal", Color(0.22, 0.22, 0.24), 0.6, 0.4))
	for sx: float in [-1.0, 1.0]:
		_box(n, Vector3(sx * 0.215, 0.58, 0), Vector3(0.04, 0.1, 0.06), tin)
	_collide_cyl(n, Vector3(0, 0.43, 0), 0.25, 0.86)


func _trolley(n: Node3D) -> void:
	var wood: Material = _worn("trolleywood", 0, Color(0.30, 0.22, 0.14), 0.7, Color(0.18, 0.12, 0.08), 0.5)
	var tray: Material = _std("tray", Color("#C9BFA6"), 0.5, 0.4)
	var cocoa: Material = _std("pastille", Color("#5A3A26"), 0.6)
	for y: float in [0.32, 0.8]:
		_box(n, Vector3(0, y, 0), Vector3(1.1, 0.04, 0.58), wood)
		for i: int in 3:
			var tx: float = -0.36 + i * 0.36
			_box(n, Vector3(tx, y + 0.035, 0), Vector3(0.33, 0.03, 0.5), tray)
			for k: int in 4:
				for j: int in 3:
					_box(n, Vector3(tx - 0.12 + k * 0.08, y + 0.065, -0.15 + j * 0.15), Vector3(0.05, 0.03, 0.09), cocoa)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_cyl(n, Vector3(sx * 0.52, 0.55, sz * 0.26), 0.018, 0.018, 1.1, _iron(), 6)
			_cyl(n, Vector3(sx * 0.5, 0.1, sz * 0.3), 0.1, 0.1, 0.04, _iron(), 10).rotation_degrees.x = 90.0
	_box(n, Vector3(0.52, 1.1, 0), Vector3(0.04, 0.04, 0.58), _iron())
	_collide_node(n, Vector3(0, 0.55, 0), Vector3(1.2, 1.1, 0.7))


func _notice_board(n: Node3D, spec: Dictionary) -> void:
	var size: Array = spec.get("size", [1.4, 1.0])
	var w: float = float(size[0])
	var h: float = float(size[1])
	var wood: Material = _worn("boardwood", 0, Color(0.22, 0.17, 0.12), 0.7, Color(0.14, 0.10, 0.07), 0.6)
	_box(n, Vector3(0, 0, 0.02), Vector3(w, h, 0.04), wood)
	_box(n, Vector3(0, h * 0.5 + 0.03, 0.03), Vector3(w + 0.1, 0.06, 0.06), wood)
	_box(n, Vector3(0, -h * 0.5 - 0.03, 0.03), Vector3(w + 0.1, 0.06, 0.06), wood)
	var paper: Material = _std("paper", Color(0.62, 0.56, 0.43), 0.95)
	var i: int = 0
	for p: Dictionary in spec.get("papers", []):
		var at: Array = p["pos"]
		var ps: Array = p["size"]
		var sheet: MeshInstance3D = _box(n, Vector3(float(at[0]), float(at[1]), 0.045 + i * 0.001), Vector3(float(ps[0]), float(ps[1]), 0.006), paper)
		sheet.rotation_degrees.z = float(p.get("tilt", 0.0))
		var l: Label3D = Label3D.new()
		l.text = String(p["text"]).to_upper()
		l.font_size = 40
		l.outline_size = 0
		l.pixel_size = float(p.get("pixel_size", 0.0013))
		l.width = (float(ps[0]) - 0.04) / l.pixel_size
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.modulate = Color(0.05, 0.04, 0.03)
		l.shaded = true
		l.position = Vector3(float(at[0]), float(at[1]), 0.052 + i * 0.001)
		l.rotation_degrees.z = sheet.rotation_degrees.z
		n.add_child(l)
		_box(n, Vector3(float(at[0]), float(at[1]) + float(ps[1]) * 0.5 - 0.02, 0.05 + i * 0.001), Vector3(0.025, 0.025, 0.012), _iron())
		i += 1


func _desk(n: Node3D) -> void:
	var wood: Material = _worn("deskwood", 0, Color(0.26, 0.19, 0.12), 0.65, Color(0.16, 0.11, 0.07), 0.6)
	_box(n, Vector3(0, 0.46, 0), Vector3(1.5, 0.92, 0.7), wood)
	var top: MeshInstance3D = _box(n, Vector3(0, 1.0, -0.05), Vector3(1.56, 0.05, 0.8), wood)
	top.rotation_degrees.x = -7.0
	for i: int in 3:
		_box(n, Vector3(-0.45 + i * 0.45, 0.62, 0.355), Vector3(0.4, 0.26, 0.02), _std("drawer", Color(0.18, 0.13, 0.08), 0.7))
		_box(n, Vector3(-0.45 + i * 0.45, 0.62, 0.37), Vector3(0.06, 0.02, 0.02), _std("brass", Color(0.45, 0.33, 0.12), 0.35, 0.8))
	_box(n, Vector3(-0.2, 1.05, -0.1), Vector3(0.5, 0.04, 0.34), _std("ledger", Color("#C9BFA6"), 0.8)).rotation_degrees.x = -7.0
	_cyl(n, Vector3(0.5, 1.07, -0.12), 0.03, 0.035, 0.07, _std("ink_pot", Color(0.05, 0.05, 0.06), 0.3), 8)
	_cyl(n, Vector3(0, 0.3, 0.75), 0.2, 0.2, 0.6, wood, 10)  # the foreman's stool
	_collide_node(n, Vector3(0, 0.55, 0.1), Vector3(1.6, 1.1, 1.5))


func _coal(n: Node3D, spec: Dictionary) -> void:
	var size: Array = spec.get("size", [2.4, 1.0, 1.8])
	var sx: float = float(size[0])
	var sy: float = float(size[1])
	var sz: float = float(size[2])
	var coal: Material = _std("coal", Color(0.03, 0.03, 0.035), 0.4, 0.2)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 1854
	for i: int in 9:
		var m: MeshInstance3D = _sphere(n, Vector3(rng.randf_range(-0.35, 0.35) * sx, sy * rng.randf_range(0.15, 0.4), rng.randf_range(-0.35, 0.35) * sz), 0.5, coal)
		m.scale = Vector3(sx * 0.32, sy * 0.7, sz * 0.32)
	_collide_node(n, Vector3(0, sy * 0.5, 0), Vector3(sx * 0.9, sy, sz * 0.9))


func _melangeur(n: Node3D, spec: Dictionary) -> void:
	var r: float = float(spec.get("radius", 1.1))
	var stone: Material = _worn("millstone", 2, Color(0.30, 0.28, 0.25), 0.8, Color(0.16, 0.15, 0.13))
	_cyl(n, Vector3(0, 0.25, 0), r, r * 0.95, 0.5, stone, 24)
	_cyl(n, Vector3(0, 0.505, 0), r - 0.1, r - 0.1, 0.02, _std("cocoa_mass", Color("#3B2416"), 0.35), 24)
	for sx: float in [-1.0, 1.0]:
		_cyl(n, Vector3(sx * r * 0.5, 0.78, 0), 0.38, 0.38, 0.24, stone, 18).rotation_degrees.x = 90.0
	_cyl(n, Vector3(0, 0.95, 0), 0.06, 0.06, 1.0, _iron(), 8)
	_box(n, Vector3(0, 0.78, 0), Vector3(r * 1.2, 0.07, 0.07), _iron())
	_collide_cyl(n, Vector3(0, 0.5, 0), r + 0.05, 1.0)


func _line_shaft(n: Node3D, spec: Dictionary) -> void:
	var length: float = float(spec.get("length", 14.0))
	var belt: Material = _std("belt", Color(0.17, 0.11, 0.07), 0.8)
	_cyl(n, Vector3.ZERO, 0.05, 0.05, length, _iron(), 8).rotation_degrees.z = 90.0
	for sx: float in [-1.0, 1.0]:
		_box(n, Vector3(sx * (length * 0.5 - 0.5), 0.25, 0), Vector3(0.06, 0.5, 0.06), _iron())
	for b: Array in spec.get("belts", []):
		var x: float = float(b[0])
		var drop: float = float(b[1])
		_cyl(n, Vector3(x, 0, 0), 0.24, 0.24, 0.14, _iron(), 12).rotation_degrees.z = 90.0
		_box(n, Vector3(x, -drop * 0.5, 0), Vector3(0.12, drop, 0.015), belt)


func _flue(n: Node3D, spec: Dictionary) -> void:
	var size: Array = spec.get("size", [1.6, 1.6])
	var w: float = float(size[0])
	var d: float = float(size[1])
	_box(n, Vector3(0, _h * 0.5, 0), Vector3(w, _h, d), BRICK[0])
	_box(n, Vector3(0, 0.6, 0), Vector3(w + 0.2, 1.2, d + 0.2), BRICK[0])
	_box(n, Vector3(0, 1.8, 0.0), Vector3(w + 0.02, 0.08, d + 0.02), _iron())
	_collide_node(n, Vector3(0, _h * 0.5, 0), Vector3(w + 0.2, _h, d + 0.2))


func _catwalk(n: Node3D, spec: Dictionary) -> void:
	var size: Array = spec["size"]
	var sx: float = float(size[0])
	var sz: float = float(size[1])
	var iron: Material = _iron()
	_box(n, Vector3.ZERO, Vector3(sx, 0.08, sz), _std("grating", Color(0.07, 0.07, 0.08), 0.6, 0.6))
	_collide_node(n, Vector3.ZERO, Vector3(sx, 0.12, sz))
	for i: int in int(sx / 1.2) + 1:
		var x: float = -sx * 0.5 + i * sx / maxf(int(sx / 1.2), 1)
		for z: float in [-sz * 0.5, sz * 0.5]:
			_cyl(n, Vector3(x, 0.5, z), 0.018, 0.018, 1.0, iron, 5)
	for z: float in [-sz * 0.5, sz * 0.5]:
		_box(n, Vector3(0, 1.0, z), Vector3(sx, 0.04, 0.04), iron)
		_box(n, Vector3(0, 0.55, z), Vector3(sx, 0.025, 0.025), iron)
	for x: float in [-sx * 0.5 + 0.1, sx * 0.5 - 0.1]:
		_cyl(n, Vector3(x, -n.position.y * 0.5, 0), 0.06, 0.06, n.position.y, iron, 8)


# --- primitives ----------------------------------------------------------------------------------

static func _v3(a: Array) -> Vector3:
	return Vector3(float(a[0]), float(a[1]), float(a[2]))


func _collide(center: Vector3, size: Vector3) -> void:
	var cs: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	cs.shape = box
	cs.position = center
	_body.add_child(cs)


## Box collision from a box given in `node`'s local frame (node must be a direct child of the room).
func _collide_node(node: Node3D, center: Vector3, size: Vector3) -> void:
	var cs: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	cs.shape = box
	cs.transform = node.transform * Transform3D(Basis.IDENTITY, center)
	_body.add_child(cs)


func _collide_cyl(node: Node3D, center: Vector3, radius: float, height: float) -> void:
	var cs: CollisionShape3D = CollisionShape3D.new()
	var cyl: CylinderShape3D = CylinderShape3D.new()
	cyl.radius = radius
	cyl.height = height
	cs.shape = cyl
	cs.position = node.transform * center
	_body.add_child(cs)


func _mesh(parent: Node3D, mesh: Mesh, at: Vector3, mat: Material) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = at
	if mat is ShaderMaterial:
		mi.add_to_group(LookManager.WET_GROUP)
	parent.add_child(mi)
	return mi


func _box(parent: Node3D, at: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var key: String = "b%s" % size
	if not _meshes.has(key):
		var m: BoxMesh = BoxMesh.new()
		m.size = size
		_meshes[key] = m
	return _mesh(parent, _meshes[key], at, mat)


func _cyl(parent: Node3D, at: Vector3, top: float, bottom: float, height: float, mat: Material,
		sides: int = 12) -> MeshInstance3D:
	var key: String = "c%f,%f,%f,%d" % [top, bottom, height, sides]
	if not _meshes.has(key):
		var m: CylinderMesh = CylinderMesh.new()
		m.top_radius = top
		m.bottom_radius = bottom
		m.height = height
		m.radial_segments = sides
		m.rings = 1
		_meshes[key] = m
	return _mesh(parent, _meshes[key], at, mat)


func _sphere(parent: Node3D, at: Vector3, radius: float, mat: Material) -> MeshInstance3D:
	var key: String = "s%f" % radius
	if not _meshes.has(key):
		var m: SphereMesh = SphereMesh.new()
		m.radius = radius
		m.height = radius * 2.0
		m.radial_segments = 8
		m.rings = 4
		_meshes[key] = m
	return _mesh(parent, _meshes[key], at, mat)


func _torus(parent: Node3D, at: Vector3, inner: float, outer: float, mat: Material) -> MeshInstance3D:
	var m: TorusMesh = TorusMesh.new()
	m.inner_radius = inner
	m.outer_radius = outer
	m.rings = 24
	m.ring_segments = 8
	return _mesh(parent, m, at, mat)


## A cylinder from a to b (in the parent's frame); returns it so callers can reuse its basis.
func _pipe(parent: Node3D, a: Vector3, b: Vector3, r: float, mat: Material) -> MeshInstance3D:
	var d: Vector3 = b - a
	var span: float = d.length()
	var mi: MeshInstance3D = _cyl(parent, (a + b) * 0.5, r, r, span, mat, 10)
	var dir: Vector3 = d / span
	if dir.is_equal_approx(Vector3.DOWN):
		mi.rotation_degrees.x = 180.0
	elif not dir.is_equal_approx(Vector3.UP):
		mi.basis = Basis(Quaternion(Vector3.UP, dir))
	return mi


func _fog(parent: Node3D, at: Vector3, size: Vector3, density: float, col: Color, emission: String, shape: String) -> void:
	var v: FogVolume = FogVolume.new()
	v.size = size
	v.position = at
	if shape == "ellipsoid":
		v.shape = RenderingServer.FOG_VOLUME_SHAPE_ELLIPSOID
	var m: FogMaterial = FogMaterial.new()
	m.density = density
	m.albedo = col
	if emission != "":
		m.emission = Color(emission)
	m.edge_fade = 0.6
	v.material = m
	parent.add_child(v)


func _label(parent: Node3D, text: String, at: Vector3, max_w: float, height: float, col: Color, yaw_deg: float = 0.0) -> void:
	var l: Label3D = Label3D.new()
	l.text = text.to_upper()
	l.font_size = 64
	l.outline_size = 0
	l.pixel_size = minf(height / 64.0, max_w / (text.length() * 40.0))
	l.modulate = col
	l.shaded = true
	l.position = at
	l.rotation_degrees.y = yaw_deg
	parent.add_child(l)


func _std(key: String, col: Color, rough: float, metal: float = 0.0) -> Material:
	if not _mats.has(key):
		var m: StandardMaterial3D = StandardMaterial3D.new()
		m.albedo_color = col
		m.roughness = rough
		m.metallic = metal
		_mats[key] = m
	return _mats[key]


func _worn(key: String, kind: int, col: Color, rough: float, under: Color, wear: float = 0.6) -> Material:
	if not _mats.has(key):
		var m: ShaderMaterial = ShaderMaterial.new()
		m.shader = WORN
		m.set_shader_parameter(&"kind", kind)
		m.set_shader_parameter(&"albedo_color", col)
		m.set_shader_parameter(&"roughness", rough)
		m.set_shader_parameter(&"under_color", under)
		m.set_shader_parameter(&"wear", wear)
		m.set_shader_parameter(&"seed", float(_mats.size() % 17))
		_mats[key] = m
	return _mats[key]


func _iron() -> Material:
	return _std("iron", Color(0.045, 0.048, 0.055), 0.5, 0.75)
