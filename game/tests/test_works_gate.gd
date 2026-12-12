extends "res://tests/test_base.gd"
## The Works Gate street (Case 2): it builds from its layout, has the Works' signs and a dead lamp,
## and the player can walk it from the spawn.

const SCENE: String = "res://scenes/districts/works_gate.tscn"
const DATA: String = "res://data/districts/bermondsey_works_gate.json"


func test_layout_fills_the_block() -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	check(d["schema"] == "district/v1", "schema is district/v1")
	for side: String in ["left", "right"]:
		var total: float = 0.0
		for seg: Dictionary in d[side]:
			total += float(seg["width"])
		check(is_equal_approx(total, float(d["z_start"]) - float(d["z_end"])), "%s side is %.2f m long" % [side, total])


func test_block_has_its_landmarks() -> void:
	var street: Node3D = (load(SCENE) as PackedScene).instantiate() as Node3D
	tree.root.add_child(street)
	await tree.process_frame
	var lamps: Array = street.get_children().filter(func(n: Node) -> bool: return n.is_in_group(&"gas_lamp"))
	var dead: int = lamps.filter(func(n: Node) -> bool: return not bool(n.get("lit"))).size()
	check(lamps.size() >= 5 and dead >= 1, "lamps %d, dead %d" % [lamps.size(), dead])
	var signs: PackedStringArray = []
	for l: Node in street.find_children("*", "Label3D", true, false):
		signs.append((l as Label3D).text)
	for wanted: String in ["PENHALLOW & DAUGHTER  COCOA WORKS", "FRESH MILK DAILY", "COUNTING HOUSE"]:
		check(wanted in signs, "sign %s" % wanted)
	for s: String in signs:
		if not s.begins_with("CHOLERA") and not s.contains("\n"):
			check(s == s.to_upper(), "sign is upper case: %s" % s)
	var cholera: int = 0
	for s: String in signs:
		if s.begins_with("CHOLERA"):
			cholera += 1
	check(cholera >= 1, "a cholera notice")
	street.queue_free()
	await tree.process_frame


func test_player_walks_from_spawn() -> void:
	var street: Node3D = (load(SCENE) as PackedScene).instantiate() as Node3D
	tree.root.add_child(street)
	var p: CharacterBody3D = (load("res://scenes/player.tscn") as PackedScene).instantiate() as CharacterBody3D
	tree.root.add_child(p)
	await tree.process_frame
	p.global_position = street.call("spawn_position")
	p.input_override = Vector2(0, 1)
	for i: int in 330:
		await tree.physics_frame
	check(p.is_on_floor() and p.global_position.z < -14.0, "ran down the street: %s" % p.global_position)
	check(absf(p.global_position.x) < 2.6, "stayed in the road: x=%.2f" % p.global_position.x)
	# straight into the works frontage
	p.global_position = Vector3(0, 0.05, 6.0)
	p.input_override = Vector2(1, 0)
	for i: int in 150:
		await tree.physics_frame
	var wall: float = float(street.call("facade_offset", "right", 6.0))
	check(p.global_position.x < wall, "stopped by the works wall: x=%.2f, wall %.2f" % [p.global_position.x, wall])
	p.queue_free()
	street.queue_free()
	await tree.process_frame
