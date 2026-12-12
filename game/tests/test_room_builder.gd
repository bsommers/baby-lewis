extends "res://tests/test_base.gd"
## The room/v1 builder and the two Penhallow's Works interiors: both build, the walls and doors hold the player in,
## the spawn is on the floor, the set-piece props are findable by name, and every door's exit id is a case location.

const ROOMS: Array[String] = ["boiling_house", "boiler_house"]
const CASE: String = "res://data/cases/case02_chocolate_factory.json"
const PLAYER: String = "res://scenes/player.tscn"
const OUT: Dictionary = {"north": Vector3(0, 0, -1), "south": Vector3(0, 0, 1), "west": Vector3(-1, 0, 0), "east": Vector3(1, 0, 0)}


func _room_data(id: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/rooms/%s.json" % id))


func _load_room(id: String) -> Node3D:
	var room: Node3D = (load("res://scenes/rooms/%s.tscn" % id) as PackedScene).instantiate() as Node3D
	tree.root.add_child(room)
	await tree.physics_frame
	await tree.physics_frame
	return room


func _free(n: Node) -> void:
	n.queue_free()
	await tree.process_frame


func _space() -> PhysicsDirectSpaceState3D:
	return (tree.root as Window).world_3d.direct_space_state


func _capsule_query(at: Vector3) -> PhysicsShapeQueryParameters3D:
	var cap: CapsuleShape3D = CapsuleShape3D.new()
	cap.radius = 0.4
	cap.height = 1.8
	var q: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	q.shape = cap
	q.transform = Transform3D(Basis.IDENTITY, at + Vector3(0, 0.92, 0))
	return q


func _inside(p: Vector3, half: Vector2, margin: float) -> bool:
	return absf(p.x) <= half.x - margin and absf(p.z) <= half.y - margin


func _wall_coord(wall: String, half: Vector2) -> float:
	var o: Vector3 = OUT[wall]
	return absf(o.x) * half.x + absf(o.z) * half.y


func _player_at(at: Vector3) -> CharacterBody3D:
	var p: CharacterBody3D = (load(PLAYER) as PackedScene).instantiate() as CharacterBody3D
	tree.root.add_child(p)
	p.cam_yaw_override = 0.0
	p.global_position = at
	await tree.physics_frame
	return p


func _walk(p: CharacterBody3D, dir: Vector3, frames: int, sprint: bool) -> void:
	p.input_override = Vector2(dir.x, -dir.z)
	p.sprint_override = sprint
	for i: int in frames:
		await tree.physics_frame
	p.input_override = Vector2.ZERO


func test_rooms_build() -> void:
	for id: String in ROOMS:
		var room: Node3D = await _load_room(id)
		var d: Dictionary = room.get("data")
		check(d.get("schema", "") == "room/v1" and d.get("id", "") == id, "%s parsed as room/v1" % id)
		check(room.get_node_or_null("Collision") != null, "%s has solid collision" % id)
		check(room.get_node_or_null("WorldEnvironment") != null, "%s sets its look" % id)
		for wall: String in ["North", "South", "West", "East"]:
			check(room.get_node_or_null("Wall_" + wall) != null, "%s has its %s wall" % [id, wall])
		var jets: int = room.find_children("GasJet_*", "Node3D", false, false).size()
		check(jets >= 3, "%s has %d gas jets" % [id, jets])
		var lights: Array = room.find_children("*", "OmniLight3D", true, false)
		for l: Node in lights:
			check((l as OmniLight3D).light_energy > 0.0 and (l as OmniLight3D).omni_range > 1.0, "%s light %s is lit" % [id, l.name])
		await _free(room)


func test_set_pieces_are_findable() -> void:
	var boiler: Node3D = await _load_room("boiler_house")
	var gauge: Node3D = boiler.find_child("PressureGauge", true, false) as Node3D
	var valve: Node3D = boiler.find_child("SafetyValve", true, false) as Node3D
	check(gauge != null, "PressureGauge exists")
	check(valve != null, "SafetyValve exists")
	if gauge != null:
		check(float(gauge.get_meta("pressure")) >= float(gauge.get_meta("red_from")), "the gauge reads in the red")
		check(gauge.get_node_or_null("Needle") != null, "the gauge has a needle")
		check(String(gauge.get_meta("spot", "")) == "pressure_gauge", "the gauge is the pressure_gauge spot")
		var before: float = (gauge.get_node("Needle") as Node3D).rotation_degrees.z
		boiler.call("set_gauge_pressure", 10.0)
		var after: float = (gauge.get_node("Needle") as Node3D).rotation_degrees.z
		check(after > before, "the needle moves back with the pressure: %.1f -> %.1f" % [before, after])
	if valve != null:
		check(valve.get_node_or_null("Wedge") != null and bool(valve.get_meta("wedged")), "the valve is visibly wedged")
	check(boiler.find_child("LancashireBoiler", true, false) != null, "the Lancashire boiler is there")
	check(boiler.find_child("Firebox", true, false) is OmniLight3D, "the firebox glows")
	check(boiler.find_child("StokerBoard", true, false) != null, "the stoker's board is there")
	await _free(boiler)
	var boiling: Node3D = await _load_room("boiling_house")
	for name: String in ["TaintedVat", "BrownBottle", "TrayTrolley_1", "TrayTrolley_2", "NoticeBoard", "ForemansDesk", "CopperVat_1", "Melangeur"]:
		check(boiling.find_child(name, true, false) != null, "boiling house has %s" % name)
	var vat: Node = boiling.find_child("TaintedVat", true, false)
	check(vat != null and String(vat.get_meta("spot", "")) == "milk_vat", "the tainted vat is the milk_vat spot")
	await _free(boiling)


func test_door_exits_are_case_locations() -> void:
	var case_data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(CASE))
	var locations: Dictionary = case_data["locations"]
	var spots: Dictionary = case_data["spots"]
	for id: String in ROOMS:
		check(locations.has(id), "%s is a case location" % id)
		var d: Dictionary = _room_data(id)
		check(d.get("location", "") == id, "%s names its location" % id)
		var doors: Array = d["openings"]
		check(doors.size() >= 1, "%s has a door" % id)
		for o: Dictionary in doors:
			check(locations.has(String(o["id"])), "%s door %s is a case location id" % [id, o["id"]])
			check(String(o["id"]) != id, "%s door does not lead to itself" % id)
		for p: Dictionary in d["props"]:
			if p.has("spot"):
				check(spots.has(String(p["spot"])) and String((spots[p["spot"]] as Dictionary)["location"]) == id,
						"%s prop %s is a spot of this location" % [id, p["name"]])
	var linked: Dictionary = {}
	for id: String in ROOMS:
		for o: Dictionary in _room_data(id)["openings"]:
			linked["%s>%s" % [id, o["id"]]] = true
	check(linked.has("boiling_house>boiler_house") and linked.has("boiler_house>boiling_house"), "the two houses connect both ways")


