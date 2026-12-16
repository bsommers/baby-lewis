extends "res://tests/test_base.gd"
## The four playable Case 2 location scenes: each loads, carries exactly the case file's ClueSpots (standing in
## reachable open space, not in a wall), an NPC marker per case NPC with its dialog id, and a Spawn marker.

const CASE: String = "res://data/cases/case02_chocolate_factory.json"
const LOCATIONS: PackedStringArray = ["palace_yard", "works_gate", "boiling_house", "boiler_house"]
const REACH: float = 2.5
const STEP: float = 0.25


func _case() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(CASE))


func _load(loc: String) -> Node3D:
	var scene: Node3D = (load("res://scenes/case02/%s.tscn" % loc) as PackedScene).instantiate() as Node3D
	tree.root.add_child(scene)
	await tree.physics_frame
	await tree.physics_frame
	return scene


func _free(n: Node) -> void:
	n.queue_free()
	await tree.process_frame


func _space() -> PhysicsDirectSpaceState3D:
	return (tree.root as Window).world_3d.direct_space_state


func _solid_at(p: Vector3, ignore: Node = null) -> bool:
	var q: PhysicsPointQueryParameters3D = PhysicsPointQueryParameters3D.new()
	q.position = p
	if ignore is CollisionObject3D:
		q.exclude = [(ignore as CollisionObject3D).get_rid()]
	return not _space().intersect_point(q, 1).is_empty()


func _standable(x: float, z: float, ignore: Node = null) -> bool:
	var skip: Array[RID] = []
	if ignore is CollisionObject3D:
		skip.append((ignore as CollisionObject3D).get_rid())
	var down: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(Vector3(x, 2.0, z), Vector3(x, -1.0, z))
	down.exclude = skip
	var hit: Dictionary = _space().intersect_ray(down)
	if hit.is_empty() or (hit["position"] as Vector3).y > 0.2:
		return false
	var cap: CapsuleShape3D = CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.7
	var q: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	q.shape = cap
	q.transform = Transform3D(Basis.IDENTITY, Vector3(x, (hit["position"] as Vector3).y + 0.9, z))
	q.exclude = skip
	return _space().intersect_shape(q, 1).is_empty()


func _floor_within(p: Vector3, reach: float) -> bool:
	var n: int = int(reach / STEP)
	for ix: int in range(-n, n + 1):
		for iz: int in range(-n, n + 1):
			var o: Vector2 = Vector2(ix, iz) * STEP
			if o.length() <= reach and _standable(p.x + o.x, p.z + o.y):
				return true
	return false


func _spots(scene: Node, loc: String) -> Array[String]:
	var ids: Array[String] = []
	for id: String in (_case()["spots"] as Dictionary):
		if String(_case()["spots"][id]["location"]) == loc:
			ids.append(id)
	return ids


func test_scenes_load_with_spawn() -> void:
	for loc: String in LOCATIONS:
		check(ResourceLoader.exists("res://scenes/case02/%s.tscn" % loc), "%s scene exists" % loc)
		var scene: Node3D = await _load(loc)
		check(String(scene.get("location_id")) == loc, "%s location_id" % loc)
		var level: Node = scene.get_node_or_null("Level")
		var spawn: Marker3D = scene.get_node_or_null("Spawn") as Marker3D
		check(level != null and spawn != null, "%s has Level and Spawn" % loc)
		if level != null and spawn != null:
			check(spawn.position.is_equal_approx(level.call("spawn_position")), "%s Spawn is the builder spawn" % loc)
			check(not _solid_at(spawn.position + Vector3(0, 0.9, 0)) and _standable(spawn.position.x, spawn.position.z), "%s Spawn is standable" % loc)
		await _free(scene)


func test_spot_counts_match_case_file() -> void:
	var total: int = 0
	for loc: String in LOCATIONS:
		var scene: Node3D = await _load(loc)
		var want: Array[String] = _spots(scene, loc)
		var have: Array[Node] = scene.find_children("*", "Area3D", true, false).filter(func(n: Node) -> bool: return n.get_script() != null and n.has_method("examine"))
		check(have.size() == want.size(), "%s has %d ClueSpots, case file has %d" % [loc, have.size(), want.size()])
		for id: String in want:
			var found: Array[Node] = scene.find_children(id, "", true, false)
			check(found.size() == 1, "%s: spot %s appears %d times" % [loc, id, found.size()])
			if found.size() == 1:
				check(found[0] is Area3D and String(found[0].get("spot_id")) == id, "%s: %s is a ClueSpot with spot_id" % [loc, id])
				check(found[0].find_children("*", "CollisionShape3D", false, false).size() == 1, "%s: %s has a collision shape" % [loc, id])
				total += 1
		await _free(scene)
	var all_spots: int = (_case()["spots"] as Dictionary).size()
	check(total == all_spots, "every case spot is placed: %d of %d" % [total, all_spots])


func test_spots_are_reachable_and_in_open_space() -> void:
	for loc: String in LOCATIONS:
		var scene: Node3D = await _load(loc)
		var level: Node = scene.get_node("Level")
		for id: String in _spots(scene, loc):
			var spot: Node3D = scene.get_node_or_null(id) as Node3D
			if spot == null:
				check(false, "%s: spot %s missing" % [loc, id])
				continue
			var p: Vector3 = spot.position
			check(p.y >= 0.0 and p.y <= 3.0, "%s: %s height %.2f" % [loc, id, p.y])
			check(not _solid_at(p), "%s: %s is inside a wall or building at %s" % [loc, id, p])
			check(_floor_within(p, REACH), "%s: %s has no walkable floor within %.1f m of %s" % [loc, id, REACH, p])
			if level.has_method("half_extent"):
				var half: Vector2 = level.call("half_extent")
				check(absf(p.x) < half.x and absf(p.z) < half.y, "%s: %s is inside the room" % [loc, id])
			else:
				var d: Dictionary = (level.get("data") as Dictionary)
				check(p.z <= float(d["z_start"]) and p.z >= float(d["z_end"]), "%s: %s is within the street" % [loc, id])
		await _free(scene)


