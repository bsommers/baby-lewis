extends Node3D
## Look-dev test street (W1-F): procedural brick terraces, wet setts with painted puddles, 6 gas lamps,
## fog banks, a Thames strip and a capsule "Clara". Applies the victorian-gaslight look via LookManager.
## Camera bookmarks: street_wide, lamp_close, character_mid, river. Pick one with the user arg
## `--bookmark=<name>` (tools/shot.sh ... --user-arg --bookmark=river) or `bookmark` below.

const BRICK: Array[String] = [
	"res://vfx/materials/victorian/brick_sooted.tres",
	"res://vfx/materials/victorian/brick_red_sooted.tres",
]
const SETTS: String = "res://vfx/materials/victorian/setts_wet.tres"
const WIN_WARM: String = "res://vfx/materials/victorian/window_warm.tres"
const WIN_DARK: String = "res://vfx/materials/victorian/window_dark.tres"
const WET_SHADER: String = "res://vfx/shaders/victorian/wet_surface.gdshader"

## camera name -> [position, look-at target]
const BOOKMARKS: Dictionary = {
	"street_wide": [Vector3(-1.2, 2.3, 16.0), Vector3(0.6, 2.4, -20.0)],
	"lamp_close": [Vector3(2.0, 2.4, 3.6), Vector3(4.2, 3.0, 0.0)],
	"character_mid": [Vector3(-0.6, 1.55, 6.2), Vector3(1.0, 1.3, 2.6)],
	"river": [Vector3(-2.5, 1.9, -41.5), Vector3(1.5, -1.0, -49.0)],
}

@export var bookmark: String = "street_wide"
@export var preset: String = "victorian-gaslight"
@export var district: String = "soho"
@export var post_enabled: bool = true
@export var build_on_ready: bool = true

@onready var world_env: WorldEnvironment = $WorldEnvironment
@onready var bookmarks: Node3D = $Bookmarks

var _budget_timer: float = 0.0


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--bookmark="):
			bookmark = a.get_slice("=", 1)
	if build_on_ready:
		build()
	_place_bookmarks()
	var moon: DirectionalLight3D = get_node_or_null("Moon") as DirectionalLight3D
	if moon != null:
		moon.rotation_degrees = Vector3(-50.0, 30.0, 0.0)
	if world_env.environment == null:
		world_env.environment = Environment.new()
	if world_env.camera_attributes == null:
		world_env.camera_attributes = CameraAttributesPractical.new()
	LookManager.load_preset(preset)
	LookManager.set_district(district)
	LookManager.apply_to(world_env.environment, world_env.camera_attributes)
	LookManager.set_wetness(LookManager.wetness)
	if post_enabled:
		add_child(LookManager.make_post_layer())
	use_bookmark(bookmark)


func _process(delta: float) -> void:
	_budget_timer -= delta
	if _budget_timer <= 0.0:
		_budget_timer = 0.25
		var cam: Camera3D = get_viewport().get_camera_3d()
		if cam != null:
			LookManager.apply_shadow_budget(cam.global_position)


func use_bookmark(id: String) -> bool:
	var cam: Camera3D = bookmarks.get_node_or_null(NodePath(id)) as Camera3D
	if cam == null:
		push_warning("lookdev: unknown bookmark %s" % id)
		return false
	cam.make_current()
	LookManager.apply_shadow_budget(cam.global_position)
	return true


func _place_bookmarks() -> void:
	for id: String in BOOKMARKS:
		var cam: Camera3D = bookmarks.get_node_or_null(NodePath(id)) as Camera3D
		if cam == null:
			continue
		var p: Array = BOOKMARKS[id]
		cam.position = p[0]
		cam.look_at_from_position(p[0], p[1], Vector3.UP)


# --- procedural street ---------------------------------------------------------------------------

func build() -> void:
	var root: Node3D = Node3D.new()
	root.name = "Generated"
	add_child(root)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 1854
	root.add_child(_ground())
	for side: float in [-1.0, 1.0]:
		root.add_child(_box("Pavement%d" % int(side), Vector3(side * 4.6, 0.075, -12.0), Vector3(1.6, 0.15, 64.0),
			_wet_mat(Color(0.30, 0.29, 0.28), 0.8)))
		var z: float = 20.0
		var i: int = 0
		while z > -42.0:
			var w: float = rng.randf_range(6.0, 9.0)
			var storeys: int = rng.randi_range(3, 4)
			var h: float = storeys * 3.3
			var depth: float = rng.randf_range(7.0, 10.0)
			var cx: float = side * (5.4 + depth * 0.5)
			var cz: float = z - w * 0.5
			_terrace(root, "House_%d_%d" % [int(side), i], Vector3(cx, 0.0, cz), Vector3(depth, h, w - 0.05), side, storeys, rng)
			z -= w
			i += 1
	_river(root)


