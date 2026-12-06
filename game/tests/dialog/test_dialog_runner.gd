extends "res://tests/test_base.gd"
## DialogRunner + dialog UI tests (W1-C). Run by tests/dialog/run_dialog.gd. Replay vectors in okafor_paths.json come from the factory's dialog.simulate,
## so the runtime and the factory simulator are checked against the same paths.

const OKAFOR: String = "okafor_interview"
const PATHS: String = "res://tests/dialog/okafor_paths.json"
const UI_SCENE: String = "res://scripts/dialog/dialog_ui.tscn"

var _log: Array = []
var _conns: Array = []


func _cb() -> Node:
	return tree.root.get_node("Casebook")


func _dr() -> Node:
	return tree.root.get_node("DialogRunner")


func _ev() -> Node:
	return tree.root.get_node("Events")


func before_each() -> void:
	_dr().stop()
	_cb().reset()
	_log.clear()
	_listen(_ev().dialog_started, func(id: String) -> void: _log.append(["started", id]))
	_listen(_ev().dialog_line, func(id: String, nid: String, sp: String, text: String, shot: String, anim: String) -> void: _log.append(["line", id, nid, sp, text, shot, anim]))
	_listen(_ev().dialog_choices, func(id: String, nid: String, ch: Array) -> void: _log.append(["choices", id, nid, ch]))
	_listen(_ev().dialog_ended, func(id: String, last: String) -> void: _log.append(["ended", id, last]))
	_listen(_ev().clue_found, func(cid: String, src: String) -> void: _log.append(["clue", cid, src]))


func after_each() -> void:
	for c: Array in _conns:
		var sig: Signal = c[0]
		if sig.is_connected(c[1]):
			sig.disconnect(c[1])
	_conns.clear()
	_dr().stop()
	_cb().reset()


func _listen(sig: Signal, f: Callable) -> void:
	sig.connect(f)
	_conns.append([sig, f])


func _events(kind: String) -> Array:
	return _log.filter(func(e: Array) -> bool: return e[0] == kind)


func _choose_json_index(k: int) -> bool:
	var dr: Node = _dr()
	for pos: int in dr.offered.size():
		if int(dr.offered[pos]["index"]) == k:
			dr.choose(pos)
			return true
	return false


func test_start_emits_line_with_director_hints() -> void:
	var dr: Node = _dr()
	var hints: Array = []
	_listen(dr.shot_requested, func(_id: String, nid: String, shot: String, sp: String) -> void: hints.append([nid, shot, sp]))
	_listen(dr.anim_requested, func(_id: String, nid: String, sp: String, anim: String) -> void: hints.append([nid, sp, anim]))
	check(dr.start(OKAFOR), "start okafor_interview")
	check(dr.is_running(), "running")
	var lines: Array = _events("line")
	check(_log[0] == ["started", OKAFOR], "dialog_started first: %s" % [_log])
	check(lines.size() == 1 and lines[0][2] == "n1" and lines[0][3] == "Mrs Okafor", "first line n1 by Mrs Okafor: %s" % [lines])
	check(lines[0][5] == "two_shot" and lines[0][6] == "arms_crossed", "shot/anim carried by dialog_line")
	check(hints == [["n1", "two_shot", "okafor"], ["n1", "okafor", "arms_crossed"]], "hint signals: %s" % [hints])
	check(dr.voice_key() == "okafor_interview.n1", "voice key")
	check(_cb().check("flag:met_okafor"), "line effect applied")
	check(not dr.start("no_such_dialog"), "missing dialog -> false")


func test_choices_filtered_by_if_and_present() -> void:
	var dr: Node = _dr()
	dr.start(OKAFOR)
	dr.advance()
	check(dr.is_choosing(), "c1 is a choice node")
	var ch: Array = _events("choices")
	check(ch.size() == 1 and ch[0][2] == "c1", "choices emitted for c1")
	var texts: Array = (ch[0][3] as Array).map(func(c: Dictionary) -> String: return c["text"])
	check(texts == ["A friend of Mr Pell's sister.", "Police. Detective Branch."], "empty casebook offers 2: %s" % [texts])
	dr.stop()
	_cb().add_item("coin")
	_cb().add_clue("metal_cup")
	dr.start(OKAFOR)
	dr.advance()
	check(dr.offered.size() == 4, "coin + cup offer all 4: %s" % [dr.offered])
	dr.advance()
	check(dr.node_id == "c1", "advance is ignored while choosing")
	check(_choose_json_index(1), "pay choice offered")
	check(_cb().item_count("coin") == 0 and _cb().check("flag:paid_okafor"), "choice effects applied")
	check(dr.node_id == "n_writer", "went to n_writer")


