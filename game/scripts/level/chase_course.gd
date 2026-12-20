class_name ChaseCourse
extends RefCounted
## The Works street during the Crale chase: carts and a stall across the road that slow him (and make Clara
## weave), and a shortcut through the court on the left that can put her ahead of him.

## Obstacles down the street: z, x of the centre, width across the road, kind. Each leaves a gap of about 2.5 m.
const OBSTACLES: Array[Dictionary] = [
	{"z": -30.0, "x": -0.9, "w": 1.9, "kind": "cart"},
	{"z": -21.0, "x": 1.0, "w": 1.8, "kind": "stall"},
	{"z": -14.0, "x": -1.0, "w": 2.0, "kind": "cart"},
	{"z": -3.0, "x": 1.0, "w": 1.8, "kind": "stall"},
]
## The Meshy cart is 2.9 m with its shafts: moved this far towards the kerb (-x) so its body sits on the collider.
const CART_SHAFT_SHIFT: float = 0.3
## He shoulders through at this fraction of his speed within SLOW_BEFORE metres behind and SLOW_AFTER ahead of each.
const SLOW_FACTOR: float = 0.6
const SLOW_BEFORE: float = 3.0
const SLOW_AFTER: float = 1.5
## The court between the Poisoned Parrot and the tannery: its mouth, and the lane's end where the wall can be climbed.
const COURT_Z: float = -9.1
const COURT_END_X: float = -9.0
const COURT_COME_OUT: Vector3 = Vector3(-1.4, 0.1, 5.0)


## His speed multiplier at street position z.
static func slow_at(z: float) -> float:
	for o: Dictionary in OBSTACLES:
		var dz: float = z - float(o["z"])
		if dz > -SLOW_BEFORE and dz < SLOW_AFTER:
			return SLOW_FACTOR
	return 1.0


## Where a runner keeps to at street position z: through the gap at each obstacle, easing back to the middle between.
static func lane_x(z: float) -> float:
	for o: Dictionary in OBSTACLES:
		var dz: float = absf(z - float(o["z"]))
		if dz < 3.5:
			var gap_x: float = 1.5 if float(o["x"]) < 0.0 else -1.5
			return gap_x * clampf((3.5 - dz) / 1.5, 0.0, 1.0)
	return 0.0


## Open ground through the street for a runner, as (x, z) waypoints that pass every obstacle in its gap.
static func route() -> Array[Vector2]:
	var pts: Array[Vector2] = []
	for o: Dictionary in OBSTACLES:
		var gap_x: float = 1.5 if float(o["x"]) < 0.0 else -1.5
		pts.append(Vector2(gap_x, float(o["z"]) - 2.0))
		pts.append(Vector2(gap_x, float(o["z"]) + 2.0))
	return pts


## True when a player standing here has reached the end of the court.
static func at_court_end(p: Vector3) -> bool:
	return p.x < COURT_END_X and absf(p.z - COURT_Z) < 1.3


static func build(parent: Node3D) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "ChaseCourse"
	parent.add_child(root)
	var wood: StandardMaterial3D = _mat(Color(0.2, 0.13, 0.08))
	var iron: StandardMaterial3D = _mat(Color(0.08, 0.08, 0.09))
	var cloth: StandardMaterial3D = _mat(Color(0.42, 0.3, 0.2))
	for o: Dictionary in OBSTACLES:
		var n: Node3D = Node3D.new()
		n.position = Vector3(float(o["x"]), 0.0, float(o["z"]))
		root.add_child(n)
		var w: float = float(o["w"])
		if String(o["kind"]) == "cart" and HeroProp.spawn(n, "cart", Vector3(-CART_SHAFT_SHIFT, 0, 0), 180.0) != null:
			pass  # Meshy cart, shafts towards the kerb so the open side of the road stays clear
		elif String(o["kind"]) == "cart":
			_box(n, Vector3(0, 0.75, 0), Vector3(w, 0.12, 1.3), wood)
			for x: float in [-1.0, 1.0]:
				var wheel: MeshInstance3D = MeshInstance3D.new()
				var cyl: CylinderMesh = CylinderMesh.new()
				cyl.top_radius = 0.45
				cyl.bottom_radius = 0.45
				cyl.height = 0.08
				wheel.mesh = cyl
				wheel.material_override = iron
				wheel.rotation_degrees.z = 90.0
				wheel.position = Vector3(x * (w * 0.5 + 0.02), 0.45, 0)
				n.add_child(wheel)
			for i: int in 3:
				_box(n, Vector3(-w * 0.3 + i * w * 0.3, 1.1, 0.1 * i - 0.1), Vector3(0.6, 0.55, 0.55), cloth)
		else:
			_box(n, Vector3(0, 0.85, 0), Vector3(w, 0.1, 0.9), wood)
			for x: float in [-1.0, 1.0]:
				_box(n, Vector3(x * w * 0.45, 1.1, 0), Vector3(0.08, 2.2, 0.08), wood)
			_box(n, Vector3(0, 2.15, 0), Vector3(w + 0.3, 0.05, 1.3), cloth)
		var body: StaticBody3D = StaticBody3D.new()
		var cs: CollisionShape3D = CollisionShape3D.new()
		var shape: BoxShape3D = BoxShape3D.new()
		shape.size = Vector3(w, 1.3, 1.2)
		cs.shape = shape
		cs.position.y = 0.65
		body.add_child(cs)
		n.add_child(body)
	return root


static func _mat(c: Color) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.85
	return m


static func _box(parent: Node3D, at: Vector3, size: Vector3, mat: Material) -> void:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = at
	parent.add_child(mi)
