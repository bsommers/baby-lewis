extends Node3D
## Builds a street block from a `district/v1` JSON (data/districts/): terraces with shopfronts and sash
## windows, roofs and chimneys, wet setts, gas lamps, the pump, notices, clutter and fog banks, with box
## collision for everything the player can walk into. Deterministic for a given file.
## A facade is built in its own frame: front on local z = 0 facing +Z, width along X, building toward -Z.

const Atmosphere = preload("res://scripts/level/atmosphere.gd")
const BusinessFront = preload("res://scripts/level/business_front.gd")
const GAS_LAMP: PackedScene = preload("res://scenes/lookdev/gas_lamp.tscn")
const BRICK: Array[Material] = [
	preload("res://vfx/materials/victorian/brick_sooted.tres"),
	preload("res://vfx/materials/victorian/brick_red_sooted.tres"),
]
const SETTS: Material = preload("res://vfx/materials/victorian/setts_wet.tres")
const WINDOW: Shader = preload("res://vfx/shaders/victorian/window_interior.gdshader")
const WORN: Shader = preload("res://vfx/shaders/victorian/worn_surface.gdshader")
const WET: Shader = preload("res://vfx/shaders/victorian/wet_surface.gdshader")

const GROUND_STOREY: float = 3.4
const STOREY: float = 3.0
const DEPTH: float = 7.0
## Lit upper rooms for a district with "night_windows" (the share lit): pane kind -> [energy, lamp colour,
## curtain width, blind drop, cloth colour].
const NIGHT_ROOMS: Dictionary = {
	"gas": [4.2, "#FFD088", 0.0, 0.0, "#000000"],
	"candle": [1.5, "#FF8A30", 0.0, 0.0, "#000000"],
	"oil": [2.6, "#FFAE4A", 0.0, 0.0, "#000000"],
	"red_curtain": [1.6, "#FFB45A", 0.24, 0.0, "#6E1C14"],
	"green_curtain": [1.8, "#FFC070", 0.26, 0.0, "#2C5A34"],
	"drawn": [0.9, "#FFB45A", 0.5, 0.0, "#B86A30"],
	"blind": [2.0, "#FFC880", 0.0, 0.55, "#D8C690"],
}

@export_file("*.json") var district_path: String = "res://data/districts/soho_broad_street.json"
@export var look_preset: String = "victorian-gaslight"
@export var look_district: String = "soho"
@export var post_enabled: bool = true

var data: Dictionary = {}

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _body: StaticBody3D
var _meshes: Dictionary = {}
var _mats: Dictionary = {}
var _windows: Dictionary = {}
var _budget_timer: float = 0.0
var _drizzle: GPUParticles3D
@export var drizzle_enabled: bool = true
@export var smoke_chance: float = 0.45


func _ready() -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(district_path))
	if typeof(parsed) != TYPE_DICTIONARY or (parsed as Dictionary).get("schema", "") != "district/v1":
		push_error("district_builder: %s is not district/v1" % district_path)
		return
	data = parsed
	LookManager.load_preset(look_preset)
	build()
	_environment()


func _process(delta: float) -> void:
	_budget_timer -= delta
	if _drizzle != null:
		var dc: Camera3D = get_viewport().get_camera_3d()
		if dc != null:
			_drizzle.global_position = dc.global_position + Vector3(0.0, 6.0, 0.0)
	if _budget_timer <= 0.0:
		_budget_timer = 0.25
		var cam: Camera3D = get_viewport().get_camera_3d()
		if cam != null:
			LookManager.apply_shadow_budget(cam.global_position)


func spawn_position() -> Vector3:
	return _v3(data.get("spawn", [0, 0, 0]))


## Distance from the street centre line to the facade on `side` ("left"/"right") at depth z.
func facade_offset(side: String, z: float) -> float:
	var at: float = float(data["z_start"])
	for seg: Dictionary in data[side]:
		at -= float(seg["width"])
		if z >= at:
			return float(data["building_line"]) + float(seg.get("setback", 0.0))
	return float(data["building_line"])


func build() -> void:
	_rng.seed = int(data["seed"])
	_body = StaticBody3D.new()
	_body.name = "Collision"
	add_child(_body)
	_ground()
	_side("left", -1.0)
	_side("right", 1.0)
	_ends()
	if data.has("pump"):
		_pump(data["pump"])
	for l: Dictionary in data.get("lamps", []):
		_lamp(l)
	for n: Dictionary in data.get("notices", []):
		_notice(n)
	for c: Dictionary in data.get("clutter", []):
		_clutter(c)
	for r: Dictionary in data.get("railings", []):
		_railing(r)
	for f: Dictionary in data.get("fog_banks", []):
		_fog_bank(f)
	for m: Dictionary in data.get("models", []):
		_model(m)
	if drizzle_enabled:
		_drizzle = Atmosphere.drizzle(self)


# --- environment ---------------------------------------------------------------------------------

