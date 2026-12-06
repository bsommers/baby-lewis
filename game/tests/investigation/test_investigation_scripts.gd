extends "res://tests/test_case.gd"
## clue_spot.gd and deduction_board.gd (W1-D).

const ClueSpot: GDScript = preload("res://scripts/investigation/clue_spot.gd")
const Board: GDScript = preload("res://scripts/investigation/deduction_board.gd")
var cb: Node
var found: Array = []


func before_each() -> void:
	cb = autoload("Casebook")
	cb.load_case("case01_water_is_clean")
	found.clear()


func _on_clue(id: String, source: String) -> void:
	found.append([id, source])


func test_clue_spot_examine_writes_casebook() -> void:
	var ev: Node = autoload("Events")
	ev.clue_found.connect(_on_clue)
	var spot: Area3D = ClueSpot.new()
	spot.spot_id = "golden_square_cup"
	eq(spot.resolve_clues(), PackedStringArray(["metal_cup"]), "clues from the case")
	eq(spot.prompt_text(), "Examine the cup", "prompt from the case")
	eq(spot.examine(), PackedStringArray(["metal_cup"]), "first examine adds the clue")
	eq(spot.examine(), PackedStringArray(), "second examine adds nothing")
	ev.clue_found.disconnect(_on_clue)
	check(cb.has_clue("metal_cup") and spot.examined, "casebook written")
	eq(found, [["metal_cup", "examine"]], "clue_found emitted once")
	spot.free()


func test_clue_spot_export_override_and_requires() -> void:
	var spot: Area3D = ClueSpot.new()
	spot.spot_id = "custom"
	spot.clue_ids = PackedStringArray(["river_mud"])
	eq(spot.examine(), PackedStringArray(["river_mud"]), "exported clue ids win")
	cb.case_data["spots"]["gated"] = {"location": "golden_square", "clues": ["night_watch"], "requires": ["flag:lamp_lit"]}
	spot.spot_id = "gated"
	spot.clue_ids = PackedStringArray()
	eq(spot.examine(), PackedStringArray(), "gated spot is inert")
	cb.flags["lamp_lit"] = true
	eq(spot.examine(), PackedStringArray(["night_watch"]), "opens when requires hold")
	spot.free()


func test_clue_spot_focus_geometry() -> void:
	var at: Vector3 = Vector3(0, 1, -1.5)
	check(ClueSpot.is_focused_at(at, Vector3(0, 1, 0), Vector3(0, 0, -1), 2.0, 6.0, false, 0.8), "near and looking")
	check(not ClueSpot.is_focused_at(at, Vector3(0, 1, 0), Vector3(0, 0, 1), 2.0, 6.0, false, 0.8), "near, looking away")
	check(not ClueSpot.is_focused_at(Vector3(0, 1, -4), Vector3(0, 1, 0), Vector3(0, 0, -1), 2.0, 6.0, false, 0.8), "too far")
	check(ClueSpot.is_focused_at(Vector3(0, 1, -4), Vector3(0, 1, 0), Vector3(0, 0, 1), 2.0, 6.0, true, 0.8), "keen eye at 4 m, any facing")
	check(not ClueSpot.is_focused_at(Vector3(0, 1, -7), Vector3(0, 1, 0), Vector3(0, 0, -1), 2.0, 6.0, true, 0.8), "keen eye limit")


func test_board_links_and_submit() -> void:
	var b: RefCounted = Board.new(cb)
	check(not b.toggle("clue:metal_cup"), "cannot pin an unheld clue")
	for c: String in ["no_pump_water", "metal_cup", "quick_death", "river_mud"]:
		cb.add_clue(c)
	eq(b.available_inputs().size(), 4, "held clues listed; initial fact hidden")
	check(b.toggle("clue:metal_cup") and b.toggle("clue:no_pump_water"), "pin two")
	eq(b.submit()["reason"], "wrong_link", "two of three is a wrong link")
	eq(cb.composure, cb.MAX_COMPOSURE - 1, "wrong link cost")
	check(b.toggle("clue:quick_death"), "pin third")
	check(not b.toggle("clue:river_mud"), "board holds at most 3")
	eq(b.candidate(), "d_not_cholera", "candidate")
	var r: Dictionary = b.submit()
	check(r["ok"] and r["fact"] == "not_cholera", "submit ok")
	eq(b.links.size(), 0, "board cleared")
	check(b.available_inputs().any(func(x: Dictionary) -> bool: return x["ref"] == "fact:not_cholera"), "derived fact can be pinned")
	check(b.toggle("fact:not_cholera") and b.toggle("fact:not_cholera") and b.links.is_empty(), "toggle unpins")


func test_board_hint_weakens_with_composure() -> void:
	var b: RefCounted = Board.new(cb)
	eq(b.hint()["deduction_id"], "", "no hint when nothing is ready")
	cb.add_clue("quick_death")
	cb.add_clue("healthy_household")
	var h: Dictionary = b.hint()
	eq(h["deduction_id"], "d_not_cholera_household", "ready deduction")
	eq(h["level"], 2, "full composure: full hint")
	cb.change_composure(-3)
	eq(b.hint()["level"], 1, "lower composure: weaker hint")
	cb.change_composure(-2)
	eq(b.hint()["level"], 0, "zero composure: vaguest hint")
	eq((b.hint()["refs"] as PackedStringArray).size(), 0, "no refs at level 0")


func test_board_accusations() -> void:
	var b: RefCounted = Board.new(cb)
	eq(b.available_accusations(), PackedStringArray(), "none at start")
	cb.set_fact("not_cholera")
	cb.set_fact("motive")
	check("accuse_slade" in b.available_accusations(), "slade available")
	check(b.accuse("accuse_slade"), "board accuse passes through")
