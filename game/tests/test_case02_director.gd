extends "res://tests/test_base.gd"
## Case 2 wiring: the director starts at Palace Yard, gates travel on the case file's facts, follows room doors,
## runs the boiler timer once the player is in the Works, frees the valve on the clue, and bursts otherwise.

func _boot() -> Node:
	var root: Node = (load("res://scenes/case02_main.tscn") as PackedScene).instantiate()
	tree.root.add_child(root)
	await tree.physics_frame
	await tree.physics_frame
	return root


func _dir(root: Node) -> Case02Director:
	return root.get_node("Director") as Case02Director


func _done(root: Node) -> void:
	root.queue_free()
	await tree.process_frame


func test_starts_in_palace_yard_with_player_at_spawn() -> void:
	var root: Node = await _boot()
	var d: Case02Director = _dir(root)
	check(d.location_id == "palace_yard", "starts at palace_yard, got %s" % d.location_id)
	var player: Node3D = root.get_node("Player")
	check(player.is_in_group("player"), "player is in group player")
	check(player.global_position.distance_to(d.scene.call("spawn_position")) < 0.5, "player stands at the spawn")
	check(d.pressure == null, "no boiler timer yet")
	await _done(root)


func test_gates_block_until_facts() -> void:
	var root: Node = await _boot()
	var d: Case02Director = _dir(root)
	check(not d.go("works_gate"), "works_gate is shut before works_known")
	check(d.location_id == "palace_yard", "still in palace_yard")
	Casebook.set_fact("works_known")
	check(d.go("works_gate"), "works_gate opens after works_known")
	check(not d.go("boiling_house"), "boiling_house needs tainted_in_works")
	Casebook.set_fact("tainted_in_works")
	check(d.go("boiling_house"), "boiling_house opens")
	check(d.pressure != null, "boiler timer starts inside the Works")
	await _done(root)


func test_room_door_travels_and_npc_talk_gates() -> void:
	var root: Node = await _boot()
	var d: Case02Director = _dir(root)
	Casebook.set_fact("works_known")
	Casebook.set_fact("tainted_in_works")
	d.go("boiling_house")
	d.scene.get_node("Level").emit_signal("exit_requested", "boiler_house")
	check(d.location_id == "boiler_house", "door leads to boiler_house, got %s" % d.location_id)
	var crale: Node3D = d.scene.get_node("crale")
	root.get_node("Player").global_position = crale.global_position
	check(d.npc_gate_missing("crale").size() == 2, "crale needs the motive and the accusation")
	check(not d.talk(), "cannot talk to crale before motive")
	Casebook.set_fact("motive")
	check(not d.talk(), "the motive alone is not enough")
	Casebook.set_fact("not_plague")
	check(Casebook.accuse("accuse_crale", PackedStringArray()), "accuse Crale")
	check(d.talk(), "can talk to crale once he is accused")
	DialogRunner.stop()
	await _done(root)


func test_valve_needs_clue_and_stops_burst() -> void:
	var root: Node = await _boot()
	var d: Case02Director = _dir(root)
	d.go("boiler_house", true)
	check(d.pressure != null, "timer exists in boiler house")
	root.get_node("Player").global_position = d.scene.to_global(Case02Director.VALVE_STAND)
	check(not d.try_free_valve(), "valve stays wedged without the clue")
	Casebook.add_clue("wedged_valve", "examine")
	check(d.try_free_valve(), "valve frees with the clue")
	check(d.pressure.freed, "pressure marked freed")
	d.pressure.step(500.0)
	check(not d.pressure.has_burst, "no burst after freeing")
	await _done(root)


func test_burst_sets_flag_and_runs_beat() -> void:
	var root: Node = await _boot()
	var d: Case02Director = _dir(root)
	d.go("boiler_house", true)
	d.pressure.step(d.pressure.duration + 1.0)
	check(d.pressure.has_burst, "burst after the timer")
	check(bool(Casebook.flags.get("exploded", false)), "exploded flag set")
	var fired: Array[bool] = [false]
	d.exploded.connect(func() -> void: fired[0] = true)
	d.beat.step(d.beat.duration + 1.0)
	check(fired[0], "explosion beat finishes")
	await _done(root)