func _environment() -> void:
	var world: WorldEnvironment = WorldEnvironment.new()
	world.name = "WorldEnvironment"
	world.environment = Environment.new()
	world.camera_attributes = CameraAttributesPractical.new()
	add_child(world)
	var moon: DirectionalLight3D = DirectionalLight3D.new()
	moon.name = "Moon"
	moon.rotation_degrees = Vector3(-52.0, 24.0, 0.0)
	var m: Dictionary = LookManager.preset.get("moon", {})
	moon.light_color = Color(String(m.get("color", "#9DB4D8")))
	moon.light_energy = float(data.get("moon_energy", m.get("energy", 0.08)))
	moon.shadow_enabled = true
	moon.directional_shadow_max_distance = float(m.get("shadow_max_distance", 60.0))
	add_child(moon)
	if data.has("moonlight"):
		_moonlight(moon, data["moonlight"])
	LookManager.set_district(look_district)
	LookManager.apply_to(world.environment, world.camera_attributes)
	LookManager.set_wetness(LookManager.wetness)
	# this block's own exposure: the shared look preset is the dim starting point
	world.environment.ambient_light_energy = float(data.get("ambient_energy", world.environment.ambient_light_energy))
	world.environment.tonemap_exposure = float(data.get("exposure", world.environment.tonemap_exposure))
	if post_enabled:
		add_child(LookManager.make_post_layer())


## A district's own moon: brighter and placed to rake its fronts and roofs, with a faint shadowless sky fill
## from the other side. Kept out of the volumetric fog so the night does not turn to milk.
func _moonlight(moon: DirectionalLight3D, spec: Dictionary) -> void:
	moon.light_color = Color(String(spec["color"]))
	moon.light_energy = float(spec["energy"])
	moon.rotation_degrees = Vector3(float(spec["pitch"]), float(spec["yaw"]), 0.0)
	moon.light_volumetric_fog_energy = 0.12
	var fill: DirectionalLight3D = DirectionalLight3D.new()
	fill.name = "SkyFill"
	fill.rotation_degrees = Vector3(float(spec["pitch"]) * 0.6, -float(spec["yaw"]), 0.0)
	fill.light_color = moon.light_color
	fill.light_energy = float(spec["fill"])
	fill.light_volumetric_fog_energy = 0.0
	add_child(fill)


# --- street plan ---------------------------------------------------------------------------------

func _ground() -> void:
	var z0: float = float(data["z_end"]) - 10.0  # the lanes beside the far corner run on past the street end
	var z1: float = float(data["z_start"])
	var half: float = float(data["road_half_width"])
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var noise: FastNoiseLite = FastNoiseLite.new()
	noise.seed = int(data["seed"])
	noise.frequency = 0.22
	var x0: float = -20.0
	var step: float = 0.4
	var nx: int = 100
	var nz: int = ceili((z1 - z0) / step)
	for iz: int in nz + 1:
		for ix: int in nx + 1:
			var x: float = x0 + ix * step
			var z: float = z0 + iz * step
			var gutter: float = 1.0 - smoothstep(0.0, 0.7, absf(absf(x) - half + 0.1))
			var rut: float = (1.0 - smoothstep(0.0, 0.35, absf(absf(x) - 1.1))) * 0.25
			var r: float = clampf(0.12 + noise.get_noise_2d(x, z) * 0.7 + gutter * 0.38 + rut, 0.0, 1.0)
			st.set_color(Color(r, 0.0, 0.0))
			st.set_uv(Vector2(x, z))
			st.set_normal(Vector3.UP)
			st.add_vertex(Vector3(x, 0.0, z))
	for iz: int in nz:
		for ix: int in nx:
			var a: int = iz * (nx + 1) + ix
			var c: int = a + nx + 1
			for i: int in [a, a + 1, c, a + 1, c + 1, c]:
				st.add_index(i)
	st.generate_tangents()
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "Setts"
	mi.mesh = st.commit()
	mi.material_override = SETTS
	mi.add_to_group(LookManager.WET_GROUP)
	add_child(mi)
	_collide(Vector3(0, -0.5, (z0 + z1) * 0.5), Vector3(40.0, 1.0, z1 - z0))


func _side(side: String, sx: float) -> void:
	var line: float = float(data["building_line"])
	var half: float = float(data["road_half_width"])
	var kerb: float = float(data["kerb"])
	var z: float = float(data["z_start"])
	var i: int = 0
	for seg: Dictionary in data[side]:
		var w: float = float(seg["width"])
		var mid: float = z - w * 0.5
		var back: float = line + float(seg.get("setback", 0.0))
		var gap: String = String(seg.get("gap", ""))
		if gap != "street":
			var pw: float = back - half
			var c: Vector3 = Vector3(sx * (half + pw * 0.5), kerb * 0.5, mid)
			_box(self, c, Vector3(pw, kerb, w), _worn("pavement", 3, Color(0.27, 0.26, 0.25), 0.8, Color(0.1, 0.1, 0.1)))
			_collide(c, Vector3(pw, kerb, w))
		if gap == "":
			var f: Node3D = _facade("%s_%d" % [side, i], Vector3(sx * back, 0.0, mid), -sx * 90.0)
			_building(f, seg, w - 0.02)
		else:
			# the court or side street ends in a blind house so there is no hole in the world
			var depth: float = float(seg["depth"])
			var f2: Node3D = _facade("%s_%s" % [side, gap], Vector3(sx * (line + depth), 0.0, mid), -sx * 90.0)
			_building(f2, {"storeys": 3, "roof": "pitched", "trade": "house"}, w + 0.6)
			# the neighbours are shallower than the gap: close its sides so nobody gets round behind them
			for edge: float in [z + 0.1, z - w - 0.1]:
				_fence(Vector2(sx * line, edge), Vector2(sx * (line + depth), edge))
			if gap == "court":
				_laundry(sx, mid, w, line)
				# an open door at the end of the court, spilling light on the setts
				_pane(f2, Vector3(0, 1.1, 0.08), Vector2(0.9, 2.2), "shop", Vector2(1, 1))
				_lantern(f2, Vector3(0.55, 2.5, 0.4), 1.3, 6.0)
		z -= w
		i += 1


