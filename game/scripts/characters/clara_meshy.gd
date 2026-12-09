class_name ClaraMeshy
extends RefCounted
## The Meshy-built Clara (res://assets/characters/clara_meshy.glb, made by tools/chars/meshy_cleanup.py)
## with the same clip names and AnimationTree states as the procedural Clara. Not yet used by the game:
## it has no face shapes, spring bones or sockets.

const MODEL: String = "res://assets/characters/clara_meshy.glb"


## Returns the model with a child "AnimationPlayer", and "AnimationTree" when use_tree. null if the GLB is unusable.
static func spawn(use_tree: bool = true, manual_step: bool = false) -> Node3D:
	var root: Node3D = CharacterLoader.spawn(MODEL, CharacterLoader.CLIPS_GLB, false, manual_step)
	if root == null:
		return null
	var ap: AnimationPlayer = root.get_node("AnimationPlayer") as AnimationPlayer
	ap.remove_animation_library("")
	ap.add_animation_library("", ClaraRig.clip_library(CharacterLoader.CLIPS_GLB))
	if use_tree:
		ClaraRig.build_tree(ap, root).active = true
	return root
