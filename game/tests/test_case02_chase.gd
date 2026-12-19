extends "res://tests/test_base.gd"
## The Crale chase and the ending: the confrontation starts it, he can really be run down in either order with the
## player's own movement, he escapes if left alone, and every outcome reaches the right ending text.

func _boot() -> Node:
	var root: Node = (load("res://scenes/case02_main.tscn") as PackedScene).instantiate()
	tree.root.add_child(root)
	await _frames(2)
	return root


func _done(root: Node) -> void:
	tree.paused = false
	DialogRunner.stop()
	root.queue_free()
	await tree.process_frame


func _frames(n: int) -> void:
	for i: int in n:
		await tree.physics_frame


func _dir(root: Node) -> Case02Director:
	return root.get_node("Director") as Case02Director


func _chase(root: Node) -> CraleChase:
	return root.get_node("Chase") as CraleChase


## Into the boiler house with the motive, then the real dialogue: present the receipt and pick an order.
func _confront(root: Node, choice: String) -> void:
	var d: Case02Director = _dir(root)
	for f: String in ["works_known", "tainted_in_works", "motive"]:
		Casebook.set_fact(f)
	Casebook.set_fact("not_plague")
	check(Casebook.accuse("accuse_crale", PackedStringArray()), "accuse him first")
	Casebook.add_clue("chemist_receipt", "examine")
	d.go("boiler_house")
	await _frames(2)
	root.get_node("Player").global_position = (d.scene.get_node("crale") as Node3D).global_position + Vector3(0, 0, 1.0)
	check(d.talk(), "talk to Crale")
	DialogRunner.advance()
	DialogRunner.present("clue:chemist_receipt")
	for i: int in 20:
		if not DialogRunner.is_running():
			break
		if DialogRunner.is_choosing():
			DialogRunner.choose(0 if choice == "valve" else 1)
		else:
			DialogRunner.advance()
	check(not DialogRunner.is_running(), "the confrontation ends")


## Holds forward and sprint toward +z until the chase is settled.
func _sprint_after_him(root: Node) -> void:
	var player: Node = root.get_node("Player")
	player.set("input_override", Vector2(0, 1))
	player.set("cam_yaw_override", PI)
	player.set("sprint_override", true)
	var route: Array[Vector2] = ChaseCourse.route()
	for i: int in 900:
		if _chase(root).over:
			break
		# Weave through the gap in each cart or stall ahead; run straight otherwise.
		var p: Vector3 = (player as Node3D).global_position
		var steer: float = 0.0
		for pt: Vector2 in route:
			if p.z < pt.y and p.z > pt.y - 4.0:
				steer = clampf((pt.x - p.x) * 3.0, -1.0, 1.0)
				break
		player.set("input_override", Vector2(steer * STEER_SIGN, 1))
		await tree.physics_frame
	player.set("input_override", null)
	player.set("cam_yaw_override", null)


const STEER_SIGN: float = -1.0


func _free_valve(root: Node) -> void:
	var d: Case02Director = _dir(root)
	root.get_node("Player").global_position = d.scene.to_global(Case02Director.VALVE_STAND)
	check(d.try_free_valve(), "the valve frees")


func test_crale_is_there_to_confront_and_stays_if_nothing_is_proved() -> void:
	var root: Node = await _boot()
	_dir(root).go("boiler_house", true)
	check(_chase(root).body != null, "Crale can be seen")
	DialogRunner.start("crale_confrontation")
	DialogRunner.advance()
	DialogRunner.choose(1)
	DialogRunner.advance()
	check(not DialogRunner.is_running(), "he sends her away")
	check(not _chase(root).started, "no chase without proof")
	await _done(root)


func test_chase_him_first_catch_then_valve() -> void:
	var root: Node = await _boot()
	await _confront(root, "crale")
	var c: CraleChase = _chase(root)
	var d: Case02Director = _dir(root)
	check(c.started and c.first == "crale", "the chase is on")
	check(d.nearest_npc() == null, "nobody left to talk to")
	check(is_equal_approx(d.pressure.seconds_left(), CraleChase.BOILER_CHASE_FIRST), "boiler clock reset")
	d.scene.get_node("Level").emit_signal("exit_requested", "works_gate")
	await _frames(2)
	await _sprint_after_him(root)
	check(c.over and c.caught, "a sprinting player catches him (he is at %.1f)" % c.street_z())
	check(d.location_id == "works_gate", "no travel link fired mid-chase")
	check(not c.ended, "the boiler is still to do")
	d.go("boiler_house", true)
	await _frames(2)
	check(c.body == null and d.nearest_npc() == null, "he is not back in the boiler house")
	_free_valve(root)
	await _frames(2)
	var ending: Node = root.get_node("Ending")
	check(ending.get("visible") and tree.paused, "the ending shows")
	check((ending.get("title_label") as Label).text == "Case closed", "clean ending")
	check("Scotland Yard" in (ending.get("body_label") as Label).text, "it says he was caught")
	check("valve held" in (ending.get("body_label") as Label).text, "it says the Works were saved")
	(ending.get("stay_button") as Button).pressed.emit()
	check(not ending.get("visible") and not tree.paused, "Look around closes it")
	await _done(root)


