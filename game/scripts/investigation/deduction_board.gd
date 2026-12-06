extends RefCounted
## Deduction board logic (spec/06): the player links 2-3 clues/facts and submits; a UI sits on top later.
## Talks to the Casebook autoload (or any node with the same API, for tests). No scene dependencies.
##   var board = preload("res://scripts/investigation/deduction_board.gd").new()
##   board.toggle("clue:metal_cup"); board.toggle("clue:no_pump_water"); board.toggle("clue:quick_death")
##   board.submit()  # -> {ok, deduction_id, fact}

const MIN_LINKS: int = 2
const MAX_LINKS: int = 3

var casebook: Variant  # Casebook autoload or a node with the same API
var links: PackedStringArray = []


func _init(book: Node = null) -> void:
	casebook = book if book != null else (Engine.get_main_loop() as SceneTree).root.get_node("Casebook")


## Everything the player can pin on the board: held clues, then facts that are not initial.
func available_inputs() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var cd: Dictionary = casebook.case_data
	var clue_defs: Dictionary = cd.get("clues", {})
	var keys: Array = casebook.clues.keys()
	keys.sort()
	for c: String in keys:
		var def: Dictionary = clue_defs.get(c, {})
		out.append({"ref": "clue:" + c, "kind": "clue", "name": def.get("name", c), "text": def.get("text", ""), "tag": def.get("tag", "")})
	var fact_defs: Dictionary = cd.get("facts", {})
	var fkeys: Array = casebook.facts.keys()
	fkeys.sort()
	for f: String in fkeys:
		var fdef: Dictionary = fact_defs.get(f, {})
		if bool(fdef.get("initial", false)):
			continue
		out.append({"ref": "fact:" + f, "kind": "fact", "name": fdef.get("name", f), "text": fdef.get("text", ""), "tag": ""})
	return out


## Pin or unpin an input. Returns false when it is not held or the board is full.
func toggle(ref: String) -> bool:
	var i: int = links.find(ref)
	if i >= 0:
		links.remove_at(i)
		return true
	if links.size() >= MAX_LINKS or not casebook.check(ref):
		return false
	links.append(ref)
	return true


func clear() -> void:
	links.clear()


func can_submit() -> bool:
	return links.size() >= MIN_LINKS


## The deduction the current links form, or "" (the UI must not reveal this before submit).
func candidate() -> String:
	return String(casebook.find_deduction_for(links).get("id", ""))


## Submit the links. A wrong link costs composure (Casebook.try_deduction). Clears the board on success.
func submit() -> Dictionary:
	if not can_submit():
		return {"ok": false, "deduction_id": "", "fact": "", "reason": "need_more_links"}
	var d: Dictionary = casebook.find_deduction_for(links)
	var did: String = String(d.get("id", ""))
	var ok: bool = casebook.try_deduction(did, links)
	var fact: String = String(d.get("yields", "")).trim_prefix("fact:") if ok else ""
	if ok:
		links.clear()
	return {"ok": ok, "deduction_id": did, "fact": fact, "reason": "" if ok else "wrong_link"}


## Deductions the player could make now (every input held, result not yet known).
func ready_deductions() -> PackedStringArray:
	var out: PackedStringArray = []
	for d: Dictionary in casebook.case_data.get("deductions", []):
		var fact: String = String(d.get("yields", "")).trim_prefix("fact:")
		if casebook.has_fact(fact) or d.get("id", "") in out:
			continue
		var all: bool = true
		for r: String in d.get("requires", []):
			all = all and casebook.check(r)
		if all:
			out.append(String(d.get("id", "")))
	return out


## Hint that weakens with composure (spec/06). level 2: names every input; 1: names one input;
## 0: only says a deduction is possible. Empty deduction_id when nothing is ready.
func hint() -> Dictionary:
	var ready: PackedStringArray = ready_deductions()
	if ready.is_empty():
		return {"deduction_id": "", "level": 0, "refs": PackedStringArray()}
	var d: Dictionary = casebook.find_deduction(ready[0])
	var ratio: float = float(casebook.composure) / float(casebook.MAX_COMPOSURE)
	var level: int = 2 if ratio > 0.6 else (1 if ratio > 0.2 else 0)
	var req: PackedStringArray = PackedStringArray(d.get("requires", []))
	var refs: PackedStringArray = req if level == 2 else (req.slice(0, 1) if level == 1 else PackedStringArray())
	return {"deduction_id": ready[0], "level": level, "refs": refs}


## Accusations whose requirements the player holds (the accusation scene offers these).
func available_accusations() -> PackedStringArray:
	var out: PackedStringArray = []
	for a: Dictionary in casebook.case_data.get("accusations", []):
		var all: bool = true
		for r: String in a.get("requires", []):
			all = all and casebook.check(r)
		if all:
			out.append(String(a.get("id", "")))
	return out


func accuse(accusation_id: String) -> bool:
	return casebook.accuse(accusation_id, links)