func _ends() -> void:
	var z0: float = float(data["z_end"])
	var z1: float = float(data["z_start"])
	# The far end is a lit pub on the corner with a dark lane either side, each lane closing on a blind house
	# with a lantern, so the street reads as joining the rest of Soho instead of hitting a wall.
	var far_plan: Array = [
		[-8.7, 7.0, 3, 0.0, "house", "", "", "pitched"],
		[0.0, 6.0, 3, 0.0, "pub", "THE LAMB", "#5A2A2A", "gable"],
		[8.7, 7.0, 4, 0.0, "house", "", "", "parapet"],
	]
	for p: Array in far_plan:
		var f: Node3D = _facade("far_%d" % int(p[0]), Vector3(p[0], 0.0, z0 + float(p[3])), 0.0)
		_building(f, {"storeys": p[2], "roof": p[7], "trade": p[4], "sign": p[5], "paint": p[6]}, p[1])
	for lx: float in [-4.1, 4.1]:
		var lane: Node3D = _facade("lane_%d" % int(lx), Vector3(lx, 0.0, z0 - 9.0), 0.0)
		_building(lane, {"storeys": 3, "roof": "pitched", "trade": "house"}, 2.3)
		_lantern(lane, Vector3(0.0 if lx < 0.0 else 0.0, 2.6, 0.4), 1.0, 6.0)
	for x: float in [-4.0, 4.0]:
		var n: Node3D = _facade("near_%d" % int(x), Vector3(x, 0.0, z1), 180.0)
		_building(n, {"storeys": 3, "roof": "parapet", "trade": "house"}, 8.0)
	# the far lanes, and last the edge of the ground itself
	for x: float in [-5.3, -2.9, 2.9, 5.3]:
		_fence(Vector2(x, z0), Vector2(x, z0 - 10.0))
	for x: float in [-20.0, 20.0]:
		_fence(Vector2(x, z0 - 10.0), Vector2(x, z1))
	for z: float in [z0 - 10.0, z1]:
		_fence(Vector2(-20.0, z), Vector2(20.0, z))


## An unseen wall between two ground points (x, z), along one axis.
func _fence(a: Vector2, b: Vector2) -> void:
	var mid: Vector2 = (a + b) * 0.5
	var run: Vector2 = (b - a).abs()
	_collide(Vector3(mid.x, 3.0, mid.y), Vector3(maxf(run.x, 0.2), 6.0, maxf(run.y, 0.2)))


func _facade(id: String, pos: Vector3, yaw_deg: float) -> Node3D:
	var n: Node3D = Node3D.new()
	n.name = id
	n.position = pos
	n.rotation_degrees.y = yaw_deg
	add_child(n)
	return n


# --- buildings -----------------------------------------------------------------------------------

func _building(f: Node3D, seg: Dictionary, w: float) -> void:
	if seg.has("business"):
		BusinessFront.build(self, f, seg, w)
		return
	var storeys: int = int(seg.get("storeys", 3))
	var h: float = GROUND_STOREY + (storeys - 1) * STOREY
	var brick: Material = BRICK[_rng.randi() % BRICK.size()]
	_box(f, Vector3(0, h * 0.5, -DEPTH * 0.5), Vector3(w, h, DEPTH), brick)
	_collide(f.transform * Vector3(0, h * 0.5, -DEPTH * 0.5), (f.basis * Vector3(w, h, DEPTH)).abs())
	var stone: Material = _worn("stone", 2, Color(0.36, 0.33, 0.28), 0.85, Color(0.2, 0.19, 0.17))
	# string course over the ground floor
	_box(f, Vector3(0, GROUND_STOREY, 0.05), Vector3(w, 0.18, 0.14), stone)
	match String(seg.get("trade", "house")):
		"shop":
			_shopfront(f, seg, w, false)
		"pub":
			_shopfront(f, seg, w, true)
		"shut":
			_shut_front(f, seg, w)
		"brewery":
			_gates(f, seg, w)
		_:
			_house_front(f, w)
	var cols: int = maxi(2, int(w / 2.1))
	for s: int in range(1, storeys):
		var wh: float = 1.7 if s < 3 else 1.35
		var cy: float = GROUND_STOREY + (s - 1) * STOREY + 1.55
		for c: int in cols:
			var cx: float = -w * 0.5 + (c + 0.5) * w / cols
			_sash(f, Vector3(cx, cy, 0.0), Vector2(1.0, wh), upper_kind(0.09, 0.17))
	_roof(f, String(seg.get("roof", "pitched")), w, h, brick)
	var pipe: float = (w * 0.5 - 0.18) * (1.0 if _rng.randf() < 0.5 else -1.0)
	_cyl(f, Vector3(pipe, h * 0.5, 0.09), 0.055, 0.055, h, _iron())


## What is behind an upper window: warm below `warm`, dim below `dim`, else dark; a "night_windows" district
## lights that share of its rooms instead, each in its own way.
func upper_kind(warm: float, dim: float) -> String:
	var roll: float = _rng.randf()
	var lit: float = float(data.get("night_windows", 0.0))
	if lit <= 0.0:
		return "warm" if roll < warm else ("dim" if roll < dim else "dark")
	return NIGHT_ROOMS.keys()[_rng.randi() % NIGHT_ROOMS.size()] if roll < lit else "dark"


