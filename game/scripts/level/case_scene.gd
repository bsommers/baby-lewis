extends Node3D
## Root of a playable Case 2 location: the district or room scene as child "Level", the case's ClueSpots and
## NPC markers (group "npc", meta dialog, meta body = character id) around it, and a Spawn marker kept on the builder's spawn point.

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
	for n: Node in get_children():
		if n is Node3D and n.has_meta("body"):
			_embody(n as Node3D, String(n.get_meta("body")))


## Puts the character at its marker, idling, and solid enough not to be walked through. Crale has no body meta:
## the chase owns his.
func _embody(marker: Node3D, id: String) -> void:
	var figure: Node3D = CharacterLoader.spawn("res://assets/characters/%s.glb" % id)
	if figure == null:
		push_error("CaseScene: cannot spawn %s" % id)
		return
	figure.name = "Figure"
	# Markers look down -Z; the models face +Z.
	figure.rotation.y = PI
	marker.add_child(figure)
	var ap: AnimationPlayer = figure.get_node("AnimationPlayer") as AnimationPlayer
	ap.get_animation("Idle").loop_mode = Animation.LOOP_LINEAR
	ap.play("Idle")
	var solid: StaticBody3D = StaticBody3D.new()
	solid.name = "Solid"
	var shape: CollisionShape3D = CollisionShape3D.new()
	var capsule: CapsuleShape3D = CapsuleShape3D.new()
	capsule.radius = 0.28
	capsule.height = 1.7
	shape.shape = capsule
	shape.position.y = 0.85
	solid.add_child(shape)
	marker.add_child(solid)


func spawn_position() -> Vector3:
	return (get_node("Spawn") as Marker3D).position
