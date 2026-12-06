extends "res://tests/test_case.gd"
## Template smoke test: autoloads exist and Defs is consistent.

func test_autoloads_present() -> void:
	for n: String in ["Defs", "Events", "Settings", "Game", "Casebook", "DialogRunner", "LookManager"]:
		check(autoload(n) != null, "autoload %s" % n)

func test_level_table() -> void:
	check(Defs.LEVELS.size() >= 1, "at least one level")
	eq(Defs.level_index(String(Defs.LEVELS[0][0])), 0, "first level index")

func test_casebook_conditions() -> void:
	var cb: Node = autoload("Casebook")
	cb.reset()
	check(not cb.check("fact:not_cholera"), "fact absent")
	cb.apply_effect("fact:not_cholera")
	check(cb.check("fact:not_cholera"), "fact set by effect")
	check(cb.check("!clue:metal_cup"), "negated clue")
	cb.apply_effect("item:coin")
	cb.apply_effect("item:-coin")
	eq(cb.item_count("coin"), 0, "item add/remove")
	cb.reset()