func test_npc_markers_carry_their_dialog() -> void:
	var npcs: Dictionary = _case()["npcs"]
	var seen: int = 0
	for loc: String in LOCATIONS:
		var scene: Node3D = await _load(loc)
		var spawn: Vector3 = (scene.get_node("Spawn") as Marker3D).global_position
		var want: Array[String] = []
		for id: String in npcs:
			if String(npcs[id]["location"]) == loc:
				want.append(id)
		var in_group: Array[Node] = tree.get_nodes_in_group(&"npc").filter(func(n: Node) -> bool: return scene.is_ancestor_of(n))
		check(in_group.size() == want.size(), "%s: %d npc markers, case file has %d" % [loc, in_group.size(), want.size()])
		for id: String in want:
			var found: Array[Node] = scene.find_children(id, "", true, false)
			check(found.size() == 1 and found[0] is Marker3D, "%s: one Marker3D for %s" % [loc, id])
			if found.size() != 1 or not (found[0] is Marker3D):
				continue
			var m: Marker3D = found[0] as Marker3D
			var dialog: String = String(npcs[id]["dialog"])
			check(m.is_in_group(&"npc"), "%s: %s is in group npc" % [loc, id])
			check(m.has_meta(&"dialog") and String(m.get_meta(&"dialog")) == dialog, "%s: %s dialog meta is %s" % [loc, id, dialog])
			check(FileAccess.file_exists("res://data/dialog/%s.dialog.json" % dialog), "%s: dialog file for %s exists" % [loc, dialog])
			var flat: Vector3 = Vector3(spawn.x - m.global_position.x, 0.0, spawn.z - m.global_position.z).normalized()
			var fwd: Vector3 = -m.global_transform.basis.z
			check(fwd.dot(flat) > 0.98, "%s: %s faces the spawn" % [loc, id])
			check(not _solid_at(m.global_position + Vector3(0, 0.9, 0), m.get_node_or_null("Solid")), "%s: %s stands in open space" % [loc, id])
			check(_standable(m.global_position.x, m.global_position.z, m.get_node_or_null("Solid")), "%s: %s has room to stand" % [loc, id])
			seen += 1
		await _free(scene)
	check(seen == npcs.size(), "every case NPC is placed: %d of %d" % [seen, npcs.size()])


## Floods out from the spawn with a walker-sized capsule: nowhere it can get to may lack ground, and it may not
## get behind the buildings.
func test_nobody_can_walk_off_the_world() -> void:
	const CELL: float = 0.4
	for loc: String in LOCATIONS:
		var scene: Node3D = await _load(loc)
		var cap: CapsuleShape3D = CapsuleShape3D.new()
		cap.radius = 0.25
		cap.height = 1.4
		var q: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
		q.shape = cap
		var start: Vector3 = (scene.get_node("Spawn") as Marker3D).global_position
		var first: Vector2i = Vector2i(roundi(start.x / CELL), roundi(start.z / CELL))
		var seen: Dictionary = {first: true}
		var open: Array[Vector2i] = [first]
		var leak: String = ""
		while not open.is_empty() and leak == "":
			var at: Vector2i = open.pop_back()
			for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				var to: Vector2i = at + step
				if seen.has(to):
					continue
				seen[to] = true
				var p: Vector3 = Vector3(to.x * CELL, 1.1, to.y * CELL)
				q.transform = Transform3D(Basis.IDENTITY, p)
				if not _space().intersect_shape(q, 1).is_empty():
					continue
				var down: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(p, p + Vector3.DOWN * 3.0)
				var behind: bool = false
				var level: Node = scene.get_node("Level")
				if "data" in level and (level.get("data") as Dictionary).has("building_line"):
					var d: Dictionary = level.get("data")
					# Past the building line is only allowed inside a court or side street.
					behind = p.z >= float(d["z_end"]) and absf(p.x) > float(d["building_line"]) + 0.5 and not _in_gap(d, p)
				if _space().intersect_ray(down).is_empty() or behind:
					leak = "(%.1f, %.1f)" % [p.x, p.z]
					break
				open.append(to)
		check(leak == "", "%s: the walker gets out at %s" % [loc, leak])
		await _free(scene)


func _in_gap(d: Dictionary, p: Vector3) -> bool:
	var z: float = float(d["z_start"])
	for seg: Dictionary in d["left" if p.x < 0.0 else "right"]:
		var w: float = float(seg["width"])
		if p.z <= z and p.z >= z - w:
			return String(seg.get("gap", "")) != ""
		z -= w
	return false


func test_bystander_women_are_dressed_and_not_talkable() -> void:
	var want: Dictionary = {"palace_yard": ["merchant_wife", "governess"], "works_gate": ["flower_seller"]}
	for loc: String in want:
		var scene: Node = (load("res://scenes/case02/%s.tscn" % loc) as PackedScene).instantiate()
		tree.root.add_child(scene)
		for id: String in want[loc]:
			var m: Node = scene.get_node_or_null(id)
			check(m != null and m.get_node_or_null("Figure") != null, "%s: %s has a body" % [loc, id])
			check(m != null and not m.is_in_group(&"npc"), "%s: %s has nothing to say" % [loc, id])
		scene.free()
