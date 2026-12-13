class_name ClueProp
extends Node3D
## The visible object behind a street ClueSpot, built from primitives. Room spots need none: room_builder
## already draws their props (meta "spot"). Positions are in the location scene's space, against the district's
## facades and pavements; local +Z is the face the player reads.

## spot id -> [origin, yaw degrees]
const PLACES: Dictionary = {
	"sick_list": [Vector3(-7.92, 1.5, -2.1), 90.0],
	"surgeon_note": [Vector3(-8.0, 1.4, -15.2), 90.0],
	"refreshment_table": [Vector3(-7.4, 0.12, -7.8), 90.0],
	"dropped_tin": [Vector3(-6.6, 0.12, -9.0), 25.0],
	"cart_seals": [Vector3(5.1, 0.1, -15.7), -90.0],
	"gate_book": [Vector3(3.45, 0.1, -1.5), -90.0],
}

var spot_id: String = ""


static func make(id: String) -> ClueProp:
	if not PLACES.has(id):
		return null
	var p: ClueProp = ClueProp.new()
	p.name = "Prop_" + id
	p.spot_id = id
	p.position = PLACES[id][0]
	p.rotation_degrees.y = float(PLACES[id][1])
	return p


func _ready() -> void:
	match spot_id:
		"sick_list":
			_board(Vector2(0.75, 0.95), "DIVISION SICK-LIST\n\nSEIZED AFTER FOUR\n41 MEMBERS\n\nWATER AND SEWERS BILL\nDIVIDES AT NINE")
		"surgeon_note":
			_board(Vector2(0.36, 0.44), "DR PHARIZON\n\nNO CRAMPS.\nNOT ASIATIC\nCHOLERA.")
		"refreshment_table":
			_table()
		"dropped_tin":
			_tin()
		"cart_seals":
			_churns()
		"gate_book":
			_gate_book()


func _board(size: Vector2, text: String) -> void:
	var wood: StandardMaterial3D = _mat(Color(0.16, 0.11, 0.07), 0.8)
	_box(Vector3(0, 0, 0.0), Vector3(size.x + 0.08, size.y + 0.08, 0.03), wood)
	_box(Vector3(0, 0, 0.02), Vector3(size.x, size.y, 0.012), _paper())
	_box(Vector3(0, size.y * 0.5 - 0.03, 0.035), Vector3(0.035, 0.035, 0.015), _mat(Color(0.6, 0.05, 0.04), 0.4))
	_text(Vector3(0, 0, 0.03), text, size.x - 0.06)


func _table() -> void:
	var cloth: StandardMaterial3D = _mat(Color(0.62, 0.6, 0.55), 0.9)
	_box(Vector3(0, 0.74, 0), Vector3(1.25, 0.06, 0.62), cloth)
	_box(Vector3(0, 0.62, 0.305), Vector3(1.25, 0.2, 0.012), cloth)
	for x: float in [-0.54, 0.54]:
		for z: float in [-0.23, 0.23]:
			_box(Vector3(x, 0.36, z), Vector3(0.06, 0.72, 0.06), _mat(Color(0.14, 0.09, 0.05), 0.7))
	_box(Vector3(0.1, 0.785, 0.02), Vector3(0.6, 0.025, 0.36), _silver())
	var choc: StandardMaterial3D = _mat(Color(0.23, 0.12, 0.06), 0.35)
	for i: int in 14:
		if i in [3, 4, 9, 12]:
			continue  # already eaten
		_box(Vector3(-0.13 + (i % 7) * 0.075, 0.815, -0.06 + (i / 7) * 0.13), Vector3(0.05, 0.032, 0.085), choc)
	_cyl(Vector3(-0.42, 0.83, -0.05), 0.045, 0.11, _mat(Color(0.72, 0.7, 0.66), 0.25))
	_collide(Vector3(0, 0.4, 0), Vector3(1.25, 0.8, 0.62))


func _tin() -> void:
	var silver: StandardMaterial3D = _silver()
	_cyl(Vector3(0, 0.03, 0), 0.11, 0.06, silver)
	_cyl(Vector3(0.19, 0.008, 0.03), 0.115, 0.016, silver)
	_cyl(Vector3(0, 0.062, 0), 0.085, 0.006, _mat(Color(0.5, 0.08, 0.06), 0.5))
	var choc: StandardMaterial3D = _mat(Color(0.23, 0.12, 0.06), 0.35)
	for at: Vector2 in [Vector2(-0.18, 0.08), Vector2(-0.24, -0.05), Vector2(0.06, 0.2), Vector2(-0.08, -0.19)]:
		_cyl(Vector3(at.x, 0.012, at.y), 0.035, 0.022, choc)