func _ground() -> MeshInstance3D:
	# Setts carriageway with painted puddles (vertex colour R) concentrated in the gutters and ruts.
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var noise: FastNoiseLite = FastNoiseLite.new()
	noise.seed = 7
	noise.frequency = 0.25
	var x0: float = -12.0
	var z0: float = -44.0
	var step: float = 0.5
	var nx: int = 48
	var nz: int = 140
	for iz: int in nz + 1:
		for ix: int in nx + 1:
			var x: float = x0 + ix * step
			var z: float = z0 + iz * step
			var gutter: float = 1.0 - smoothstep(0.0, 0.8, absf(absf(x) - 3.6))
			var rut: float = (1.0 - smoothstep(0.0, 0.4, absf(absf(x) - 1.2))) * 0.35
			var r: float = clampf(0.25 + noise.get_noise_2d(x, z) * 0.6 + gutter * 0.45 + rut, 0.0, 1.0)
			st.set_color(Color(r, 0.0, 0.0))
			st.set_uv(Vector2(x, z))
			st.set_normal(Vector3.UP)
			st.add_vertex(Vector3(x, -0.02 * gutter, z))
	for iz: int in nz:
		for ix: int in nx:
			var a: int = iz * (nx + 1) + ix
			var b: int = a + 1
			var c: int = a + nx + 1
			var d: int = c + 1
			st.add_index(a); st.add_index(b); st.add_index(c)
			st.add_index(b); st.add_index(d); st.add_index(c)
	st.generate_tangents()
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "Setts"
	mi.mesh = st.commit()
	mi.material_override = load(SETTS) as Material
	mi.add_to_group(LookManager.WET_GROUP)
	return mi


func _terrace(root: Node3D, id: String, base: Vector3, size: Vector3, side: float, storeys: int,
		rng: RandomNumberGenerator) -> void:
	var brick: Material = load(BRICK[rng.randi() % BRICK.size()]) as Material
	var body: MeshInstance3D = _box(id, base + Vector3(0, size.y * 0.5, 0), size, brick)
	root.add_child(body)
	# Stucco ground floor, proud of the brick by 5 cm.
	var stucco: StandardMaterial3D = StandardMaterial3D.new()
	stucco.albedo_color = Color(0.36, 0.34, 0.30)
	stucco.roughness = 0.8
	root.add_child(_box(id + "_Stucco", base + Vector3(-side * 0.05, 1.6, 0), Vector3(size.x, 3.2, size.z), stucco))
	# Wet slate roof slab and a chimney stack.
	root.add_child(_box(id + "_Roof", base + Vector3(0, size.y + 0.1, 0), Vector3(size.x + 0.3, 0.2, size.z + 0.1),
		_wet_mat(Color(0.12, 0.12, 0.14), 0.6)))
	root.add_child(_box(id + "_Chimney", base + Vector3(side * 1.5, size.y + 1.0, size.z * 0.3),
		Vector3(0.9, 1.8, 1.6), brick))
	# Sash windows on the street facade (facade plane x = base.x - side * size.x/2).
	var fx: float = base.x - side * (size.x * 0.5 + 0.01)
	var cols: int = maxi(2, int(size.z / 2.6))
	for s: int in range(1, storeys):
		for c: int in cols:
			var wz: float = base.z - size.z * 0.5 + (c + 0.5) * size.z / cols
			var warm: bool = rng.randf() < 0.3
			var q: MeshInstance3D = MeshInstance3D.new()
			q.name = "%s_Win%d_%d" % [id, s, c]
			var qm: QuadMesh = QuadMesh.new()
			qm.size = Vector2(1.0, 1.7)
			q.mesh = qm
			q.material_override = load(WIN_WARM if warm else WIN_DARK) as Material
			q.position = Vector3(fx, s * 3.3 + 1.0, wz)
			q.rotation.y = -side * PI * 0.5
			q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(q)


func _river(root: Node3D) -> void:
	# Quay wall, mud bed, piles and the water strip itself.
	var brick: Material = load(BRICK[0]) as Material
	root.add_child(_box("QuayWall", Vector3(0, -1.2, -43.5), Vector3(40.0, 2.6, 1.0), brick))
	var mud: StandardMaterial3D = StandardMaterial3D.new()
	mud.albedo_color = Color(0.12, 0.13, 0.10)
	mud.roughness = 0.35
	root.add_child(_box("Mud", Vector3(0, -3.0, -56.0), Vector3(60.0, 1.0, 24.0), mud))
	var pile_mat: StandardMaterial3D = StandardMaterial3D.new()
	pile_mat.albedo_color = Color(0.16, 0.12, 0.09)
	pile_mat.roughness = 0.9
	for i: int in 7:
		var p: MeshInstance3D = MeshInstance3D.new()
		var cm: CylinderMesh = CylinderMesh.new()
		cm.top_radius = 0.18
		cm.bottom_radius = 0.2
		cm.height = 4.0
		p.mesh = cm
		p.material_override = pile_mat
		p.name = "Pile%d" % i
		p.position = Vector3(-6.0 + i * 2.2, -1.2, -47.0 - (i % 2) * 1.5)
		root.add_child(p)
	var water: MeshInstance3D = $Water
	if water != null:
		water.add_to_group(LookManager.WET_GROUP)


func _box(id: String, pos: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = id
	var bm: BoxMesh = BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.add_to_group(LookManager.WET_GROUP)
	return mi


func _wet_mat(c: Color, rough: float) -> ShaderMaterial:
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = load(WET_SHADER) as Shader
	m.set_shader_parameter(&"albedo_color", c)
	m.set_shader_parameter(&"roughness", rough)
	m.set_shader_parameter(&"use_vertex_puddles", false)
	m.set_shader_parameter(&"puddle_noise", 0.25)
	m.set_shader_parameter(&"procedural_setts", 0.0)
	return m
