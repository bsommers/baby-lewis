extends Node
## Casebook — the player's case knowledge (ARCHITECTURE.md section 3.4).
## Holds clues, facts, items and flags for the active case (`mystery/v1`, data/cases/*.json).
## Wave 0 contract; deductions and accusations implemented by W1-D (mystery runtime).
## The public API below is the contract; keep names and signatures stable.

const CASE_DIR: String = "res://data/cases"
const MAX_COMPOSURE: int = 5

var case_id: String = ""
## Parsed case JSON (mystery/v1). Empty until load_case().
var case_data: Dictionary = {}
var clues: Dictionary = {}    # clue_id -> {source: String}
var facts: Dictionary = {}    # fact_id -> true
var items: Dictionary = {}    # item_id -> count
var flags: Dictionary = {}    # flag_id -> Variant
var composure: int = MAX_COMPOSURE


func load_case(id: String) -> bool:
	var path: String = "%s/%s.json" % [CASE_DIR, id]
	if not FileAccess.file_exists(path):
		push_warning("Casebook: case %s not found" % path)
		return false
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(parsed) != TYPE_DICTIONARY or parsed.get("schema", "") != "mystery/v1":
		push_warning("Casebook: %s is not mystery/v1" % path)
		return false
	reset()
	case_id = id
	case_data = parsed
	_apply_initial_state()
	return true


## Initial facts (`initial: true`) and item counts (`items.<id>.initial`) from the case. No signals:
## this is the state before play starts.
func _apply_initial_state() -> void:
	var fs: Dictionary = case_data.get("facts", {})
	for f: String in fs:
		if bool((fs[f] as Dictionary).get("initial", false)):
			facts[f] = true
	var its: Dictionary = case_data.get("items", {})
	for it: String in its:
		var n: int = int((its[it] as Dictionary).get("initial", 0))
		if n > 0:
			items[it] = n


func reset() -> void:
	case_id = ""
	case_data = {}
	clues.clear()
	facts.clear()
	items.clear()
	flags.clear()
	composure = MAX_COMPOSURE


func add_clue(clue_id: String, source: String = "examine") -> bool:
	if clues.has(clue_id):
		return false
	clues[clue_id] = {"source": source}
	Events.clue_found.emit(clue_id, source)
	return true


func has_clue(clue_id: String) -> bool:
	return clues.has(clue_id)


func set_fact(fact_id: String) -> void:
	if facts.has(fact_id):
		return
	facts[fact_id] = true
	Events.fact_set.emit(fact_id)


func has_fact(fact_id: String) -> bool:
	return facts.has(fact_id)


func add_item(item_id: String, n: int = 1) -> void:
	items[item_id] = maxi(0, int(items.get(item_id, 0)) + n)


func item_count(item_id: String) -> int:
	return int(items.get(item_id, 0))


func change_composure(delta: int) -> void:
	composure = clampi(composure + delta, 0, MAX_COMPOSURE)
	Events.composure_changed.emit(composure, MAX_COMPOSURE)


## Evaluates a condition string used by dialog/v1 `if` and case gating:
## "fact:<id>", "clue:<id>", "item:<id>", "flag:<id>"; prefix "!" negates. Empty = true.
func check(cond: String) -> bool:
	if cond == "":
		return true
	var neg: bool = cond.begins_with("!")
	var c: String = cond.substr(1) if neg else cond
	var kind: String = c.get_slice(":", 0)
	var id: String = c.get_slice(":", 1)
	var ok: bool = false
	match kind:
		"fact": ok = has_fact(id)
		"clue": ok = has_clue(id)
		"item": ok = item_count(id) > 0
		"flag": ok = bool(flags.get(id, false))
		_: push_warning("Casebook.check: unknown condition %s" % cond)
	return ok != neg


## Applies an effect string from dialog/v1 `effects`: "fact:<id>", "clue:<id>",
## "item:<id>" / "item:-<id>" (add / remove one), "flag:<id>" (set true), "composure:<+n|-n>".
func apply_effect(effect: String) -> void:
	var kind: String = effect.get_slice(":", 0)
	var id: String = effect.get_slice(":", 1)
	match kind:
		"fact": set_fact(id)
		"clue": add_clue(id, "dialog")
		"item": add_item(id.trim_prefix("-"), -1 if id.begins_with("-") else 1)
		"flag": flags[id] = true
		"composure": change_composure(int(id))
		_: push_warning("Casebook.apply_effect: unknown effect %s" % effect)


