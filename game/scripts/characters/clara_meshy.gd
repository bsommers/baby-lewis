class_name ClaraMeshy
extends RefCounted
## The Meshy-built Clara (res://assets/characters/clara_meshy.glb, made by tools/chars/meshy_cleanup.py)
## with the same clip names, AnimationTree states, coat springs, sockets and face shapes (FaceShapes) as the procedural Clara.
## The player uses it through clara_player_visual.gd.

const MODEL: String = "res://assets/characters/clara_meshy.glb"
const RECIPE: String = "res://data/characters/clara_vane.json"
## The coat here is one skin with the skirt, not a separate garment, so it swings less before it tears.
const TAIL_STIFFNESS: float = 3.0
const TAIL_DRAG: float = 0.35


## Returns the model with a child "AnimationPlayer" (plus "AnimationTree" when use_tree), a "TailSprings"
## simulator under the skeleton when use_springs, a "Blink" node when auto_blink, and the recipe's sockets. null if the GLB is unusable.
static func spawn(use_tree: bool = true, manual_step: bool = false, use_springs: bool = true, auto_blink: bool = true) -> Node3D:
	var root: Node3D = CharacterLoader.spawn(MODEL, CharacterLoader.CLIPS_GLB, false, manual_step)
	if root == null:
		return null
	var ap: AnimationPlayer = root.get_node("AnimationPlayer") as AnimationPlayer
	ap.remove_animation_library("")
	ap.add_animation_library("", ClaraRig.clip_library(CharacterLoader.CLIPS_GLB))
	var skel: Skeleton3D = CharacterLoader.find_skeleton(root)
	var recipe: Dictionary = ClaraRig.load_json(RECIPE)
	# only the coat has bones on this mesh; the procedural bonnet and skirt chains do not exist here
	recipe["clothing"] = [{"garment": "redingote_clara"}]
	if use_springs:
		var sim: SpringBoneSimulator3D = ClaraRig.add_springs(skel, recipe)["TailSprings"]
		for i: int in sim.setting_count:
			sim.set_stiffness(i, TAIL_STIFFNESS)
			sim.set_drag(i, TAIL_DRAG)
		if manual_step:
			skel.modifier_callback_mode_process = Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_MANUAL
	ClaraRig.add_sockets(skel, recipe)
	if auto_blink:
		var blink: ClaraBlink = ClaraBlink.new()
		root.add_child(blink)
		if manual_step:
			blink.set_process(false)
	if use_tree:
		ClaraRig.build_tree(ap, root).active = true
	return root
