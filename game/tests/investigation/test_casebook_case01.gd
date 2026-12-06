extends "res://tests/test_case.gd"
## Case 1 data + Casebook deductions/accusations (W1-D).

const CASE_ID: String = "case01_water_is_clean"
var cb: Node
var seen: Array = []


func before_each() -> void:
	cb = autoload("Casebook")
	cb.load_case(CASE_ID)
	seen.clear()


func _record_deduction(id: String, ok: bool) -> void:
	seen.append(["deduction", id, ok])


func _record_accusation(id: String, ok: bool) -> void:
	seen.append(["accusation", id, ok])


func test_load_applies_initial_state() -> void:
	eq(cb.case_id, CASE_ID, "case id")
	check(cb.has_fact("has_coin"), "initial fact has_coin")
	eq(cb.item_count("coin"), 1, "initial coin")
	eq(cb.composure, cb.MAX_COMPOSURE, "full composure")


func test_correct_deduction_sets_fact() -> void:
	var ev: Node = autoload("Events")
	ev.deduction_attempted.connect(_record_deduction)
	for c: String in ["no_pump_water", "metal_cup", "quick_death"]:
		cb.add_clue(c)
	var ok: bool = cb.try_deduction("d_not_cholera", PackedStringArray(["clue:quick_death", "clue:metal_cup", "clue:no_pump_water"]))
	ev.deduction_attempted.disconnect(_record_deduction)
	check(ok, "deduction succeeds in any order")
	check(cb.has_fact("not_cholera"), "fact set")
	eq(cb.composure, cb.MAX_COMPOSURE, "no composure lost")
	check(seen.has(["deduction", "d_not_cholera", true]), "signal emitted")


func test_second_route_and_bare_ids() -> void:
	cb.add_clue("quick_death")
	cb.add_clue("healthy_household")
	check(cb.try_deduction("", PackedStringArray(["healthy_household", "quick_death"])), "empty id matches by inputs; bare ids read as clues")
	check(cb.has_fact("not_cholera"), "second route yields the same fact")


func test_wrong_link_costs_composure() -> void:
	var ev: Node = autoload("Events")
	ev.deduction_attempted.connect(_record_deduction)
	cb.add_clue("metal_cup")
	cb.add_clue("river_mud")
	check(not cb.try_deduction("d_not_cholera", PackedStringArray(["clue:metal_cup", "clue:river_mud"])), "wrong inputs fail")
	check(not cb.try_deduction("d_not_cholera", PackedStringArray(["clue:no_pump_water", "clue:metal_cup", "clue:quick_death"])), "unheld inputs fail")
	check(not cb.try_deduction("nope", PackedStringArray(["clue:metal_cup", "clue:river_mud"])), "unknown deduction fails")
	ev.deduction_attempted.disconnect(_record_deduction)
	eq(cb.composure, cb.MAX_COMPOSURE - 3, "one composure per wrong link")
	check(not cb.has_fact("not_cholera"), "no fact on failure")
	check(seen.has(["deduction", "d_not_cholera", false]), "failure signal")
	for i: int in 10:
		cb.try_deduction("nope", PackedStringArray())
	eq(cb.composure, 0, "composure floors at 0 (no game over)")


func test_accusations() -> void:
	var ev: Node = autoload("Events")
	ev.accusation_made.connect(_record_accusation)
	check(not cb.accuse("accuse_slade", PackedStringArray()), "too early")
	eq(cb.composure, cb.MAX_COMPOSURE - 1, "early accusation costs composure")
	cb.set_fact("not_cholera")
	cb.add_clue("shabby_gentleman")
	check(not cb.accuse("accuse_okafor", PackedStringArray()), "wrong suspect fails even with requirements")
	cb.set_fact("motive")
	check(not cb.accuse("accuse_slade", PackedStringArray(["clue:cesspit_report"])), "bluffed evidence fails")
	check(cb.accuse("accuse_slade", PackedStringArray(["fact:motive"])), "correct accusation")
	ev.accusation_made.disconnect(_record_accusation)
	check(bool(cb.flags.get("case_solved", false)), "case_solved flag")
	check(seen.has(["accusation", "accuse_slade", true]) and seen.has(["accusation", "accuse_okafor", false]), "signals")


## Mirrors the factory's mystery.validate rules on the shipped data, so a broken edit fails here too.
func test_case_data_rules() -> void:
	var cd: Dictionary = cb.case_data
	var spots: Dictionary = cd.get("spots", {})
	var spot_clues: Dictionary = {}
	for s: String in spots:
		check((cd.get("locations", {}) as Dictionary).has(spots[s]["location"]), "spot %s location" % s)
		for c: String in spots[s]["clues"]:
			spot_clues[c] = true
	for c: String in cd["clues"]:
		var srcs: Array = cd["clues"][c].get("source", []) if cd["clues"][c].get("source") is Array else [cd["clues"][c].get("source", "")]
		var has_src: bool = spot_clues.has(c)
		for s: String in srcs:
			has_src = has_src or s.begins_with("dialog:")
		check(has_src, "clue %s has a source" % c)
	var gating: Dictionary = {}
	for a: Dictionary in cd["accusations"]:
		for r: String in a["requires"]:
			if r.begins_with("fact:"):
				gating[r.substr(5)] = true
	for kind: String in ["locations", "npcs"]:
		var g: Dictionary = cd.get("gates", {}).get(kind, {})
		for k: String in g:
			for r: String in g[k]:
				if r.begins_with("fact:"):
					gating[r.substr(5)] = true
	for f: String in gating:
		var n: int = 0
		for d: Dictionary in cd["deductions"]:
			if d["yields"] == "fact:" + f:
				n += 1
		check(n >= 2, "gating fact %s has >= 2 deductions (has %d)" % [f, n])
	# the dialog agent's okafor_interview uses these ids
	for c: String in ["shabby_gentleman", "new_coins", "metal_cup"]:
		check(cd["clues"].has(c), "clue %s exists" % c)


## A tiny solver: closure over open locations, spots, dialog-sourced clues of reachable NPCs and
## deductions must reach the correct accusation.
func test_case_is_solvable_by_closure() -> void:
	var cd: Dictionary = cb.case_data
	var gates: Dictionary = cd.get("gates", {})
	var changed: bool = true
	var guard: int = 0
	while changed and guard < 100:
		changed = false
		guard += 1
		for s: String in cd["spots"]:
			var loc: String = cd["spots"][s]["location"]
			if _all(gates.get("locations", {}).get(loc, [])):
				for c: String in cd["spots"][s]["clues"]:
					changed = cb.add_clue(c) or changed
		for n: String in cd["npcs"]:
			var npc: Dictionary = cd["npcs"][n]
			if not (_all(gates.get("locations", {}).get(npc["location"], [])) and _all(gates.get("npcs", {}).get(n, []))):
				continue
			for c: String in cd["clues"]:
				var src: Variant = cd["clues"][c].get("source", "")
				var srcs: Array = src if src is Array else [src]
				if ("dialog:" + String(npc.get("dialog", ""))) in srcs:
					changed = cb.add_clue(c, "dialog") or changed
		for d: Dictionary in cd["deductions"]:
			var f: String = String(d["yields"]).substr(5)
			if not cb.has_fact(f) and _all(d["requires"]):
				cb.set_fact(f)
				changed = true
	check(cb.has_fact("motive") and cb.has_fact("not_cholera"), "solver derives the accusation facts")
	check(cb.accuse("accuse_slade", PackedStringArray()), "solver can accuse Slade")


func _all(refs: Array) -> bool:
	for r: String in refs:
		if not cb.check(r):
			return false
	return true
