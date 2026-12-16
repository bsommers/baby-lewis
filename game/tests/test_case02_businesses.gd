extends "res://tests/test_base.gd"
## The trades along the Crale chase: each is built with its sign, its walls, heights and rooflines differ, and
## nothing of theirs stands in the road.

const SCENE: String = "res://scenes/districts/works_gate.tscn"
const DATA: String = "res://data/districts/bermondsey_works_gate.json"
const WANTED: Dictionary = {
	"THE POISONED PARROT": "pub", "THE CROOKED OAR": "pub", "MUDGE & SONS  TANNERS": "tannery",
	"J. HOGG  BUTCHER": "butcher", "PRIDEAUX  CLOTHIER & OUTFITTER": "clothier", "PLUMRIDGE  FAMILY BAKER": "bakery",
	"E. TALLIS  ACCOUNTANT": "accountant", "S. VOLE  PRIVATE INVESTIGATOR": "investigator",
}


func _street() -> Node3D:
	var street: Node3D = (load(SCENE) as PackedScene).instantiate() as Node3D
	tree.root.add_child(street)
	await tree.physics_frame
	await tree.physics_frame
	return street


func _free(n: Node) -> void:
	n.queue_free()
	await tree.process_frame


func test_the_businesses_stand_with_their_signs() -> void:
	var street: Node3D = await _street()
	var found: Dictionary = {}
	for n: Node in street.get_children():
		if not n.is_in_group(&"business"):
			continue
		var sign_text: String = n.get_meta(&"sign")
		found[sign_text] = n.get_meta(&"business")
		var labels: Array = n.find_children("*", "Label3D", true, false).map(func(l: Node) -> String: return (l as Label3D).text)
		check(sign_text in labels, "%s is lettered" % sign_text)
		check(n.get_node_or_null("BoardA") != null and n.get_node_or_null("BoardB") != null, "%s hangs a board" % sign_text)
	for sign_text: String in WANTED:
		check(found.get(sign_text, "") == WANTED[sign_text], "%s: %s" % [sign_text, found.get(sign_text, "missing")])
	check(street.find_child("PubParrot", true, false) != null, "the parrot is on his perch")
	await _free(street)


func test_architecture_varies() -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	var walls: Dictionary = {}
	var roofs: Dictionary = {}
	var storeys: Dictionary = {}
	for seg: Dictionary in (d["left"] as Array) + (d["right"] as Array):
		if seg.has("business"):
			walls[seg["wall"]] = true
			roofs[seg["roof"]] = true
			storeys[int(seg["storeys"])] = true
	check(walls.size() >= 6, "walls %s" % [walls.keys()])
	check(roofs.size() >= 5, "roofs %s" % [roofs.keys()])
	check(storeys.size() >= 3, "heights %s" % [storeys.keys()])


func test_the_chase_route_is_clear_across_the_road() -> void:
	var street: Node3D = await _street()
	var p: CharacterBody3D = (load("res://scenes/player.tscn") as PackedScene).instantiate() as CharacterBody3D
	tree.root.add_child(p)
	await tree.physics_frame
	var run: float = CraleChase.END_Z - CraleChase.CLARA_Z - 0.5
	for x: float in [-2.2, 0.0, 2.2]:
		var from: Transform3D = Transform3D(Basis.IDENTITY, Vector3(x, 0.3, CraleChase.CLARA_Z))
		check(not p.test_move(from, Vector3(0, 0, run)), "clear at x=%.1f" % x)
	p.queue_free()
	await _free(street)


func test_the_cab_and_the_flower_cart_stand_solid() -> void:
	var street: Node3D = await _street()
	check(_drawn(street, "FlowerCart"), "the flower cart is drawn")
	var space: PhysicsDirectSpaceState3D = street.get_world_3d().direct_space_state
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(Vector3(-1.8, 4.0, -46.5), Vector3(-1.8, 0.3, -46.5))
	check(not space.intersect_ray(ray).is_empty(), "the flower cart collides")
	await _free(street)
	var yard: Node3D = (load("res://scenes/districts/palace_yard.tscn") as PackedScene).instantiate() as Node3D
	tree.root.add_child(yard)
	await tree.physics_frame
	check(_drawn(yard, "HansomCab"), "the hansom cab is drawn")
	await _free(yard)


func _drawn(street: Node3D, id: String) -> bool:
	var model: Node = street.get_node_or_null(id)
	return model != null and not model.find_children("*", "MeshInstance3D", true, false).is_empty()