func _roof(f: Node3D, kind: String, w: float, h: float, brick: Material) -> void:
	var slate: Material = _wet("slate", Color(0.11, 0.115, 0.135), 0.55)
	var stone: Material = _worn("stone", 2, Color(0.36, 0.33, 0.28), 0.85, Color(0.2, 0.19, 0.17))
	var rise: float = _rng.randf_range(1.5, 2.3)
	match kind:
		"parapet":
			_box(f, Vector3(0, h + 0.35, -0.15), Vector3(w, 0.7, 0.3), brick)
			_box(f, Vector3(0, h + 0.75, -0.15), Vector3(w + 0.05, 0.12, 0.42), stone)
			_prism(f, Vector3(0, h + rise * 0.35, -DEPTH * 0.5 - 0.3), Vector3(DEPTH - 0.8, rise * 0.7, w), 90.0, slate)
		"gable":
			_prism(f, Vector3(0, h + rise * 0.5, -0.16), Vector3(w, rise, 0.32), 0.0, brick)
			_prism(f, Vector3(0, h + rise * 0.5 - 0.04, -DEPTH * 0.5 - 0.16), Vector3(w, rise, DEPTH - 0.32), 0.0, slate)
		_:
			_box(f, Vector3(0, h + 0.06, 0.1), Vector3(w + 0.05, 0.12, 0.3), stone)
			_prism(f, Vector3(0, h + rise * 0.5, -DEPTH * 0.5), Vector3(DEPTH + 0.2, rise, w), 90.0, slate)
	_chimneys(f, w, h, rise, brick)


## A stack with its pots at each end of the roof (the second is sometimes missing).
func _chimneys(f: Node3D, w: float, h: float, rise: float, brick: Material) -> void:
	var pot: Material = _std("pot", Color(0.30, 0.15, 0.10), 0.8)
	for side: float in [-1.0, 1.0]:
		if side > 0.0 and _rng.randf() < 0.35:
			continue
		var top: float = h + rise + _rng.randf_range(0.5, 1.2)
		var c: Vector3 = Vector3(side * (w * 0.5 - 0.3), (h + top) * 0.5, -DEPTH * _rng.randf_range(0.3, 0.6))
		_box(f, c, Vector3(0.55, top - h, 1.3), brick)
		var pots: int = _rng.randi_range(2, 4)
		for p: int in pots:
			_cyl(f, Vector3(c.x, top + 0.2, c.z - 0.45 + p * 0.3), 0.08, 0.11, 0.4, pot)
		if _rng.randf() < smoke_chance:
			Atmosphere.smoke(f, Vector3(c.x, top + 0.45, c.z - 0.45 + _rng.randi_range(0, pots - 1) * 0.3), _rng.randi())


func _sash(f: Node3D, at: Vector3, size: Vector2, kind: String) -> void:
	var stone: Material = _worn("stone", 2, Color(0.36, 0.33, 0.28), 0.85, Color(0.2, 0.19, 0.17))
	var wood: Material = _worn("sash", 0, Color(0.40, 0.38, 0.33), 0.7, Color(0.22, 0.17, 0.11))
	_pane(f, at + Vector3(0, 0, 0.012), size, kind, Vector2(3, 4))
	_box(f, at + Vector3(0, 0, 0.04), Vector3(size.x, 0.05, 0.05), wood)  # meeting rail
	_box(f, at + Vector3(0, -size.y * 0.5 - 0.06, 0.07), Vector3(size.x + 0.24, 0.12, 0.18), stone)
	_box(f, at + Vector3(0, size.y * 0.5 + 0.11, 0.05), Vector3(size.x + 0.24, 0.22, 0.12), stone)
	for sx: float in [-1.0, 1.0]:
		_box(f, at + Vector3(sx * (size.x * 0.5 + 0.035), 0, 0.045), Vector3(0.07, size.y, 0.09), wood)


func _pane(f: Node3D, at: Vector3, size: Vector2, kind: String, panes: Vector2) -> void:
	var variant: int = _rng.randi() % 3
	var key: String = "%s_%d_%d%d" % [kind, variant, int(panes.x), int(panes.y)]
	if not _windows.has(key):
		var m: ShaderMaterial = ShaderMaterial.new()
		m.shader = WINDOW
		m.set_shader_parameter(&"light_on", kind != "dark")
		if NIGHT_ROOMS.has(kind):
			var room: Array = NIGHT_ROOMS[kind]
			m.set_shader_parameter(&"light_energy", room[0])
			m.set_shader_parameter(&"light_color", Color(String(room[1])))
			m.set_shader_parameter(&"curtain", room[2])
			m.set_shader_parameter(&"blind", room[3])
			m.set_shader_parameter(&"cloth_color", Color(String(room[4])))
		else:
			m.set_shader_parameter(&"light_energy", {"warm": 1.5, "dim": 0.45, "shop": 2.2, "dark": 0.0}[kind])
		m.set_shader_parameter(&"panes", panes)
		m.set_shader_parameter(&"seed", float(variant) * 7.31)
		m.set_shader_parameter(&"grime", 0.3 + variant * 0.15)
		m.set_shader_parameter(&"unlit_level", 0.03)
		_windows[key] = m
	var q: QuadMesh = QuadMesh.new()
	q.size = size
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = q
	mi.material_override = _windows[key]
	mi.position = at
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	f.add_child(mi)