func test_signs_are_upper_case() -> void:
	for id: String in ROOMS:
		var room: Node3D = await _load_room(id)
		var count: int = 0
		for l: Node in room.find_children("*", "Label3D", true, false):
			count += 1
			var t: String = (l as Label3D).text
			check(t == t.to_upper(), "%s sign '%s' is upper case" % [id, t])
		check(count >= 4, "%s has %d signs" % [id, count])
		await _free(room)


func test_spawn_is_on_the_floor_and_ceiling_is_solid() -> void:
	for id: String in ROOMS:
		var room: Node3D = await _load_room(id)
		var s: Vector3 = room.call("spawn_position")
		var half: Vector2 = room.call("half_extent")
		check(_inside(s, half, 1.0), "%s spawn is inside the room: %s" % [id, s])
		var space: PhysicsDirectSpaceState3D = _space()
		var down: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(s + Vector3(0, 2.0, 0), s + Vector3(0, -1.0, 0)))
		check(not down.is_empty() and absf((down["position"] as Vector3).y - s.y) < 0.02, "%s spawn stands on the floor: %s" % [id, down.get("position")])
		check(space.intersect_shape(_capsule_query(s + Vector3(0, 0.03, 0)), 1).is_empty(), "%s spawn has room for the player" % id)
		var h: float = float(room.call("ceiling_height"))
		var up: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(s + Vector3(0, 1.0, 0), s + Vector3(0, h + 1.0, 0)))
		check(not up.is_empty() and absf((up["position"] as Vector3).y - h) < 0.02, "%s ceiling is solid at %.2f m: %s" % [id, h, up.get("position")])
		await _free(room)