## Puts the player 2 m short of a street-end trigger and moves them into it, one physics frame at a time.
func _walk_link(root: Node, to: String) -> void:
	var d: Case02Director = _dir(root)
	var from: String = d.location_id
	var area: Area3D = d.scene.get_node("Travel_" + to) as Area3D
	var player: CharacterBody3D = root.get_node("Player") as CharacterBody3D
	var toward: float = signf(area.global_position.z - player.global_position.z)
	player.global_position = Vector3(0, 0.2, area.global_position.z - toward * 2.0)
	await tree.physics_frame
	for i: int in 20:
		if d.location_id != from:
			break
		player.move_and_collide(Vector3(0, 0, toward * 0.2))
		await tree.physics_frame
	# The arrival spawn must not sit in another trigger and bounce the player on.
	for i: int in 3:
		await tree.physics_frame


func test_street_ends_travel_both_ways_and_respect_gates() -> void:
	var root: Node = await _boot()
	var d: Case02Director = _dir(root)
	await _walk_link(root, "works_gate")
	check(d.location_id == "palace_yard", "shut gate keeps the player in palace_yard, got %s" % d.location_id)
	Casebook.set_fact("works_known")
	root.get_node("Player").global_position = d.scene.call("spawn_position") + Vector3(0, 0.1, 0)
	await tree.physics_frame
	await tree.physics_frame
	await _walk_link(root, "works_gate")
	check(d.location_id == "works_gate", "far end of the yard leads to works_gate, got %s" % d.location_id)
	await _walk_link(root, "palace_yard")
	check(d.location_id == "palace_yard", "near end of the works street leads back, got %s" % d.location_id)
	Casebook.set_fact("tainted_in_works")
	d.go("works_gate")
	await tree.physics_frame
	await _walk_link(root, "boiling_house")
	check(d.location_id == "boiling_house", "far end of the works street leads inside, got %s" % d.location_id)
	await _done(root)


func test_street_ends_are_reachable_from_spawn() -> void:
	var root: Node = await _boot()
	var d: Case02Director = _dir(root)
	var player: CharacterBody3D = root.get_node("Player") as CharacterBody3D
	for id: String in Case02Director.STREET_LINKS:
		d.go(id, true)
		await tree.physics_frame
		await tree.physics_frame
		var spawn: Vector3 = d.scene.call("spawn_position")
		for link: Dictionary in Case02Director.STREET_LINKS[id]:
			# Step to the crown of the road, then straight along it to just short of the trigger.
			var from: Transform3D = Transform3D(player.global_basis, Vector3(0, 0.3, spawn.z))
			var run: float = float(link["z"]) - spawn.z
			run -= signf(run) * 1.5
			check(not player.test_move(from, Vector3(0, 0, run)), "%s: the road to %s is clear" % [id, link["to"]])
	await _done(root)


func test_every_street_end_has_a_readable_sign() -> void:
	var root: Node = await _boot()
	var d: Case02Director = _dir(root)
	for id: String in Case02Director.STREET_LINKS:
		d.go(id, true)
		await tree.physics_frame
		for link: Dictionary in Case02Director.STREET_LINKS[id]:
			var sign_node: Node3D = d.scene.get_node_or_null("Sign_" + String(link["to"])) as Node3D
			check(sign_node != null, "%s has a sign to %s" % [id, link["to"]])
			if sign_node == null:
				continue
			var text: Label3D = sign_node.get_child(sign_node.get_child_count() - 2) as Label3D
			check(text != null and text.text == String(link["label"]).to_upper(), "the sign says where it goes")
			var dz: float = sign_node.position.z - float(link["z"])
			check(signf(dz) == (1.0 if float(link["z"]) < 0.0 else -1.0), "it stands before the trigger, on the approach side")
	await _done(root)


func test_a_fall_puts_the_player_back() -> void:
	var root: Node = await _boot()
	var d: Case02Director = _dir(root)
	var player: Node3D = root.get_node("Player") as Node3D
	player.global_position = Vector3(0, -30, 0)
	await tree.physics_frame
	await tree.physics_frame
	check(player.global_position.distance_to(d.scene.call("spawn_position")) < 1.0, "back at the spawn")
	await _done(root)
