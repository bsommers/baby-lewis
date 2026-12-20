extends "res://tests/test_base.gd"
## The six Meshy hero props load at real size and replace or join the code-built pieces: the Broad Street pump,
## the lamp lanterns, the chase carts, the donkey boiler and feed valve, and the chocolate pan.

const SIZES: Dictionary = {  # model -> [axis, metres] as made by tools/props/meshy_prop_prep.py
	"pump": [1, 2.0], "lamp_head": [1, 0.8], "boiler": [0, 3.4],
	"gauge_valve": [0, 0.7], "copper_pan": [0, 1.4], "cart": [0, 2.9],
}


func test_models_are_real_size_and_stand_on_the_ground() -> void:
	var holder: Node3D = Node3D.new()
	tree.root.add_child(holder)
	for id: String in SIZES:
		var m: Node3D = HeroProp.spawn(holder, id)
		check(m != null, "%s loads" % id)
		if m == null:
			continue
		var b: AABB = HeroProp.bounds(m)
		var want: Array = SIZES[id]
		check(absf(b.size[int(want[0])] - float(want[1])) < 0.05, "%s is %.2f m (want %.2f)" % [id, b.size[int(want[0])], float(want[1])])
		check(absf(b.position.y) < 0.02, "%s stands on y=0 (%.3f)" % [id, b.position.y])
	holder.queue_free()


func test_props_are_placed_in_the_game() -> void:
	var street: Node3D = (load("res://scenes/districts/broad_street.tscn") as PackedScene).instantiate() as Node3D
	tree.root.add_child(street)
	await tree.process_frame
	check(street.get_node("Pump").get_node_or_null("Hero_pump") != null, "Meshy pump at the pump")
	var lamps: Array = street.get_children().filter(func(n: Node) -> bool: return n.is_in_group(&"gas_lamp"))
	check(lamps.size() > 0 and lamps.all(func(l: Node) -> bool: return l.get_node_or_null("Head/Hero_lamp_head") != null), "every lamp has the Meshy lantern")
	street.queue_free()
	var rooms: Dictionary = {"boiler_house": ["DonkeyBoiler/Hero_boiler", "FeedValve/Hero_gauge_valve"], "boiling_house": ["ChocolatePan/Hero_copper_pan"]}
	for r: String in rooms:
		var room: Node3D = (load("res://scenes/rooms/%s.tscn" % r) as PackedScene).instantiate() as Node3D
		tree.root.add_child(room)
		await tree.process_frame
		for path: String in rooms[r]:
			check(room.find_child(path.get_slice("/", 0), true, false) != null and room.find_child(path.get_slice("/", 1), true, false) != null, "%s has %s" % [r, path])
		room.queue_free()
	var course: Node3D = ChaseCourse.build(Node3D.new())
	check(course.find_children("Hero_cart", "", true, false).size() == 2, "both chase carts are Meshy carts")
	course.get_parent().free()