func _door(f: Node3D, x: float, paint: Color) -> void:
	var stone: Material = _worn("stone", 2, Color(0.36, 0.33, 0.28), 0.85, Color(0.2, 0.19, 0.17))
	var wood: Material = _worn("door_" + paint.to_html(), 0, paint.darkened(0.25), 0.6, Color(0.20, 0.14, 0.09))
	_box(f, Vector3(x, 1.25, 0.08), Vector3(1.0, 2.3, 0.06), wood)
	for py: float in [0.75, 1.75]:
		_box(f, Vector3(x, py, 0.12), Vector3(0.7, 0.75, 0.02), wood)
	for sx: float in [-1.0, 1.0]:
		_box(f, Vector3(x + sx * 0.6, 1.3, 0.11), Vector3(0.16, 2.6, 0.14), stone)
	_box(f, Vector3(x, 2.68, 0.13), Vector3(1.5, 0.18, 0.2), stone)
	_box(f, Vector3(x, 0.07, 0.22), Vector3(1.3, 0.14, 0.4), stone)
	_box(f, Vector3(x + 0.32, 1.2, 0.14), Vector3(0.07, 0.07, 0.05), _std("brass", Color(0.45, 0.33, 0.12), 0.35, 0.8))


func _house_front(f: Node3D, w: float) -> void:
	var stucco: Material = _worn("stucco", 1, Color(0.30, 0.28, 0.24), 0.9, Color(0.30, 0.15, 0.10))
	_box(f, Vector3(0, GROUND_STOREY * 0.5, 0.03), Vector3(w, GROUND_STOREY, 0.06), stucco)
	_box(f, Vector3(0, 0.3, 0.07), Vector3(w, 0.6, 0.04), _std("plinth", Color(0.10, 0.09, 0.08), 0.7))
	var door_x: float = -w * 0.5 + 1.2
	_door(f, door_x, Color(["#3E5A46", "#2C3446", "#3A2620"][_rng.randi() % 3]))
	var x: float = door_x + 2.0
	while x < w * 0.5 - 0.8:
		_sash(f, Vector3(x, 1.8, 0.06), Vector2(1.0, 1.6), "dim" if _rng.randf() < 0.15 else "dark")
		x += 2.0


func _shopfront(f: Node3D, seg: Dictionary, w: float, pub: bool) -> void:
	var paint: Color = Color(String(seg.get("paint", "#3E5A46")))
	var wood: Material = _worn("paint_" + paint.to_html(), 0, paint, 0.45, Color(0.22, 0.16, 0.10))
	var door_x: float = -w * 0.5 + 0.95
	_box(f, Vector3(0, GROUND_STOREY * 0.5, 0.025), Vector3(w, GROUND_STOREY, 0.05), wood)
	_door(f, door_x, paint)
	var win_x0: float = door_x + 0.85
	var win_x1: float = w * 0.5 - 0.25
	var ww: float = win_x1 - win_x0
	var cx: float = (win_x0 + win_x1) * 0.5
	_pane(f, Vector3(cx, 1.65, 0.056), Vector2(ww, 1.8), "shop", Vector2(maxf(2.0, roundf(ww / 0.55)), 3))
	_window_stock(f, cx, ww)
	_box(f, Vector3(cx, 0.4, 0.12), Vector3(ww + 0.12, 0.72, 0.16), wood)  # stall riser
	_box(f, Vector3(cx, 0.8, 0.13), Vector3(ww + 0.2, 0.08, 0.22), wood)
	for x: float in [-w * 0.5 + 0.12, win_x0 - 0.1, w * 0.5 - 0.12]:
		_box(f, Vector3(x, 1.35, 0.13), Vector3(0.2, 2.7, 0.18), wood)
	_box(f, Vector3(0, 2.92, 0.14), Vector3(w - 0.1, 0.5, 0.2), wood)  # fascia
	_box(f, Vector3(0, 3.22, 0.18), Vector3(w - 0.02, 0.1, 0.32), wood)  # cornice
	_sign(f, String(seg.get("sign", "")), Vector3(0, 2.92, 0.246), w - 0.7, 0.3, Color(0.82, 0.70, 0.42))
	var glow: OmniLight3D = OmniLight3D.new()
	glow.name = "ShopGlow"
	glow.position = Vector3(cx, 1.7, 0.9)
	glow.light_color = Color("#E08A3A") if pub else Color("#FFB45A")
	glow.light_energy = 1.1 if pub else 0.6
	glow.omni_range = 5.5 if pub else 4.0
	glow.light_volumetric_fog_energy = 1.4
	f.add_child(glow)
	if pub:
		var iron: Material = _iron()
		_box(f, Vector3(w * 0.5 - 0.6, 4.35, 0.5), Vector3(0.05, 0.05, 1.0), iron)
		_box(f, Vector3(w * 0.5 - 0.6, 3.9, 0.65), Vector3(0.07, 0.8, 0.65), wood)


func _window_stock(f: Node3D, cx: float, ww: float) -> void:
	var dark: Material = _std("stock", Color(0.05, 0.035, 0.025), 0.6)
	for y: float in [0.86, 1.52]:
		if y > 1.0:
			_box(f, Vector3(cx, y, 0.075), Vector3(ww, 0.035, 0.03), dark)
		var x: float = cx - ww * 0.5 + 0.15
		while x < cx + ww * 0.5 - 0.15:
			var h: float = _rng.randf_range(0.1, 0.42)
			var r: float = _rng.randf_range(0.04, 0.11)
			if _rng.randf() < 0.5:
				_cyl(f, Vector3(x, y + h * 0.5, 0.07), r * 0.45, r, h, dark, 8)
			else:
				_box(f, Vector3(x, y + h * 0.35, 0.07), Vector3(r * 2.2, h * 0.7, 0.02), dark)
			x += _rng.randf_range(0.2, 0.5)