func _churns() -> void:
	var tin: StandardMaterial3D = _mat(Color(0.36, 0.38, 0.4), 0.35, 0.7)
	var cord: StandardMaterial3D = _mat(Color(0.55, 0.07, 0.05), 0.7)
	var lead: StandardMaterial3D = _mat(Color(0.55, 0.57, 0.6), 0.45, 0.85)
	for x: float in [-0.3, 0.3]:
		_cyl(Vector3(x, 0.32, 0), 0.22, 0.64, tin)
		_cyl(Vector3(x, 0.72, 0), 0.13, 0.18, tin)
		_cyl(Vector3(x, 0.84, 0), 0.17, 0.07, tin)
		_cyl(Vector3(x, 0.77, 0), 0.14, 0.016, cord)
		_box(Vector3(x, 0.69, 0.15), Vector3(0.012, 0.16, 0.012), cord)
		_cyl(Vector3(x, 0.6, 0.23), 0.045, 0.018, lead).rotation_degrees.x = 90.0
	# The carter's lantern, set down on the far churn: the yard gap has no lamp of its own.
	var glow: StandardMaterial3D = _mat(Color(1.0, 0.7, 0.3), 0.4)
	glow.emission_enabled = true
	glow.emission = Color(1.0, 0.65, 0.25)
	glow.emission_energy_multiplier = 2.5
	_box(Vector3(-0.3, 0.96, 0), Vector3(0.09, 0.14, 0.09), glow)
	_box(Vector3(-0.3, 1.05, 0), Vector3(0.14, 0.03, 0.14), _mat(Color(0.05, 0.05, 0.06), 0.5, 0.75))
	var light: OmniLight3D = OmniLight3D.new()
	light.light_color = Color(1.0, 0.68, 0.34)
	light.light_energy = 1.1
	light.omni_range = 3.5
	light.position = Vector3(-0.1, 1.15, 0.4)
	add_child(light)
	_collide(Vector3(0, 0.44, 0), Vector3(1.04, 0.88, 0.44))


func _gate_book() -> void:
	var wood: StandardMaterial3D = _mat(Color(0.2, 0.14, 0.08), 0.7)
	_box(Vector3(0, 0.5, -0.05), Vector3(0.1, 1.0, 0.1), wood)
	var desk: MeshInstance3D = _box(Vector3(0, 1.03, 0), Vector3(0.62, 0.05, 0.44), wood)
	desk.rotation_degrees.x = 22.0
	var book: Node3D = Node3D.new()
	book.position = Vector3(0, 1.075, 0.01)
	book.rotation_degrees.x = 22.0
	add_child(book)
	for x: float in [-0.13, 0.13]:
		_box(Vector3(x, 0, 0), Vector3(0.25, 0.022, 0.34), _paper(), book)
		for i: int in 6:
			_box(Vector3(x, 0.013, -0.12 + i * 0.045), Vector3(0.19, 0.002, 0.008), _mat(Color(0.08, 0.06, 0.05), 0.9), book)
	_collide(Vector3(0, 0.5, 0), Vector3(0.4, 1.0, 0.4))


func _mat(col: Color, rough: float, metal: float = 0.0) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	return m


## Paper and silver carry a faint glow so a clue still reads in the fog at night.
func _paper() -> StandardMaterial3D:
	var m: StandardMaterial3D = _mat(Color(0.66, 0.6, 0.46), 0.95)
	m.emission_enabled = true
	m.emission = Color(0.66, 0.6, 0.46)
	m.emission_energy_multiplier = 0.12
	return m


func _silver() -> StandardMaterial3D:
	var m: StandardMaterial3D = _mat(Color(0.75, 0.74, 0.7), 0.22, 0.8)
	m.emission_enabled = true
	m.emission = Color(0.75, 0.72, 0.62)
	m.emission_energy_multiplier = 0.08
	return m


func _box(at: Vector3, size: Vector3, mat: Material, parent: Node3D = null) -> MeshInstance3D:
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = size
	return _mesh(mesh, at, mat, parent)


func _cyl(at: Vector3, radius: float, height: float, mat: Material) -> MeshInstance3D:
	var mesh: CylinderMesh = CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 14
	return _mesh(mesh, at, mat)


func _mesh(mesh: Mesh, at: Vector3, mat: Material, parent: Node3D = null) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = at
	(parent if parent != null else self as Node3D).add_child(mi)
	return mi


func _text(at: Vector3, text: String, width: float) -> void:
	var l: Label3D = Label3D.new()
	l.text = text
	l.font_size = 40
	l.outline_size = 0
	l.pixel_size = 0.0011
	l.width = width / l.pixel_size
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.modulate = Color(0.06, 0.04, 0.03)
	l.shaded = true
	l.position = at
	add_child(l)


func _collide(center: Vector3, size: Vector3) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	var cs: CollisionShape3D = CollisionShape3D.new()
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	cs.position = center
	body.add_child(cs)
	add_child(body)