func test_press_and_present_on_a_line() -> void:
	var dr: Node = _dr()
	_cb().add_clue("metal_cup")
	dr.start(OKAFOR)
	dr.advance()
	_choose_json_index(0)  # friend -> n_friend
	check(not dr.press(), "n_friend has no press")
	dr.advance()  # n_pell
	dr.advance()  # c2
	_choose_json_index(0)  # who did he drink with -> n_gent
	check(dr.node_id == "n_gent" and _cb().has_clue("shabby_gentleman"), "n_gent reveals shabby_gentleman")
	check(dr.can_press() and dr.presentable().has("clue:metal_cup"), "n_gent can be pressed and takes the cup")
	check(not dr.present("new_coins"), "cannot present a clue not held")
	check(dr.present("clue:metal_cup"), "present the cup")
	check(dr.node_id == "n_gent_cup" and _cb().check("flag:gent_fetched_drink"), "present jumped to n_gent_cup")
	dr.advance()
	_choose_json_index(1)  # tell me again -> n_gent
	check(dr.press(), "press n_gent")
	check(dr.node_id == "n_gent_press" and _cb().has_clue("new_coins"), "press reveals new_coins")
	var clues: Array = _events("clue").map(func(e: Array) -> String: return "%s/%s" % [e[1], e[2]])
	check(clues == ["metal_cup/examine", "shabby_gentleman/dialog", "new_coins/dialog"], "clue_found order and source: %s" % [clues])


func test_present_choice_and_end() -> void:
	var dr: Node = _dr()
	_cb().add_clue("metal_cup")
	dr.start(OKAFOR)
	dr.advance()
	check(dr.present("metal_cup"), "presenting at c1 picks the [Present] choice")
	check(dr.node_id == "n_cup", "went to n_cup")
	dr.advance()
	dr.advance()
	_choose_json_index(5)  # that's all
	dr.advance()  # n_bye -> end
	check(not dr.is_running(), "ended")
	var ended: Array = _events("ended")
	check(ended == [["ended", OKAFOR, "n_bye"]], "dialog_ended with last node: %s" % [ended])


func test_replay_vectors_match_factory_simulator() -> void:
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATHS))
	check(v is Dictionary and (v["paths"] as Array).size() >= 10, "replay vectors load")
	if not v is Dictionary:
		return
	var dr: Node = _dr()
	var cb: Node = _cb()
	for p: Dictionary in v["paths"]:
		dr.stop()
		cb.reset()
		_log.clear()
		var init: Dictionary = p["init"]
		for f: String in init.get("facts", []):
			cb.set_fact(f)
		for c: String in init.get("clues", []):
			cb.add_clue(c, "examine")
		for it: String in (init.get("items", {}) as Dictionary).keys():
			cb.add_item(it, int(init["items"][it]))
		dr.start(String(v["dialog"]))
		var label: String = "%s %s" % [p["start"], " ".join(PackedStringArray(p["actions"]))]
		for a: String in p["actions"]:
			var ok: bool = true
			if a == "next":
				ok = dr.is_running() and not dr.is_choosing()
				dr.advance()
			elif a == "press":
				ok = dr.press()
			elif a.begins_with("choice:"):
				ok = _choose_json_index(int(a.get_slice(":", 1)))
			elif a.begins_with("present:"):
				ok = dr.present(a.trim_prefix("present:"))
			check(ok, "%s: action %s failed at %s" % [label, a, dr.node_id])
		check(not dr.is_running(), "%s: ended" % label)
		var revealed: Array = _events("clue").filter(func(e: Array) -> bool: return e[2] == "dialog").map(func(e: Array) -> String: return "clue:" + e[1])
		check(revealed == p["reveals"], "%s: reveals %s != %s" % [label, revealed, p["reveals"]])
		var fin: Dictionary = p["final"]
		var items: Dictionary = {}
		for k: String in cb.items.keys():
			if int(cb.items[k]) > 0:
				items[k] = int(cb.items[k])
		var exp_items: Dictionary = {}
		for k: String in (fin["items"] as Dictionary).keys():
			exp_items[k] = int(fin["items"][k])
		check(_sorted(cb.facts.keys()) == fin["facts"], "%s: facts %s" % [label, cb.facts.keys()])
		check(_sorted(cb.clues.keys()) == fin["clues"], "%s: clues %s" % [label, cb.clues.keys()])
		check(_sorted(cb.flags.keys()) == fin["flags"], "%s: flags %s" % [label, cb.flags.keys()])
		check(items == exp_items, "%s: items %s != %s" % [label, items, exp_items])
		check(cb.composure == int(fin["composure"]), "%s: composure %d" % [label, cb.composure])