func _shut_front(f: Node3D, seg: Dictionary, w: float) -> void:
	var paint: Color = Color(String(seg.get("paint", "#4A4438")))
	var wood: Material = _worn("paintd_" + paint.to_html(), 0, paint, 0.8, Color(0.22, 0.16, 0.10), 0.9)
	_box(f, Vector3(0, GROUND_STOREY * 0.5, 0.025), Vector3(w, GROUND_STOREY, 0.05), wood)
	_door(f, -w * 0.5 + 0.95, paint)
	var x: float = -w * 0.5 + 2.0
	var board: Material = _worn("shutter", 0, Color(0.17, 0.13, 0.09), 0.85, Color(0.14, 0.10, 0.07), 0.9)
	while x < w * 0.5 - 0.3:
		_box(f, Vector3(x, 1.5, 0.1), Vector3(0.4, 2.3, 0.07), board)
		x += 0.44
	_box(f, Vector3(0.6, 1.6, 0.15), Vector3(w * 0.55, 0.09, 0.03), _iron())
	_box(f, Vector3(0, 2.92, 0.14), Vector3(w - 0.1, 0.45, 0.16), wood)
	_sign(f, String(seg.get("sign", "")), Vector3(0, 2.92, 0.226), w - 1.0, 0.26, Color(0.45, 0.41, 0.33))
	# lime-wash cross on the door of a stricken house
	var lime: Material = _std("lime", Color(0.70, 0.68, 0.58), 0.95)
	for a: float in [45.0, -45.0]:
		var bar: MeshInstance3D = _box(f, Vector3(-w * 0.5 + 0.95, 1.55, 0.145), Vector3(0.09, 0.75, 0.005), lime)
		bar.rotation_degrees.z = a


func _gates(f: Node3D, seg: Dictionary, w: float) -> void:
	var stone: Material = _worn("stone", 2, Color(0.36, 0.33, 0.28), 0.85, Color(0.2, 0.19, 0.17))
	var plank: Material = _worn("plank", 0, Color(0.15, 0.10, 0.07), 0.75, Color(0.12, 0.08, 0.05), 0.8)
	var gw: float = minf(4.4, w - 1.5)
	var n: int = int(gw / 0.3)
	for i: int in n:
		_box(f, Vector3(-gw * 0.5 + (i + 0.5) * gw / n, 1.35, 0.07), Vector3(gw / n - 0.02, 2.7, 0.08), plank)
	for y: float in [0.5, 2.2]:
		_box(f, Vector3(0, y, 0.12), Vector3(gw, 0.1, 0.03), _iron())
	for sx: float in [-1.0, 1.0]:
		_box(f, Vector3(sx * (gw * 0.5 + 0.2), 1.5, 0.14), Vector3(0.4, 3.0, 0.28), stone)
		_sash(f, Vector3(sx * (w * 0.5 - 0.9), 1.8, 0.0), Vector2(0.9, 1.4), "dark")
	_box(f, Vector3(0, 2.95, 0.16), Vector3(gw + 0.8, 0.45, 0.32), stone)
	_sign(f, String(seg.get("sign", "")), Vector3(0, 2.95, 0.326), gw, 0.32, Color(0.10, 0.07, 0.05))
	_lantern(f, Vector3(gw * 0.5 + 0.2, 2.55, 0.5), 1.1, 5.0)


func _sign(f: Node3D, text: String, at: Vector3, max_w: float, height: float, col: Color) -> void:
	if text == "":
		return
	var l: Label3D = Label3D.new()
	l.text = text
	l.font_size = 64
	l.outline_size = 0
	l.pixel_size = minf(height / 64.0, max_w / (text.length() * 40.0))
	l.modulate = col
	l.shaded = true
	l.position = at
	f.add_child(l)


## A small wall lantern: bracket, glowing glass and an unshadowed warm light.
func _lantern(f: Node3D, at: Vector3, energy: float, reach: float) -> void:
	_box(f, at + Vector3(0, 0.16, -0.2), Vector3(0.03, 0.03, 0.45), _iron())
	_box(f, at + Vector3(0, 0.13, 0), Vector3(0.2, 0.05, 0.2), _iron())
	if not _mats.has("flame"):
		var m: StandardMaterial3D = StandardMaterial3D.new()
		m.albedo_color = Color("#FFB45A")
		m.emission_enabled = true
		m.emission = Color("#FFB45A")
		m.emission_energy_multiplier = 2.0
		_mats["flame"] = m
	_cyl(f, at, 0.09, 0.05, 0.2, _mats["flame"], 4)
	var l: OmniLight3D = OmniLight3D.new()
	l.name = "WallLantern"
	l.position = at + Vector3(0, -0.05, 0.12)
	l.light_color = Color("#FFB45A")
	l.light_energy = energy
	l.omni_range = reach
	l.light_volumetric_fog_energy = 1.5
	f.add_child(l)


# --- dressing ------------------------------------------------------------------------------------