func test_walls_hold_the_player() -> void:
	for id: String in ROOMS:
		var room: Node3D = await _load_room(id)
		var half: Vector2 = room.call("half_extent")
		var h: float = float(room.call("ceiling_height"))
		for wall: String in OUT:
			var out: Vector3 = OUT[wall]
			var along: Vector3 = Vector3(absf(out.z), 0, absf(out.x))
			var span: float = (half.x if absf(along.x) > 0.5 else half.y) - 1.0
			var start: Vector3 = Vector3.INF
			var a: float = -span
			while a <= span and start == Vector3.INF:
				var p: Vector3 = Vector3(out.x * (half.x - 1.4), 0.03, out.z * (half.y - 1.4)) + along * a
				if _space().intersect_shape(_capsule_query(p), 1).is_empty():
					var q: PhysicsShapeQueryParameters3D = _capsule_query(p)
					q.motion = out * 1.6
					var cast: PackedFloat32Array = _space().cast_motion(q)
					var reach: float = 1.6 * cast[1]
					if cast[1] < 1.0 and absf((p + out * reach).dot(out) - (_wall_coord(wall, half) - 0.4)) < 0.05:
						start = p
				a += 0.5
			check(start != Vector3.INF, "%s %s: found a clear run at the wall" % [id, wall])
			if start == Vector3.INF:
				continue
			for sprint: bool in [false, true]:
				var player: CharacterBody3D = await _player_at(start)
				await _walk(player, out, 100, sprint)
				var pos: Vector3 = player.global_position
				check(_inside(pos, half, 0.35), "%s %s wall holds (sprint %s): %s" % [id, wall, sprint, pos])
				check(pos.dot(out) > _wall_coord(wall, half) - 0.55, "%s %s: player reached the wall: %.2f" % [id, wall, pos.dot(out)])
				check(pos.y > -0.05 and pos.y + 1.8 < h, "%s %s: still on the floor, under the ceiling: y=%.2f" % [id, wall, pos.y])
				player.queue_free()
				await tree.process_frame
		await _free(room)


func test_doors_hold_the_player_and_signal_the_exit() -> void:
	for id: String in ROOMS:
		var room: Node3D = await _load_room(id)
		var half: Vector2 = room.call("half_extent")
		var exits: Array[String] = []
		room.connect("exit_requested", func(e: String) -> void: exits.append(e))
		for o: Dictionary in _room_data(id)["openings"]:
			var wall: String = String(o["wall"])
			var out: Vector3 = OUT[wall]
			var along: Vector3 = Vector3(absf(out.z), 0, absf(out.x))
			var door_at: float = float(o["pos"])
			var start: Vector3 = Vector3(out.x * (half.x - 1.5), 0.03, out.z * (half.y - 1.5)) + along * door_at
			check(_inside(start, half, 0.5), "%s door %s start is inside" % [id, o["id"]])
			var player: CharacterBody3D = await _player_at(start)
			await _walk(player, out, 90, false)
			check(_inside(player.global_position, half, 0.35), "%s door %s holds the player: %s" % [id, o["id"], player.global_position])
			check(String(o["id"]) in exits, "%s door %s requests its exit (got %s)" % [id, o["id"], exits])
			var area: Node = room.get_node_or_null("Exit_%s" % o["id"])
			check(area != null and String(area.get_meta("exit", "")) == String(o["id"]), "%s has an Exit_%s trigger" % [id, o["id"]])
			player.queue_free()
			await tree.process_frame
		await _free(room)
