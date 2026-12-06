class_name CharacterLoader
extends RefCounted
## Spawns a procedural character GLB (tools/chars/build_character.py) ready to animate:
##  - the GLB is imported with the MPFB->humanoid BoneMap (see the .import file), so the skeleton is "GeneralSkeleton"
##  - clips come from a CC0 animation GLB imported with the UAL->humanoid BoneMap; both are retargeted by Godot
##    to the humanoid profile, so the clip tracks (%GeneralSkeleton:<ProfileBone>) apply to any character
##  - SpringBoneSimulator3D drives the coat hem chains (bones named coat_hem_<tag>_01 / _02)

const CLIPS_GLB: String = "res://assets/characters/clips/ual_locomotion.glb"
const SKELETON_NAME: String = "GeneralSkeleton"
const SPRING_PREFIX: String = "coat_hem_"


static func load_recipe(path: String) -> Dictionary:
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	return parsed if parsed is Dictionary else {}


static func find_skeleton(root: Node) -> Skeleton3D:
	return root.find_child(SKELETON_NAME, true, false) as Skeleton3D


## Returns the character root (Node3D) with an AnimationPlayer holding the clips and, when the skeleton has
## coat hem chains, a SpringBoneSimulator3D. Playback and simulation are stepped manually (advance()) so tests are deterministic.
static func spawn(glb_path: String, clips_glb: String = CLIPS_GLB, springs: bool = true, manual_step: bool = false) -> Node3D:
	var scene: PackedScene = load(glb_path) as PackedScene
	if scene == null:
		return null
	var root: Node3D = scene.instantiate() as Node3D
	var skel: Skeleton3D = find_skeleton(root)
	if skel == null:
		root.free()
		return null
	skel.unique_name_in_owner = true
	var ap: AnimationPlayer = AnimationPlayer.new()
	ap.name = "AnimationPlayer"
	root.add_child(ap)
	ap.root_node = NodePath("..")
	ap.add_animation_library("", _clip_library(clips_glb))
	if springs:
		setup_springs(skel)
	if manual_step:
		ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		skel.modifier_callback_mode_process = Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_MANUAL
	return root


static func _clip_library(clips_glb: String) -> AnimationLibrary:
	var lib: AnimationLibrary = AnimationLibrary.new()
	var scene: PackedScene = load(clips_glb) as PackedScene
	if scene == null:
		return lib
	var inst: Node = scene.instantiate()
	for p: Node in inst.find_children("*", "AnimationPlayer", true, false):
		var src: AnimationPlayer = p as AnimationPlayer
		for n: StringName in src.get_animation_list():
			lib.add_animation(n, src.get_animation(n).duplicate() as Animation)
	inst.free()
	return lib


static func spring_chains(skel: Skeleton3D) -> Array[PackedStringArray]:
	var out: Array[PackedStringArray] = []
	for i: int in skel.get_bone_count():
		var n: String = skel.get_bone_name(i)
		if n.begins_with(SPRING_PREFIX) and n.ends_with("_01"):
			var end: String = n.trim_suffix("_01") + "_02"
			if skel.find_bone(end) >= 0:
				out.append(PackedStringArray([n, end]))
	return out


static func setup_springs(skel: Skeleton3D) -> SpringBoneSimulator3D:
	var chains: Array[PackedStringArray] = spring_chains(skel)
	if chains.is_empty():
		return null
	var sim: SpringBoneSimulator3D = SpringBoneSimulator3D.new()
	sim.name = "CoatSprings"
	skel.add_child(sim)
	sim.setting_count = chains.size()
	for i: int in chains.size():
		sim.set_root_bone_name(i, chains[i][0])
		sim.set_end_bone_name(i, chains[i][1])
		sim.set_extend_end_bone(i, true)
		sim.set_end_bone_length(i, 0.12)
		sim.set_end_bone_direction(i, SkeletonModifier3D.BONE_DIRECTION_FROM_PARENT)
		sim.set_radius(i, 0.04)
		sim.set_stiffness(i, 0.35)
		sim.set_drag(i, 0.2)
		sim.set_gravity(i, 1.0)
		sim.set_gravity_direction(i, Vector3.DOWN)
	return sim