func _lamp(spec: Dictionary) -> void:
	var lamp: Node3D = GAS_LAMP.instantiate() as Node3D
	lamp.set("lit", bool(spec.get("lit", true)))
	lamp.position = _v3(spec["pos"])
	add_child(lamp)
	var tune: Dictionary = data.get("lamp", {})
	lamp.set("energy", float(tune.get("energy", lamp.get("energy"))))
	(lamp.get_node("Light") as OmniLight3D).omni_range = float(tune.get("range", lamp.get("light_range")))
	_collide(lamp.position + Vector3(0, 1.5, 0), Vector3(0.24, 3.0, 0.24))


func _pump(spec: Dictionary) -> void:
	var p: Node3D = Node3D.new()
	p.name = "Pump"
	p.position = _v3(spec["pos"])
	p.rotation_degrees.y = float(spec.get("yaw", 0.0))
	add_child(p)
	if HeroProp.spawn(p, "pump") == null:
		_pump_standin(p)
	_collide(p.position + Vector3(0, 0.9, 0), Vector3(0.55, 1.8, 0.55))


## Code-built pump, used only if the Meshy model is missing.
func _pump_standin(p: Node3D) -> void:
	var iron: Material = _std("pump", Color(0.09, 0.12, 0.13), 0.3, 0.55)
	var slab: Material = _worn("pavement", 3, Color(0.27, 0.26, 0.25), 0.8, Color(0.1, 0.1, 0.1))
	_box(p, Vector3(0, -0.05, 0.15), Vector3(1.5, 0.1, 1.5), slab)
	_cyl(p, Vector3(0, 0.14, 0), 0.22, 0.27, 0.28, iron, 8)
	_cyl(p, Vector3(0, 0.82, 0), 0.14, 0.18, 1.1, iron, 8)
	_cyl(p, Vector3(0, 1.4, 0), 0.2, 0.2, 0.1, iron, 8)
	_cyl(p, Vector3(0, 1.58, 0), 0.06, 0.17, 0.26, iron, 8)
	_box(p, Vector3(0, 1.76, 0), Vector3(0.09, 0.11, 0.09), iron)
	_box(p, Vector3(0, 1.0, 0.26), Vector3(0.09, 0.09, 0.3), iron)  # spout
	_box(p, Vector3(0, 0.93, 0.39), Vector3(0.09, 0.13, 0.08), iron)
	var handle: MeshInstance3D = _box(p, Vector3(0.3, 1.08, -0.05), Vector3(0.05, 0.82, 0.05), iron)
	handle.rotation_degrees.z = -34.0
	_box(p, Vector3(0.17, 1.32, -0.05), Vector3(0.18, 0.06, 0.06), iron)


func _notice(spec: Dictionary) -> void:
	var side: String = String(spec["side"])
	var sx: float = -1.0 if side == "left" else 1.0
	var z: float = float(spec["z"])
	var f: Node3D = _facade("notice_%s_%d" % [side, int(z * 10.0)], Vector3(sx * (facade_offset(side, z) - 0.17), 0.0, z), -sx * 90.0)
	var y: float = _rng.randf_range(1.45, 1.7)
	var paper: MeshInstance3D = _box(f, Vector3(0, y, 0), Vector3(0.56, 0.74, 0.012), _std("paper", Color(0.52, 0.47, 0.36), 0.95))
	paper.rotation_degrees.z = _rng.randf_range(-3.0, 3.0)
	var l: Label3D = Label3D.new()
	l.text = String(spec["text"])
	l.font_size = 40
	l.outline_size = 0
	l.pixel_size = 0.0014
	l.width = 370.0
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.modulate = Color(0.06, 0.045, 0.03)
	l.shaded = true
	l.position = Vector3(0, y, 0.01)
	l.rotation = paper.rotation
	f.add_child(l)


func _clutter(spec: Dictionary) -> void:
	var n: Node3D = Node3D.new()
	n.name = "%s_%d" % [spec["kind"], get_child_count()]
	n.position = _v3(spec["pos"])
	n.rotation_degrees.y = float(spec.get("yaw", 0.0))
	add_child(n)
	var wood: Material = _worn("barrelwood", 0, Color(0.20, 0.13, 0.08), 0.7, Color(0.15, 0.10, 0.06), 0.7)
	var size: Vector3 = Vector3.ZERO
	match String(spec["kind"]):
		"barrel":
			_cyl(n, Vector3(0, 0.24, 0), 0.34, 0.27, 0.48, wood)
			_cyl(n, Vector3(0, 0.71, 0), 0.27, 0.34, 0.46, wood)
			for y: float in [0.12, 0.42, 0.54, 0.84]:
				_cyl(n, Vector3(0, y, 0), 0.34 if y > 0.3 and y < 0.7 else 0.31, 0.34 if y > 0.3 and y < 0.7 else 0.31, 0.045, _iron())
			size = Vector3(0.68, 0.95, 0.68)
		"crate":
			_box(n, Vector3(0, 0.28, 0), Vector3(0.7, 0.56, 0.55), wood)
			for y: float in [0.06, 0.5]:
				_box(n, Vector3(0, y, 0), Vector3(0.74, 0.07, 0.59), _std("batten", Color(0.12, 0.08, 0.05), 0.8))
			size = Vector3(0.74, 0.56, 0.59)
		"sack":
			var sack: Material = _std("sack", Color(0.27, 0.22, 0.14), 0.95)
			for i: int in 3:
				var s: MeshInstance3D = _sphere(n, Vector3(0.05 * i - 0.05, 0.18 + 0.1 * (i / 2), 0.34 * (i % 2) - 0.1), 0.28, sack)
				s.scale = Vector3(0.9, 0.7, 1.0)
			size = Vector3(0.6, 0.5, 0.8)
		"bucket":
			_cyl(n, Vector3(0, 0.15, 0), 0.17, 0.12, 0.3, wood)
			_cyl(n, Vector3(0, 0.27, 0), 0.175, 0.17, 0.03, _iron())
		"barrow":
			_box(n, Vector3(0, 0.55, 0), Vector3(0.8, 0.08, 1.2), wood)
			for sx: float in [-1.0, 1.0]:
				var wheel: MeshInstance3D = _cyl(n, Vector3(sx * 0.47, 0.36, 0.1), 0.36, 0.36, 0.06, wood)
				wheel.rotation_degrees.z = 90.0
				_box(n, Vector3(sx * 0.3, 0.62, 0.85), Vector3(0.06, 0.06, 0.8), wood)
				_box(n, Vector3(sx * 0.35, 0.68, 0), Vector3(0.05, 0.2, 1.2), wood)
			_box(n, Vector3(0, 0.27, -0.5), Vector3(0.06, 0.5, 0.06), wood)
			size = Vector3(1.0, 0.8, 1.3)
	if size != Vector3.ZERO:
		var basis_abs: Vector3 = (n.basis * size).abs()
		_collide(n.position + Vector3(0, size.y * 0.5, 0), Vector3(maxf(basis_abs.x, size.x), size.y, maxf(basis_abs.z, size.z)))


