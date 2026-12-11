extends "res://tests/test_case.gd"
## Case 2 data ("Explosion in the Chocolate Factory"): validator rules and solvability.

const CASE_ID: String = "case02_chocolate_factory"
var cb: Node


func before_each() -> void:
	cb = autoload("Casebook")
	cb.load_case(CASE_ID)


func test_case_loads() -> void:
	eq(cb.case_id, CASE_ID, "case id")
	eq(cb.composure, cb.MAX_COMPOSURE, "full composure")


## Mirrors the factory's mystery.validate rules: every spot, clue and gate resolves, and every gating
## fact has two deductions.
func test_case_data_rules() -> void:
	var cd: Dictionary = cb.case_data
	var locs: Dictionary = cd["locations"]
	var spot_clues: Dictionary = {}
	for s: String in cd["spots"]:
		check(locs.has(cd["spots"][s]["location"]), "spot %s location" % s)
		for c: String in cd["spots"][s]["clues"]:
			check(cd["clues"].has(c), "spot %s clue %s exists" % [s, c])
			spot_clues[c] = true
	for n: String in cd["npcs"]:
		check(locs.has(cd["npcs"][n]["location"]), "npc %s location" % n)
	for c: String in cd["clues"]:
		var src: Variant = cd["clues"][c].get("source", [])
		var srcs: Array = src if src is Array else [src]
		check(not srcs.is_empty(), "clue %s has a source" % c)
		for s: String in srcs:
			if s.begins_with("spot:"):
				check(cd["spots"].has(s.substr(5)) and c in cd["spots"][s.substr(5)]["clues"], "clue %s source %s matches the spot" % [c, s])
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
	for d: Dictionary in cd["deductions"]:
		for r: String in d["requires"]:
			var id: String = r.substr(r.find(":") + 1)
			if r.begins_with("clue:"):
				check(cd["clues"].has(id), "deduction %s clue %s exists" % [d["id"], id])
			elif r.begins_with("fact:"):
				check(cd["facts"].has(id), "deduction %s fact %s exists" % [d["id"], id])
	var correct: int = 0
	for a: Dictionary in cd["accusations"]:
		correct += 1 if bool(a.get("correct", false)) else 0
	eq(correct, 1, "exactly one correct accusation")


func test_case_is_solvable_by_closure() -> void:
	check(_solve([]), "solver reaches the correct accusation")
	check(cb.accuse("accuse_crale", PackedStringArray()), "solver can accuse Crale")


## Each of the two routes to a gating fact must work alone: dropping either one still solves the case.
func test_each_route_is_enough() -> void:
	var cd: Dictionary = cb.case_data
	var by_fact: Dictionary = {}
	for d: Dictionary in cd["deductions"]:
		var f: String = String(d["yields"])
		if not by_fact.has(f):
			by_fact[f] = []
		by_fact[f].append(String(d["id"]))
	for f: String in by_fact:
		var ids: Array = by_fact[f]
		if ids.size() < 2:
			continue
		for skip: String in ids:
			cb.load_case(CASE_ID)
			check(_solve([skip]), "still solvable without %s" % skip)


func test_wrong_accusations_fail() -> void:
	_solve([])
	check(not cb.accuse("accuse_penhallow", PackedStringArray()), "owner is a red herring")
	check(not cb.accuse("accuse_garrick", PackedStringArray()), "carter is a red herring")
	check(cb.accuse("accuse_crale", PackedStringArray()), "Crale is correct")


## Closure over open locations, spots, dialog clues of reachable NPCs and deductions, ignoring the
## deductions named in `skip`. Returns whether the accusation facts are reached.
func _solve(skip: Array) -> bool:
	var cd: Dictionary = cb.case_data
	var gates: Dictionary = cd.get("gates", {})
	var changed: bool = true
	var guard: int = 0
	while changed and guard < 100:
		changed = false
		guard += 1
		for s: String in cd["spots"]:
			var sp: Dictionary = cd["spots"][s]
			if _all(gates.get("locations", {}).get(sp["location"], [])):
				for c: String in sp["clues"]:
					changed = cb.add_clue(c) or changed
				if sp.has("item") and cb.item_count(String(sp["item"])) == 0:
					cb.add_item(String(sp["item"]))
					changed = true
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
			if String(d["id"]) in skip:
				continue
			var f: String = String(d["yields"]).substr(5)
			if not cb.has_fact(f) and _all(d["requires"]):
				cb.set_fact(f)
				changed = true
	return cb.has_fact("motive") and cb.has_fact("not_plague")


func _all(refs: Array) -> bool:
	for r: String in refs:
		if not cb.check(r):
			return false
	return true
