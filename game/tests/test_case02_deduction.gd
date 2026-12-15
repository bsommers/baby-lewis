extends "res://tests/test_base.gd"
## The Case 2 deduction screen: opens and closes on its key, links clues through its buttons, charges composure
## for a wrong link, and lets a player get from Palace Yard to the explosion without setting any state by hand.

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


func _key(action: String) -> void:
	var e: InputEventAction = InputEventAction.new()
	e.action = action
	e.pressed = true
	tree.root.push_input(e)


func _screen(root: Node) -> Node:
	return root.get_node("Deduction")


## Pins the refs by pressing their buttons, then presses Link.
func _link(screen: Node, refs: Array) -> void:
	for ref: String in refs:
		var b: Button = screen.call("input_button", ref)
		check(b != null, "no button for %s" % ref)
		if b != null:
			b.button_pressed = true
	(screen.get("link_button") as Button).pressed.emit()


## Presses an accusation twice: once to choose, once to confirm.
func _accuse(screen: Node, id: String) -> void:
	for i: int in 2:
		var b: Button = screen.call("accuse_button", id)
		check(b != null, "no accusation %s" % id)
		if b != null:
			b.pressed.emit()


func _examine(root: Node, id: String) -> void:
	var d: Case02Director = root.get_node("Director") as Case02Director
	d.examine(d.scene.get_node(id) as Node3D)


func test_key_opens_pauses_and_closes() -> void:
	var root: Node = await _boot()
	var s: Node = _screen(root)
	check(not s.get("visible"), "hidden at start")
	_key("casebook")
	check(s.get("visible"), "the casebook key opens it")
	check(tree.paused, "the game pauses while it is open")
	_key("casebook")
	check(not s.get("visible"), "the key closes it")
	check(not tree.paused, "the game resumes")
	_key("casebook")
	_key("ui_cancel")
	check(not s.get("visible") and not tree.paused, "Esc closes it")
	await _done(root)


func test_stays_shut_during_dialog() -> void:
	var root: Node = await _boot()
	check(DialogRunner.start("steward_interview"), "dialog starts")
	_key("casebook")
	check(not _screen(root).get("visible"), "no casebook over a conversation")
	await _done(root)


func test_link_limits_wrong_and_right() -> void:
	var root: Node = await _boot()
	var s: Node = _screen(root)
	for id: String in ["sick_list", "surgeon_note", "refreshment_table", "dropped_tin"]:
		_examine(root, id)
	s.call("open")
	var link: Button = s.get("link_button")
	check(link.disabled, "nothing pinned, Link is off")
	(s.call("input_button", "clue:no_rice_water") as Button).button_pressed = true
	check(link.disabled, "one pin is not enough")
	(s.call("input_button", "clue:bill_division") as Button).button_pressed = true
	check(not link.disabled, "two pins can be linked")
	(s.call("input_button", "clue:croton_taste") as Button).button_pressed = true
	var fourth: Button = s.call("input_button", "clue:penhallow_label")
	fourth.button_pressed = true
	check(not fourth.button_pressed, "a fourth pin is refused")
	link.pressed.emit()
	check(Casebook.composure == Casebook.MAX_COMPOSURE - 1, "a wrong link costs composure")
	check("do not connect" in (s.get("result_label") as Label).text, "it says the link failed")
	for ref: String in ["clue:no_rice_water", "clue:bill_division", "clue:croton_taste"]:
		(s.call("input_button", ref) as Button).button_pressed = false
	_link(s, ["clue:no_rice_water", "clue:members_same_hour"])
	check(Casebook.has_fact("not_plague"), "the right link sets the fact")
	check(Casebook.composure == Casebook.MAX_COMPOSURE - 1, "a right link costs nothing")
	check(s.call("input_button", "fact:not_plague") != null, "the new fact is listed")
	await _done(root)


func test_case_is_winnable_as_far_as_the_explosion() -> void:
	var root: Node = await _boot()
	var d: Case02Director = root.get_node("Director") as Case02Director
	var s: Node = _screen(root)
	for id: String in ["sick_list", "surgeon_note", "refreshment_table", "dropped_tin"]:
		_examine(root, id)
	check(not d.go("works_gate"), "the gate is shut before the deduction")
	s.call("open")
	_link(s, ["clue:members_same_hour", "clue:penhallow_label"])
	s.call("close")
	check(d.go("works_gate"), "works_gate opens")
	await _frames(2)
	for id: String in ["cart_seals", "gate_book"]:
		_examine(root, id)
	s.call("open")
	_link(s, ["clue:seals_intact", "clue:only_milk_chocolate"])
	s.call("close")
	check(d.go("boiling_house"), "boiling_house opens")
	await _frames(2)
	_examine(root, "foreman_desk")
	check(d.go("boiler_house"), "boiler_house opens")
	await _frames(2)
	_examine(root, "stoker_board")
	s.call("open")
	var left: float = d.pressure.seconds_left()
	await _frames(20)
	check(is_equal_approx(d.pressure.seconds_left(), left), "the boiler waits while the casebook is open")
	_link(s, ["clue:chemist_receipt", "clue:conduit_shares"])
	s.call("close")
	check(Casebook.has_fact("motive"), "motive found")
	root.get_node("Player").global_position = (d.scene.get_node("crale") as Node3D).global_position
	check(not d.talk(), "Crale waits for the accusation")
	s.call("open")
	_link(s, ["clue:members_same_hour", "clue:no_rice_water"])
	_accuse(s, "accuse_crale")
	check(bool(Casebook.flags.get("case_solved", false)), "the case is solved")
	check("Case solved" in (s.get("result_label") as Label).text, "it says so")
	check("boiler" in (s.get("result_label") as Label).text, "it warns that the boiler is still climbing")
	check(s.call("accuse_button", "accuse_crale") == null, "nothing left to accuse")
	s.call("close")
	check(d.talk(), "Crale will talk once accused")
	DialogRunner.stop()
	d.pressure.step(d.pressure.duration + 1.0)
	check(bool(Casebook.flags.get("exploded", false)), "the boiler goes up")
	await _done(root)


func test_wrong_accusation_needs_grounds_and_a_second_press() -> void:
	var root: Node = await _boot()
	var s: Node = _screen(root)
	s.call("open")
	for id: String in ["accuse_crale", "accuse_penhallow", "accuse_garrick"]:
		check(s.call("accuse_button", id) == null, "%s offered with no grounds" % id)
	s.call("close")
	for id: String in ["sick_list", "dropped_tin"]:
		_examine(root, id)
	s.call("open")
	_link(s, ["clue:members_same_hour", "clue:penhallow_label"])
	var b: Button = s.call("accuse_button", "accuse_penhallow")
	check(b != null, "grounds to accuse Miss Penhallow")
	check(s.call("accuse_button", "accuse_crale") == null, "no grounds against Crale yet")
	b.pressed.emit()
	check(Casebook.composure == Casebook.MAX_COMPOSURE, "one press accuses nobody")
	b.pressed.emit()
	check(Casebook.composure == Casebook.MAX_COMPOSURE - 1, "a wrong accusation costs composure")
	check(not bool(Casebook.flags.get("case_solved", false)), "not solved")
	check("does not hold" in (s.get("result_label") as Label).text, "it says the charge failed")
	await _done(root)