func _railing(spec: Dictionary) -> void:
	var side: String = String(spec["side"])
	var sx: float = -1.0 if side == "left" else 1.0
	var z0: float = float(spec["z_from"])
	var z1: float = float(spec["z_to"])
	var x: float = sx * (facade_offset(side, (z0 + z1) * 0.5) - 0.55)
	var len_m: float = z0 - z1
	var iron: Material = _iron()
	var n: int = int(len_m / 0.14)
	for i: int in n + 1:
		var z: float = z0 - i * len_m / n
		_cyl(self, Vector3(x, 0.6, z), 0.012, 0.012, 1.0, iron, 5)
		_sphere(self, Vector3(x, 1.13, z), 0.025, iron)
	for y: float in [0.25, 1.0]:
		_box(self, Vector3(x, y, (z0 + z1) * 0.5), Vector3(0.035, 0.04, len_m), iron)
	_collide(Vector3(x, 0.65, (z0 + z1) * 0.5), Vector3(0.1, 1.1, len_m))


func _laundry(sx: float, mid: float, w: float, line: float) -> void:
	var cloth: Material = _std("linen", Color(0.46, 0.45, 0.40), 0.95)
	for row: int in 2:
		var x: float = sx * (line + 1.5 + row * 3.0)
		var y: float = 3.6 + row * 0.7
		_box(self, Vector3(x, y, mid), Vector3(0.015, 0.015, w), _iron())
		for i: int in 3:
			var s: float = _rng.randf_range(0.35, 0.8)
			_box(self, Vector3(x, y - s * 0.5, mid - w * 0.32 + i * w * 0.32), Vector3(0.015, s, 0.4), cloth)


func _fog_bank(spec: Dictionary) -> void:
	var v: FogVolume = FogVolume.new()
	v.size = _v3(spec["size"])
	v.position = _v3(spec["pos"])
	var m: FogMaterial = FogMaterial.new()
	m.density = float(spec["density"])
	m.albedo = Color(String(LookManager.preset.get("palette", {}).get("fog_body", "#6E7F86")))
	m.edge_fade = 0.6
	v.material = m
	add_child(v)


# --- primitives ----------------------------------------------------------------------------------

## A parked GLB (cab, cart) with one collision box around its meshes. Yaw is in degrees.
func _model(spec: Dictionary) -> void:
	var node: Node3D = (load(String(spec["path"])) as PackedScene).instantiate()
	node.name = String(spec["name"])
	node.position = _v3(spec["pos"])
	node.rotation_degrees.y = float(spec.get("yaw", 0.0))
	add_child(node)
	var bounds: AABB = AABB()
	for mi: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		var xf: Transform3D = mi.transform
		var up: Node = mi.get_parent()
		while up != self:
			xf = (up as Node3D).transform * xf
			up = up.get_parent()
		var box: AABB = xf * mi.get_aabb()
		bounds = box if bounds.size == Vector3.ZERO else bounds.merge(box)
	_collide(bounds.get_center(), bounds.size)


static func _v3(a: Array) -> Vector3:
	return Vector3(float(a[0]), float(a[1]), float(a[2]))


func _collide(center: Vector3, size: Vector3) -> void:
	var cs: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	cs.shape = box
	cs.position = center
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


func _prism(parent: Node3D, at: Vector3, size: Vector3, yaw_deg: float, mat: Material) -> void:
	var m: PrismMesh = PrismMesh.new()
	m.size = size
	_mesh(parent, m, at, mat).rotation_degrees.y = yaw_deg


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


func _wet(key: String, col: Color, rough: float) -> Material:
	if not _mats.has(key):
		var m: ShaderMaterial = ShaderMaterial.new()
		m.shader = WET
		m.set_shader_parameter(&"albedo_color", col)
		m.set_shader_parameter(&"roughness", rough)
		m.set_shader_parameter(&"use_vertex_puddles", false)
		m.set_shader_parameter(&"puddle_noise", 0.2)
		_mats[key] = m
	return _mats[key]
