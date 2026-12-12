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
	check(d.npc_gate_missing("crale").size() == 1, "crale is gated on fact motive")
	check(not d.talk(), "cannot talk to crale before motive")
	Casebook.set_fact("motive")
	check(d.talk(), "can talk to crale with motive")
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