func test_valve_first_he_can_still_be_caught_by_sprinting() -> void:
	var root: Node = await _boot()
	await _confront(root, "valve")
	var c: CraleChase = _chase(root)
	check(c.first == "valve", "valve first")
	_free_valve(root)
	# Four seconds for the trip to the valve and on to the yard door.
	await _frames(240)
	check(not c.ended, "he is still at large")
	_dir(root).scene.get_node("Level").emit_signal("exit_requested", "works_gate")
	await _frames(2)
	await _sprint_after_him(root)
	check(c.caught, "still catchable (he is at %.1f)" % c.street_z())
	check(c.ended, "both settled, the case ends")
	await _done(root)


func test_left_alone_he_escapes_and_the_works_go_up() -> void:
	var root: Node = await _boot()
	await _confront(root, "crale")
	var c: CraleChase = _chase(root)
	var d: Case02Director = _dir(root)
	c.step(60.0)
	check(c.over and not c.caught, "he gets away")
	d.pressure.step(CraleChase.BOILER_CHASE_FIRST + 1.0)
	check(d.pressure.has_burst, "the boiler bursts")
	c.step(0.1)
	check(not c.ended, "the blast plays before the ending")
	d.beat.step(d.beat.duration + 0.1)
	c.step(0.1)
	check(c.ended, "then the case ends")
	var ending: Node = root.get_node("Ending")
	check("not caught" in (ending.get("body_label") as Label).text, "it says he escaped")
	check("went up" in (ending.get("body_label") as Label).text, "it says the Works were lost")
	check((ending.get("title_label") as Label).text == "Case closed, at a cost", "costly ending")
	await _done(root)


func test_his_way_out_is_clear() -> void:
	var root: Node = await _boot()
	var d: Case02Director = _dir(root)
	var player: CharacterBody3D = root.get_node("Player") as CharacterBody3D
	d.go("boiler_house", true)
	await _frames(3)
	var from: Vector3 = (d.scene.get_node("crale") as Node3D).global_position
	var door: Vector3 = (d.scene.get_node("Level/Exit_works_gate") as Node3D).global_position
	var run: Vector3 = door - from
	run.y = 0.0
	var at: Transform3D = Transform3D(Basis.IDENTITY, Vector3(from.x, 0.2, from.z))
	check(not player.test_move(at, run - run.normalized() * 0.8), "the boiler house floor to the yard door is clear")
	d.go("works_gate", true)
	await _frames(3)
	var street: Transform3D = Transform3D(Basis.IDENTITY, Vector3(0, 0.3, CraleChase.CLARA_Z))
	# The carts and stalls leave a gap each: walking the gaps in turn is clear.
	var at_x: float = 0.0
	var at_z: float = CraleChase.CLARA_Z
	for pt: Vector2 in ChaseCourse.route() + [Vector2(0.0, CraleChase.END_Z - 0.5)]:
		var leg: Vector3 = Vector3(pt.x - at_x, 0, pt.y - at_z)
		var from_t: Transform3D = Transform3D(Basis.IDENTITY, Vector3(at_x, 0.3, at_z))
		check(not player.test_move(from_t, leg), "the street is clear through the gap at z=%.0f" % pt.y)
		at_x = pt.x
		at_z = pt.y
	await _done(root)


func test_everyone_to_talk_to_has_a_body() -> void:
	var root: Node = await _boot()
	var d: Case02Director = _dir(root)
	var seen: int = 0
	for place: String in ["palace_yard", "works_gate", "boiler_house"]:
		d.go(place, true)
		await _frames(2)
		for n: Node in tree.get_nodes_in_group("npc"):
			if not d.scene.is_ancestor_of(n):
				continue
			seen += 1
			var figure: Node = _chase(root).body if n.name == "crale" else n.get_node_or_null("Figure")
			check(figure != null and CharacterLoader.find_skeleton(figure) != null, "%s has a body" % n.name)
	check(seen == 6, "six people to talk to, saw %d" % seen)
	await _done(root)


func test_carts_block_the_street_but_not_the_gap() -> void:
	var root: Node = await _boot()
	var d: Case02Director = _dir(root)
	var player: CharacterBody3D = root.get_node("Player") as CharacterBody3D
	d.go("works_gate", true)
	_chase(root).started = true
	ChaseCourse.build(d.scene)
	await _frames(3)
	var o: Dictionary = ChaseCourse.OBSTACLES[0]
	var start: Transform3D = Transform3D(Basis.IDENTITY, Vector3(float(o["x"]), 0.3, float(o["z"]) - 3.0))
	check(player.test_move(start, Vector3(0, 0, 6.0)), "a cart stops her running straight into it")
	await _done(root)


func test_obstacles_slow_him_and_the_court_cuts_him_off() -> void:
	check(ChaseCourse.slow_at(-30.0) < 1.0 and ChaseCourse.slow_at(-26.0) == 1.0, "slow only by the carts")
	var root: Node = await _boot()
	await _confront(root, "crale")
	var c: CraleChase = _chase(root)
	var d: Case02Director = _dir(root)
	d.scene.get_node("Level").emit_signal("exit_requested", "works_gate")
	await _frames(2)
	var player: Node3D = root.get_node("Player")
	c.step(1.0)
	var before: float = c.street_z()
	player.global_position = Vector3(ChaseCourse.COURT_END_X - 1.0, 0.1, ChaseCourse.COURT_Z)
	c.step(0.02)
	check(player.global_position.z > before + 2.0, "the court puts her ahead of him (he is at %.1f)" % before)
	check(c.street_z() < player.global_position.z, "and he is still behind her")
	await _done(root)