func _sorted(a: Array) -> Array:
	var b: Array = a.map(func(x: Variant) -> String: return String(x))
	b.sort()
	return b


func test_skipped_line_dead_end_and_effect_plus() -> void:
	var dr: Node = _dr()
	var d: Dictionary = {"schema": "dialog/v1", "id": "t_skip", "speakers": {"a": {"name": "A"}}, "start": "a1", "nodes": {
		"a1": {"speaker": "a", "text": "Only if flagged.", "if": "flag:x", "reveals": ["clue:hidden"], "next": "a2"},
		"a2": {"speaker": "a", "text": "Visible.", "effects": ["fact:+seen", "composure:-2", "composure:+1"], "next": "c"},
		"c": {"choices": [{"text": "Gated.", "if": "fact:never", "next": "end"}]}}}
	check(dr.start_data(d), "start_data")
	var lines: Array = _events("line")
	check(lines.size() == 1 and lines[0][2] == "a2", "a1 skipped: %s" % [lines])
	check(not _cb().has_clue("hidden"), "skipped line reveals nothing")
	check(_cb().has_fact("seen") and _cb().composure == 4, "'+' effects normalised, composure 5-2+1")
	dr.advance()
	check(not dr.is_running(), "choice node with no available choice ends the dialog")
	check(_events("ended") == [["ended", "t_skip", "c"]], "ended at dead end c")


func test_barks_are_seedable() -> void:
	var dr: Node = _dr()
	dr.bark_rng.seed = 7
	var a: String = dr.bark(OKAFOR, "idle")
	dr.bark_rng.seed = 7
	check(dr.bark(OKAFOR, "idle") == a, "same seed, same bark")
	var lines: Array = dr.load_dialog(OKAFOR)["barks"]["idle"]
	check(a in lines, "bark from the idle list")
	check(dr.bark(OKAFOR, "nope") == "" and dr.bark("no_such_dialog") == "", "unknown key/dialog -> empty")
	check(not dr.is_running(), "barks do not start a dialog")


func test_dialog_files_load_and_link() -> void:
	for f: String in DirAccess.get_files_at("res://data/dialog"):
		if not f.ends_with(".dialog.json"):
			continue
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/dialog/" + f))
		check(d is Dictionary and d.get("schema") == "dialog/v1", "%s is dialog/v1" % f)
		if not d is Dictionary:
			continue
		check(f == "%s.dialog.json" % d["id"], "%s: file name matches id" % f)
		var nodes: Dictionary = d["nodes"]
		check(nodes.has(d["start"]), "%s: start exists" % f)
		for nid: String in nodes.keys():
			var n: Dictionary = nodes[nid]
			var targets: Array = []
			for k: String in ["next", "press"]:
				if n.has(k):
					targets.append(n[k])
			for c: Dictionary in n.get("choices", []):
				targets.append(c["next"])
			for t: String in (n.get("present", {}) as Dictionary).values():
				targets.append(t)
			for t: Variant in targets:
				check(t == "end" or nodes.has(t), "%s: %s -> %s dangles" % [f, nid, t])
			check(String(n.get("text", "")).length() <= 200, "%s: %s line too long" % [f, nid])


func test_ui_scene_shows_lines_and_choices() -> void:
	var ui: Node = (load(UI_SCENE) as PackedScene).instantiate()
	tree.root.add_child(ui)
	var dr: Node = _dr()
	dr.start(OKAFOR)
	var text: Label = ui.get_node("Panel/Box/Text")
	var choices: VBoxContainer = ui.get_node("Panel/Box/Choices")
	check(ui.get_node("Panel").visible, "panel shown on start")
	check(text.text.begins_with("You're not police"), "subtitle shows the line: %s" % text.text)
	check(ui.get_node("Panel/Box/Actions/Continue").visible and not ui.get_node("Panel/Box/Actions/Press").visible, "continue shown, press hidden")
	(ui.get_node("Panel/Box/Actions/Continue") as Button).pressed.emit()
	check(choices.get_child_count() == 2, "two choice buttons: %d" % choices.get_child_count())
	(choices.get_child(0) as Button).pressed.emit()
	check(dr.node_id == "n_friend" and text.text.begins_with("Poor Annie"), "choice button drives the runner")
	dr.stop()
	check(not ui.get_node("Panel").visible, "panel hidden on end")
	ui.queue_free()
	await tree.process_frame