## Deduction board entry point. `inputs` are the refs the player linked ("clue:x", "fact:y"; a bare
## id is read as a clue, then a fact). Succeeds when the linked set equals the deduction's `requires`
## (order does not matter) and the player holds every input: sets the yielded fact and returns true.
## Anything else is a wrong link: composure -1 and false. An empty `deduction_id` matches whichever
## deduction has exactly these inputs. Emits `deduction_attempted` either way.
func try_deduction(deduction_id: String, inputs: PackedStringArray) -> bool:
	var linked: PackedStringArray = _normalize_refs(inputs)
	var d: Dictionary = find_deduction(deduction_id) if deduction_id != "" else find_deduction_for(linked)
	var did: String = String(d.get("id", deduction_id))
	var ok: bool = not d.is_empty() and _same_set(linked, PackedStringArray(d.get("requires", []))) and _holds_all(linked)
	if ok:
		set_fact(String(d.get("yields", "")).trim_prefix("fact:"))
	else:
		change_composure(-1)
	Events.deduction_attempted.emit(did, ok)
	return ok


## Accusation scene. True when the accusation is the correct one and every `requires` ref holds; every
## `evidence` ref presented must be held too. A wrong suspect, missing requirements or bluffed
## evidence costs 1 composure (spec/06: no game over). Emits `accusation_made`; success sets
## flag `case_solved`.
func accuse(accusation_id: String, evidence: PackedStringArray) -> bool:
	var a: Dictionary = find_accusation(accusation_id)
	var ok: bool = not a.is_empty() and bool(a.get("correct", false)) \
		and _holds_all(PackedStringArray(a.get("requires", []))) and _holds_all(_normalize_refs(evidence))
	if ok:
		flags["case_solved"] = true
	else:
		change_composure(-1)
	Events.accusation_made.emit(accusation_id, ok)
	return ok


func find_deduction(deduction_id: String) -> Dictionary:
	for d: Dictionary in case_data.get("deductions", []):
		if d.get("id", "") == deduction_id:
			return d
	return {}


## The deduction whose `requires` is exactly this set of refs, or {}.
func find_deduction_for(refs: PackedStringArray) -> Dictionary:
	var norm: PackedStringArray = _normalize_refs(refs)
	for d: Dictionary in case_data.get("deductions", []):
		if _same_set(norm, PackedStringArray(d.get("requires", []))):
			return d
	return {}


func find_accusation(accusation_id: String) -> Dictionary:
	for a: Dictionary in case_data.get("accusations", []):
		if a.get("id", "") == accusation_id:
			return a
	return {}


func _normalize_refs(refs: PackedStringArray) -> PackedStringArray:
	var out: PackedStringArray = []
	for r: String in refs:
		var ref: String = r.strip_edges()
		if ref == "":
			continue
		if not ":" in ref:
			ref = ("fact:" if case_data.get("facts", {}).has(ref) and not case_data.get("clues", {}).has(ref) else "clue:") + ref
		if not ref in out:
			out.append(ref)
	return out


func _same_set(a: PackedStringArray, b: PackedStringArray) -> bool:
	if a.size() != b.size():
		return false
	for x: String in a:
		if not x in b:
			return false
	return true


func _holds_all(refs: PackedStringArray) -> bool:
	for r: String in refs:
		if not check(r):
			return false
	return true


func snapshot() -> Dictionary:
	return {"case_id": case_id, "clues": clues.duplicate(true), "facts": facts.duplicate(),
		"items": items.duplicate(), "flags": flags.duplicate(), "composure": composure}


func restore(s: Dictionary) -> void:
	case_id = s.get("case_id", "")
	clues = s.get("clues", {}).duplicate(true)
	facts = s.get("facts", {}).duplicate()
	items = s.get("items", {}).duplicate()
	flags = s.get("flags", {}).duplicate()
	composure = int(s.get("composure", MAX_COMPOSURE))
