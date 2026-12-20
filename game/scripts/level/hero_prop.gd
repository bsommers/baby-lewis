class_name HeroProp
## Meshy-made hero props (pump, lamp head, boiler, gauge and valve, copper pan, cart). Each GLB in
## res://assets/props/hero/ is already at real size with its origin at the bottom centre
## (tools/props/meshy_prop_prep.py), so placing one is just instancing it.

const DIR: String = "res://assets/props/hero/%s.glb"


## Adds prop `id` under `parent` at local position `at`, turned `yaw` degrees. Returns null (with a warning)
## if the model is missing, so callers can keep a code-built stand-in.
static func spawn(parent: Node3D, id: String, at: Vector3 = Vector3.ZERO, yaw: float = 0.0) -> Node3D:
	var path: String = DIR % id
	if not ResourceLoader.exists(path):
		push_warning("HeroProp: no model at %s" % path)
		return null
	var n: Node3D = (load(path) as PackedScene).instantiate() as Node3D
	n.name = "Hero_%s" % id
	n.position = at
	n.rotation_degrees.y = yaw
	parent.add_child(n)
	return n


## Makes the pale parts of a prop glow (lamp glass, fire): emission uses the prop's own colour texture, so dark
## iron stays dark. energy 0 turns the glow off.
static func glow(n: Node, color: Color, energy: float) -> void:
	for mi: MeshInstance3D in meshes(n):
		for s: int in mi.get_surface_override_material_count():
			var base: Material = mi.mesh.surface_get_material(s)
			if not base is StandardMaterial3D:
				continue
			var m: StandardMaterial3D = (base as StandardMaterial3D).duplicate() as StandardMaterial3D
			m.emission_enabled = energy > 0.0
			m.emission = color
			m.emission_texture = m.albedo_texture
			m.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
			m.emission_energy_multiplier = energy
			mi.set_surface_override_material(s, m)


## Every MeshInstance3D under n.
static func meshes(n: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	if n is MeshInstance3D:
		out.append(n as MeshInstance3D)
	for c: Node in n.get_children():
		out.append_array(meshes(c))
	return out


## Bounding box of the prop in its parent's space.
static func bounds(n: Node3D) -> AABB:
	var box: AABB = AABB()
	var first: bool = true
	for mi: MeshInstance3D in meshes(n):
		var t: Transform3D = Transform3D.IDENTITY
		var p: Node = mi
		while p != n and p is Node3D:
			t = (p as Node3D).transform * t
			p = p.get_parent()
		var b: AABB = n.transform * t * mi.get_aabb()
		box = b if first else box.merge(b)
		first = false
	return box
