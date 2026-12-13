extends "res://tests/test_base.gd"
## Every Case 2 clue has something to look at, can be walked to from the spawn, focuses with the real camera,
## and gives its clues (and item) when E is pressed.

const CASE: String = "res://data/cases/case02_chocolate_factory.json"
const STEP: float = 0.25


func _case() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(CASE))


func _boot() -> Node:
	var root: Node = (load("res://scenes/case02_main.tscn") as PackedScene).instantiate()
	tree.root.add_child(root)
	await tree.physics_frame
	await tree.physics_frame
	return root


func _done(root: Node) -> void:
	root.queue_free()
	await tree.process_frame


func _frames(n: int) -> void:
	for i: int in n:
		await tree.physics_frame


## Floor points the player's capsule can walk to from the spawn (flood fill on a STEP grid).
func _walkable(player: CharacterBody3D, spawn: Vector3) -> Array[Vector3]:
	var seen: Dictionary = {Vector2i.ZERO: true}
	var queue: Array[Vector2i] = [Vector2i.ZERO]
	var out: Array[Vector3] = [spawn]
	while not queue.is_empty():
		var c: Vector2i = queue.pop_back()
		var from: Vector3 = spawn + Vector3(c.x * STEP, 0.25, c.y * STEP)
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = c + d
			# Bounds: the widest street and longest room are well inside these.
			if seen.has(n) or absf(spawn.x + n.x * STEP) > 9.0 or absf(spawn.z + n.y * STEP) > 50.0:
				continue
			if player.test_move(Transform3D(Basis.IDENTITY, from), Vector3(d.x, 0, d.y) * STEP):
				continue
			seen[n] = true
			queue.append(n)
			out.append(spawn + Vector3(n.x * STEP, 0.0, n.y * STEP))
	return out


func _has_prop(scene: Node3D, id: String) -> bool:
	var prop: Node = scene.get_node_or_null("Prop_" + id)
	if prop == null:
		for n: Node in scene.get_node("Level").find_children("*", "Node3D", true, false):
			if String(n.get_meta("spot", "")) == id:
				prop = n
	return prop != null and not prop.find_children("*", "MeshInstance3D", true, false).is_empty()


func test_every_clue_is_visible_reachable_and_examinable() -> void:
	var case: Dictionary = _case()
	var root: Node = await _boot()
	var d: Case02Director = root.get_node("Director") as Case02Director
	var player: CharacterBody3D = root.get_node("Player") as CharacterBody3D
	var rig: Node3D = root.get_node("CameraRig") as Node3D
	var done: int = 0
	for loc: String in case["locations"]:
		d.go(loc, true)
		await _frames(3)
		var floor_points: Array[Vector3] = _walkable(player, d.scene.call("spawn_position"))
		for id: String in case["spots"]:
			var spec: Dictionary = case["spots"][id]
			if String(spec["location"]) != loc:
				continue
			check(_has_prop(d.scene, id), "%s: %s has nothing to see" % [loc, id])
			var spot: Node3D = d.scene.get_node(id) as Node3D
			var at: Vector3 = spot.global_position
			# Stand about 1.2 m off, as a player would, rather than on top of the spot.
			var best: Vector3 = Vector3.INF
			for p: Vector3 in floor_points:
				var gap: float = absf(Vector2(p.x - at.x, p.z - at.z).length() - 1.2)
				if best == Vector3.INF or gap < absf(Vector2(best.x - at.x, best.z - at.z).length() - 1.2):
					best = p
			check(Vector2(best.x - at.x, best.z - at.z).length() <= 1.9,
					"%s: cannot walk within reach of %s (nearest %s)" % [loc, id, best])
			player.global_position = best + Vector3(0, 0.05, 0)
			player.velocity = Vector3.ZERO
			rig.get("core").set("yaw", atan2(best.x - at.x, best.z - at.z))
			await _frames(40)
			check(bool(spot.get("focused")), "%s: %s does not focus when faced" % [loc, id])
			check(d.prompt_text == "[E] %s" % String(spec["prompt"]), "%s: %s prompt is '%s'" % [loc, id, d.prompt_text])
			check(d.interact(), "%s: E does nothing at %s" % [loc, id])
			for clue: String in spec["clues"]:
				check(Casebook.has_clue(clue), "%s: %s did not give %s" % [loc, id, clue])
			if spec.has("item"):
				check(Casebook.item_count(String(spec["item"])) == 1, "%s: %s did not give the item" % [loc, id])
			DialogRunner.stop()
			done += 1
	check(done == (case["spots"] as Dictionary).size(), "checked %d spots" % done)
	await _done(root)
