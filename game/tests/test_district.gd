extends "res://tests/test_base.gd"
## The Broad Street block: it builds from its layout, the player can walk it from the spawn to the pump,
## the facades are solid, and the layout widths fill the block on both sides.

const SCENE: String = "res://scenes/districts/broad_street.tscn"


func test_layout_fills_the_block() -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/districts/soho_broad_street.json"))
	for side: String in ["left", "right"]:
		var total: float = 0.0
		for seg: Dictionary in d[side]:
			total += float(seg["width"])
		check(is_equal_approx(total, float(d["z_start"]) - float(d["z_end"])), "%s side is %.2f m long" % [side, total])


func test_block_has_its_landmarks() -> void:
	var street: Node3D = (load(SCENE) as PackedScene).instantiate() as Node3D
	tree.root.add_child(street)
	await tree.process_frame
	check(street.get_node_or_null("Pump") != null, "the pump is there")
	var lamps: Array = street.get_children().filter(func(n: Node) -> bool: return n.is_in_group(&"gas_lamp"))
	var dead: int = lamps.filter(func(n: Node) -> bool: return not bool(n.get("lit"))).size()
	check(lamps.size() >= 5 and dead >= 1, "lamps %d, dead %d" % [lamps.size(), dead])
	var signs: PackedStringArray = []
	for l: Node in street.find_children("*", "Label3D", true, false):
		signs.append((l as Label3D).text)
	for wanted: String in ["THE NEWCASTLE ARMS", "LION BREWERY"]:
		check(wanted in signs, "sign %s" % wanted)
	street.queue_free()
	await tree.process_frame


func test_player_walks_the_street() -> void:
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	tree.root.add_child(main)
	var p: CharacterBody3D = main.get_node("Player")
	var street: Node3D = main.get_node("BroadStreet")
	check(p.position.is_equal_approx(street.call("spawn_position")), "player starts at the district spawn")
	p.input_override = Vector2(0, 1)
	for i: int in 330:
		await tree.physics_frame
	check(p.is_on_floor() and p.global_position.z < -20.0, "ran up the street: %s" % p.global_position)
	# straight into a house front, then up onto its pavement
	p.global_position = Vector3(0, 0.05, 2.0)
	p.input_override = Vector2(-1, 0)
	for i: int in 150:
		await tree.physics_frame
	var wall: float = float(street.call("facade_offset", "left", 2.0))
	check(p.global_position.x > -wall and p.global_position.x < -4.0, "stopped by the facade: x=%.2f, wall %.2f" % [p.global_position.x, -wall])
	check(p.global_position.y > 0.05, "stepped up the kerb: y=%.3f" % p.global_position.y)
	main.queue_free()
	await tree.process_frame
