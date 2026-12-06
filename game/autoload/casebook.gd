extends Node
## Casebook — the player's case knowledge (ARCHITECTURE.md section 3.4).
## Holds clues, facts, items and flags for the active case (`mystery/v1`, data/cases/*.json).
## Contract stub written in wave 0. Owner of the full implementation: W1-D (mystery runtime).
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
	return true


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


## Deduction board entry point. Implemented by W1-D: checks `inputs` against the case's
## deduction `requires`, sets the yielded fact on success, lowers composure on failure.
func try_deduction(deduction_id: String, inputs: PackedStringArray) -> bool:
	push_warning("Casebook.try_deduction not implemented yet (W1-D)")
	Events.deduction_attempted.emit(deduction_id, false)
	return false


## Implemented by W1-D. Returns true when the accusation's requirements are met.
func accuse(accusation_id: String, evidence: PackedStringArray) -> bool:
	push_warning("Casebook.accuse not implemented yet (W1-D)")
	Events.accusation_made.emit(accusation_id, false)
	return false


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
