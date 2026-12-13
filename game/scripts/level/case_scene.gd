extends Node3D
## Root of a playable Case 2 location: the district or room scene as child "Level", the case's ClueSpots and
## NPC markers (group "npc", meta dialog) around it, and a Spawn marker kept on the builder's spawn point.

@export var location_id: String = ""
@export var level_path: NodePath = ^"Level"


func _ready() -> void:
	var level: Node = get_node_or_null(level_path)
	var spawn: Marker3D = get_node_or_null("Spawn") as Marker3D
	if level != null and spawn != null and level.has_method("spawn_position"):
		spawn.position = level.call("spawn_position")
	for id: String in ClueProp.PLACES:
		if get_node_or_null(id) != null:
			add_child(ClueProp.make(id))


func spawn_position() -> Vector3:
	return (get_node("Spawn") as Marker3D).position
