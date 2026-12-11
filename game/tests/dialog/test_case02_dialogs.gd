extends "res://tests/test_base.gd"
## Case 2 dialogues: structure, references against the case file, and clue coverage.

const CASE: String = "res://data/cases/case02_chocolate_factory.json"
const IDS: Array = ["steward_interview", "garrick_interview", "penhallow_interview", "crale_confrontation"]


func _load(path: String) -> Dictionary:
	var p: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return p if p is Dictionary else {}


func _ref_ok(r: String, cd: Dictionary, label: String) -> void:
	if r == "":
		return
	var base: String = r.substr(1) if r.begins_with("!") else r
	var kind: String = base.get_slice(":", 0)
	var id: String = base.get_slice(":", 1)
	match kind:
		"clue": check(cd["clues"].has(id), "%s: clue %s exists" % [label, id])
		"fact": check(cd["facts"].has(id), "%s: fact %s exists" % [label, id])
		"item": check(cd["items"].has(id.trim_prefix("-")), "%s: item %s exists" % [label, id])
		"flag", "composure": pass
		_: check(false, "%s: unknown ref %s" % [label, r])


func test_dialogs_are_well_formed() -> void:
	var cd: Dictionary = _load(CASE)
	for did: String in IDS:
		var d: Dictionary = _load("res://data/dialog/%s.dialog.json" % did)
		check(not d.is_empty(), "%s parses" % did)
		check(d.get("schema") == "dialog/v1", "%s schema" % did)
		check(d.get("case") == "case02_chocolate_factory", "%s case" % did)
		var nodes: Dictionary = d["nodes"]
		check(nodes.has(d["start"]), "%s start exists" % did)
		var targets: Array = []
		for nid: String in nodes:
			var n: Dictionary = nodes[nid]
			var lab: String = "%s.%s" % [did, nid]
			if n.has("text"):
				check(String(n["text"]).length() <= 200, "%s text under 200 chars" % lab)
				check(d["speakers"].has(n.get("speaker", "")), "%s speaker known" % lab)
				targets.append(n.get("next", ""))
				if n.has("press"):
					targets.append(n["press"])
				if n.has("present"):
					for k: String in n["present"]:
						_ref_ok(k, cd, lab)
						targets.append(n["present"][k])
			_ref_ok(String(n.get("if", "")), cd, lab)
			for r: String in n.get("reveals", []):
				_ref_ok(r, cd, lab)
			for e: String in n.get("effects", []):
				_ref_ok(e, cd, lab)
			if n.has("choices"):
				check((n["choices"] as Array).size() >= 1, "%s has choices" % lab)
				for c: Dictionary in n["choices"]:
					targets.append(c.get("next", ""))
					_ref_ok(String(c.get("if", "")), cd, lab)
					_ref_ok(String(c.get("present", "")), cd, lab)
					for e: String in c.get("effects", []):
						_ref_ok(e, cd, lab)
			elif not n.has("text"):
				check(false, "%s has neither text nor choices" % lab)
		for t: String in targets:
			check(t == "end" or nodes.has(t), "%s: next %s exists" % [did, t])


## Every clue the case lists as "dialog:<id>" is revealed by that dialogue.
func test_dialog_sourced_clues_are_revealed() -> void:
	var cd: Dictionary = _load(CASE)
	for did: String in IDS:
		var d: Dictionary = _load("res://data/dialog/%s.dialog.json" % did)
		var revealed: Dictionary = {}
		for nid: String in d["nodes"]:
			for r: String in d["nodes"][nid].get("reveals", []):
				revealed[r.trim_prefix("clue:")] = true
		for c: String in cd["clues"]:
			var src: Variant = cd["clues"][c].get("source", [])
			var srcs: Array = src if src is Array else [src]
			if ("dialog:" + did) in srcs:
				check(revealed.has(c), "%s reveals %s" % [did, c])
		for r: String in revealed:
			check(cd["clues"].has(r), "%s reveals a known clue %s" % [did, r])


## Run each dialogue with the runtime, always taking the last offered choice (the exit), to prove it reaches the end.
func test_dialogs_run_to_the_end() -> void:
	var dr: Node = tree.root.get_node("DialogRunner")
	var cb: Node = tree.root.get_node("Casebook")
	cb.load_case("case02_chocolate_factory")
	for did: String in IDS:
		check(dr.start(did), "%s starts" % did)
		var guard: int = 0
		while dr.is_running() and guard < 60:
			guard += 1
			if dr.is_choosing():
				dr.choose(dr.offered.size() - 1)
			else:
				dr.advance()
		check(not dr.is_running(), "%s ends (steps %d)" % [did, guard])
		dr.stop()
	cb.reset()
