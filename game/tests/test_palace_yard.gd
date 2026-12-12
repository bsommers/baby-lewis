extends "res://tests/test_base.gd"
## The Palace Yard block (Case 2 start): it fills its layout, has its landmarks, builds without errors,
## differs from Broad Street, and the player can walk from the spawn.

const SCENE: String = "res://scenes/districts/palace_yard.tscn"
const FILE: String = "res://data/districts/westminster_palace_yard.json"
const BROAD: String = "res://data/districts/soho_broad_street.json"
const BUILDER_TRADES: PackedStringArray = ["house", "shop", "pub", "brewery", "shut"]


func _load(path: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(path))


func test_layout_fills_the_block() -> void:
	var d: Dictionary = _load(FILE)
	check(d["schema"] == "district/v1", "schema is district/v1")
	for side: String in ["left", "right"]:
		var total: float = 0.0
		for seg: Dictionary in d[side]:
			total += float(seg["width"])
			var gap: String = String(seg.get("gap", ""))
			if gap == "":
				check(String(seg["trade"]) in BUILDER_TRADES, "known trade %s" % seg["trade"])
			else:
				check(gap in ["court", "street"], "known gap %s" % gap)
		check(is_equal_approx(total, float(d["z_start"]) - float(d["z_end"])), "%s side is %.2f m long" % [side, total])


func test_yard_differs_from_broad_street() -> void:
	var d: Dictionary = _load(FILE)
	var b: Dictionary = _load(BROAD)
	check(float(d["road_half_width"]) > float(b["road_half_width"]), "wider road")
	var shopfronts: int = 0
	var bshops: int = 0
	for side: String in ["left", "right"]:
		for seg: Dictionary in d[side]:
			if String(seg.get("trade", "house")) in ["shop", "pub"]:
				shopfronts += 1
		for seg: Dictionary in b[side]:
			if String(seg.get("trade", "house")) in ["shop", "pub"]:
				bshops += 1
	check(shopfronts < bshops, "fewer shopfronts: %d vs %d" % [shopfronts, bshops])
	check(String(d["notes"]).contains("NOT YET BUILT"), "notes carry the not-yet-built list")
	var s: Array = d["spawn"]
	check(absf(float(s[0])) < float(d["road_half_width"]), "spawn is on the road")


func test_signs_are_upper_case() -> void:
	var d: Dictionary = _load(FILE)
	for side: String in ["left", "right"]:
		for seg: Dictionary in d[side]:
			var t: String = String(seg.get("sign", ""))
			check(t == t.to_upper(), "sign upper case: %s" % t)
	for n: Dictionary in d["notices"]:
		var t2: String = String(n["text"])
		check(t2 == t2.to_upper(), "notice upper case: %s" % t2)


func test_yard_has_its_landmarks() -> void:
	var yard: Node3D = (load(SCENE) as PackedScene).instantiate() as Node3D
	tree.root.add_child(yard)
	await tree.process_frame
	check(yard.get_node_or_null("Collision") != null, "builder ran")
	var lamps: Array = yard.get_children().filter(func(n: Node) -> bool: return n.is_in_group(&"gas_lamp"))
	var dead: int = lamps.filter(func(n: Node) -> bool: return not bool(n.get("lit"))).size()
	check(lamps.size() >= 5 and dead >= 1, "lamps %d, dead %d" % [lamps.size(), dead])
	var signs: PackedStringArray = []
	for l: Node in yard.find_children("*", "Label3D", true, false):
		signs.append((l as Label3D).text)
	for wanted: String in ["MEMBERS ONLY", "REFRESHMENT ROOMS", "ST STEPHEN'S TAVERN"]:
		check(wanted in signs, "sign %s" % wanted)
	for fragment: String in ["DIVISION BELL", "CHOLERA", "WATER AND SEWERS BILL", "MR WICK"]:
		var found: bool = false
		for t: String in signs:
			if t.contains(fragment):
				found = true
		check(found, "notice mentioning %s" % fragment)
	check(yard.call("facade_offset", "left", 2.0) > 6.0, "facade stands back from the wide road")
	yard.queue_free()
	await tree.process_frame


func test_player_walks_from_spawn() -> void:
	var yard: Node3D = (load(SCENE) as PackedScene).instantiate() as Node3D
	tree.root.add_child(yard)
	var player: CharacterBody3D = (load("res://scenes/player.tscn") as PackedScene).instantiate() as CharacterBody3D
	player.position = yard.call("spawn_position")
	tree.root.add_child(player)
	await tree.process_frame
	var start: Vector3 = player.global_position
	player.input_override = Vector2(0, 1)
	for i: int in 330:
		await tree.physics_frame
	check(player.is_on_floor() and player.global_position.z < start.z - 15.0, "ran down the yard: %s" % player.global_position)
	player.global_position = Vector3(0, 0.05, 2.0)
	player.input_override = Vector2(-1, 0)
	for i: int in 200:
		await tree.physics_frame
	var wall: float = float(yard.call("facade_offset", "left", 2.0))
	check(player.global_position.x > -wall and player.global_position.x < -6.0, "stopped by the facade: x=%.2f, wall %.2f" % [player.global_position.x, -wall])
	player.queue_free()
	yard.queue_free()
	await tree.process_frame
