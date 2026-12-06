extends SceneTree
## Headless runner for res://tests/characters/test_*.gd (P1a), same PASS/FAIL/RESULT protocol as run_all.gd:
##   godot --headless --path game --script res://tests/characters/run_characters.gd [-- <filter>]

const DIR: String = "res://tests/characters"


func _initialize() -> void:
	await process_frame
	var filter: String = ""
	var ua: PackedStringArray = OS.get_cmdline_user_args()
	if ua.size() > 0:
		filter = ua[0]
	var passed: int = 0
	var failed: int = 0
	var files: Array = Array(DirAccess.get_files_at(DIR)).map(func(f: String) -> String: return f.trim_suffix(".remap")).filter(func(f: String) -> bool: return f.begins_with("test_") and f.ends_with(".gd"))
	files.sort()
	for f: String in files:
		var scr: GDScript = load(DIR + "/" + f) as GDScript
		if scr == null or not scr.can_instantiate():
			print("FAIL %s (script failed to load)" % f)
			failed += 1
			continue
		for m: Dictionary in scr.get_script_method_list():
			var mn: String = m["name"]
			if not mn.begins_with("test_") or (filter != "" and filter not in f and filter not in mn):
				continue
			var inst: Object = scr.new()
			inst.set("tree", self)
			if inst.has_method("before_each"):
				await inst.call("before_each")
			await inst.call(mn)
			if inst.has_method("after_each"):
				await inst.call("after_each")
			var fails: PackedStringArray = inst.get("failures")
			if fails.is_empty():
				print("PASS %s::%s" % [f, mn])
				passed += 1
			else:
				print("FAIL %s::%s" % [f, mn])
				for msg: String in fails:
					print("     - " + msg)
				failed += 1
	print("RESULT %d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 or passed == 0 else 0)
