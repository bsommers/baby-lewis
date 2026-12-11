class_name ClaraRig
extends RefCounted
## Assembles Clara at runtime from the imported GLB + recipe JSON: retargeted clip library, AnimationTree,
## SpringBoneSimulator3D groups (settings live in the garment JSONs), thigh/calf capsule colliders, attachment sockets.

const GARMENT_DIR: String = "res://data/characters/garments/"
const SOCKET_ROOT: String = "Sockets"
## UAL clip name (after Godot's *_Loop strip) -> our name
const CLIP_RENAME: Dictionary = {"Sprint": "Sprint", "Jog_Fwd": "Jog", "Crouch_Fwd": "Crouch_Walk", "Idle_Talking": "Talk"}
## [from, to] seconds kept of one-shot clips whose wind-up or settle is too long for the game
const CLIP_TRIM: Dictionary = {"Jump_Start": [0.12, 0.45], "Jump_Land": [0.08, 0.85]}
## seconds each jump one-shot is squeezed into (a jump is airborne for about 0.6 s)
const JUMP_TIMES: Dictionary = {"jump_start": 0.2, "jump_land": 0.45}
const AXES: PackedStringArray = ["PLUS_X", "MINUS_X", "PLUS_Y", "MINUS_Y", "PLUS_Z", "MINUS_Z"]


static func load_json(path: String) -> Dictionary:
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var p: Variant = JSON.parse_string(f.get_as_text())
	return p if p is Dictionary else {}


static func garments(recipe: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for item: Dictionary in recipe.get("clothing", []):
		var g: Dictionary = load_json(GARMENT_DIR + String(item["garment"]) + ".json")
		if not g.is_empty():
			out.append(g)
	return out


static func axis_enum(local_dir: Vector3) -> int:
	var a: Vector3 = local_dir.abs()
	var i: int = 0
	if a.y >= a.x and a.y >= a.z:
		i = 2
	elif a.z >= a.x and a.z >= a.y:
		i = 4
	var neg: bool = local_dir[i / 2] < 0.0
	return i + (1 if neg else 0)


## src bone name (MPFB rig) -> bone name on the retargeted skeleton
static func skeleton_bone(skel: Skeleton3D, src: String) -> String:
	if skel.find_bone(src) >= 0:
		return src
	var bm: BoneMap = CharacterBoneMaps.mpfb()
	for i: int in bm.profile.bone_size:
		var pn: StringName = bm.profile.get_bone_name(i)
		if String(bm.get_skeleton_bone_name(pn)) == src and skel.find_bone(pn) >= 0:
			return String(pn)
	return src


static func clip_library(clips_glb: String) -> AnimationLibrary:
	var lib: AnimationLibrary = CharacterLoader._clip_library(clips_glb)
	for old: String in CLIP_RENAME:
		if lib.has_animation(old):
			var a: Animation = lib.get_animation(old)
			lib.remove_animation(old)
			lib.add_animation(CLIP_RENAME[old], a)
	for clip: String in CLIP_TRIM:
		if lib.has_animation(clip):
			var cut: Animation = trimmed(lib.get_animation(clip), CLIP_TRIM[clip][0], CLIP_TRIM[clip][1])
			lib.remove_animation(clip)
			lib.add_animation(clip, cut)
	return lib


## A copy of the bone tracks of `src` between `from` and `to` seconds, resampled at 30 Hz.
static func trimmed(src: Animation, from: float, to: float) -> Animation:
	var out: Animation = Animation.new()
	out.length = to - from
	var steps: int = ceili(out.length * 30.0)
	for t: int in src.get_track_count():
		var kind: Animation.TrackType = src.track_get_type(t)
		if kind not in [Animation.TYPE_POSITION_3D, Animation.TYPE_ROTATION_3D, Animation.TYPE_SCALE_3D]:
			continue
		var j: int = out.add_track(kind)
		out.track_set_path(j, src.track_get_path(t))
		for i: int in steps + 1:
			var at: float = minf(from + i / 30.0, to)
			match kind:
				Animation.TYPE_POSITION_3D:
					out.position_track_insert_key(j, at - from, src.position_track_interpolate(t, at))
				Animation.TYPE_ROTATION_3D:
					out.rotation_track_insert_key(j, at - from, src.rotation_track_interpolate(t, at))
				Animation.TYPE_SCALE_3D:
					out.scale_track_insert_key(j, at - from, src.scale_track_interpolate(t, at))
	return out


static func add_springs(skel: Skeleton3D, recipe: Dictionary) -> Dictionary:
	var sims: Dictionary = {}
	for g: Dictionary in garments(recipe):
		var sp: Variant = g.get("spring")
		if not (sp is Dictionary):
			continue
		var d: Dictionary = sp
		var chains: Array = d["chains"]
		var per: int = int(d["bones_per_chain"])
		var sim: SpringBoneSimulator3D = SpringBoneSimulator3D.new()
		sim.name = String(d["name"])
		skel.add_child(sim)
		sim.setting_count = chains.size()
		var s: Dictionary = d["setting"]
		for i: int in chains.size():
			var c: String = String(chains[i])
			var root_n: String = String(d["prefix"]) + c + ("_01" if per > 1 else "")
			var end_n: String = String(d["prefix"]) + c + ("_%02d" % per if per > 1 else "")
			if skel.find_bone(root_n) < 0 or skel.find_bone(end_n) < 0:
				push_warning("spring bone missing: " + root_n)
				continue
			var st: Dictionary = s.duplicate()
			st.merge(Dictionary(d.get("per_chain", {}).get(c, {})), true)
			sim.set_root_bone_name(i, root_n)
			sim.set_end_bone_name(i, end_n)
			sim.set_extend_end_bone(i, true)
			sim.set_end_bone_length(i, float(st["end_bone_length"]))
			if per > 1:
				sim.set_end_bone_direction(i, SkeletonModifier3D.BONE_DIRECTION_FROM_PARENT)
			else:
				var bi: int = skel.find_bone(end_n)
				var gb: Basis = skel.get_bone_global_rest(bi).basis
				sim.set_end_bone_direction(i, axis_enum(gb.inverse() * Vector3.DOWN) as SkeletonModifier3D.BoneDirection)
			sim.set_radius(i, float(st["radius"]))
			sim.set_stiffness(i, float(st["stiffness"]))
			sim.set_drag(i, float(st["drag"]))
			sim.set_gravity(i, float(st["gravity"]))
			var gd: Array = st["gravity_dir"]
			sim.set_gravity_direction(i, Vector3(gd[0], gd[1], gd[2]))
		sims[String(d["name"])] = sim
	_add_colliders(skel, recipe, sims)
	return sims


static func _add_colliders(skel: Skeleton3D, recipe: Dictionary, sims: Dictionary) -> void:
	for nm: String in sims:
		var sim: SpringBoneSimulator3D = sims[nm]
		for c: Dictionary in recipe.get("colliders", []):
			var bn: String = skeleton_bone(skel, String(c["bone"]))
			var bi: int = skel.find_bone(bn)
			if bi < 0:
				continue
			var kids: PackedInt32Array = skel.get_bone_children(bi)
			var child_pos: Vector3 = Vector3(0, 0.3, 0)
			for k: int in kids:
				if not skel.get_bone_name(k).begins_with(CharacterLoader.SPRING_PREFIX):
					child_pos = skel.get_bone_rest(k).origin
					break
			var cap: SpringBoneCollisionCapsule3D = SpringBoneCollisionCapsule3D.new()
			cap.name = "Col_" + bn
			sim.add_child(cap)
			cap.bone_name = bn
			var r: float = float(c["radius"])
			var len: float = child_pos.length()
			cap.radius = r
			cap.height = len + 2.0 * r
			cap.mid_height = len
			cap.position_offset = child_pos * 0.5
			cap.rotation_offset = Quaternion(Vector3.UP, child_pos.normalized()) if child_pos.length() > 1e-5 else Quaternion.IDENTITY
		# every setting collides with all child colliders
		for i: int in sim.setting_count:
			sim.set_enable_all_child_collisions(i, true)


static func add_sockets(skel: Skeleton3D, recipe: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	var holder: Node3D = Node3D.new()
	holder.name = SOCKET_ROOT
	skel.add_child(holder)
	for nm: String in recipe.get("sockets", {}):
		var d: Dictionary = recipe["sockets"][nm]
		var att: BoneAttachment3D = BoneAttachment3D.new()
		att.name = "Attach_" + nm
		holder.add_child(att)
		# the parent is the holder, not the skeleton, so the attachment must be pointed at it
		att.use_external_skeleton = true
		att.external_skeleton = NodePath("../..")
		att.bone_name = skeleton_bone(skel, String(d["bone"]))
		var m: Marker3D = Marker3D.new()
		m.name = nm
		att.add_child(m)
		var o: Array = d.get("offset", [0, 0, 0])
		m.position = Vector3(o[0], o[1], o[2])
		out[nm] = m
	return out


static func build_tree(ap: AnimationPlayer, model: Node) -> AnimationTree:
	var tree: AnimationTree = AnimationTree.new()
	tree.name = "AnimationTree"
	model.add_child(tree)
	tree.anim_player = tree.get_path_to(ap)
	var sm: AnimationNodeStateMachine = AnimationNodeStateMachine.new()
	var loco: AnimationNodeBlendSpace1D = AnimationNodeBlendSpace1D.new()
	loco.min_space = 0.0
	loco.max_space = 6.0
	for e: Array in [["Idle", 0.0], ["Walk", 1.4], ["Jog", 3.2], ["Sprint", 5.6]]:
		if ap.has_animation(e[0]):
			var an: AnimationNodeAnimation = AnimationNodeAnimation.new()
			an.animation = e[0]
			loco.add_blend_point(an, e[1], -1, StringName(e[0]))
	sm.add_node("locomotion", loco)
	var crouch: AnimationNodeBlendSpace1D = AnimationNodeBlendSpace1D.new()
	crouch.min_space = 0.0
	crouch.max_space = 1.5
	for e: Array in [["Crouch_Idle", 0.0], ["Crouch_Walk", 1.0]]:
		if ap.has_animation(e[0]):
			var an2: AnimationNodeAnimation = AnimationNodeAnimation.new()
			an2.animation = e[0]
			crouch.add_blend_point(an2, e[1], -1, StringName(e[0]))
	sm.add_node("crouch", crouch)
	var singles: Dictionary = {"walk_formal": "Walk_Formal", "roll": "Roll", "punch_jab": "Punch_Jab", "punch_cross": "Punch_Cross",
		"talk": "Talk", "interact": "Interact"}
	for st: String in singles:
		if ap.has_animation(singles[st]):
			var a: AnimationNodeAnimation = AnimationNodeAnimation.new()
			a.animation = singles[st]
			sm.add_node(st, a)
	for e: Array in [["jump_start", "Jump_Start"], ["jump", "Jump"], ["jump_land", "Jump_Land"]]:
		if ap.has_animation(e[1]):
			var j: AnimationNodeAnimation = AnimationNodeAnimation.new()
			j.animation = e[1]
			if JUMP_TIMES.has(e[0]):
				j.use_custom_timeline = true
				j.stretch_time_scale = true
				j.timeline_length = JUMP_TIMES[e[0]]
			sm.add_node(e[0], j)
	var xfade: float = 0.15
	var names: Array = []
	for st: String in ["locomotion", "crouch"] + singles.keys():
		if sm.has_node(st):
			names.append(st)
	var start: AnimationNodeStateMachineTransition = AnimationNodeStateMachineTransition.new()
	start.advance_mode = AnimationNodeStateMachineTransition.ADVANCE_MODE_AUTO  # else nothing plays until travel()
	sm.add_transition("Start", "locomotion", start)
	for st: String in names:
		if st == "locomotion":
			continue
		var t1: AnimationNodeStateMachineTransition = AnimationNodeStateMachineTransition.new()
		t1.xfade_time = xfade
		sm.add_transition("locomotion", st, t1)
		var t2: AnimationNodeStateMachineTransition = AnimationNodeStateMachineTransition.new()
		t2.xfade_time = xfade
		if st in ["roll", "punch_jab", "punch_cross", "interact"]:
			t2.advance_mode = AnimationNodeStateMachineTransition.ADVANCE_MODE_AUTO
			t2.switch_mode = AnimationNodeStateMachineTransition.SWITCH_MODE_AT_END
		sm.add_transition(st, "locomotion", t2)
	# [from, to, plays out before switching]
	for e: Array in [["locomotion", "jump_start", false], ["locomotion", "jump", false], ["jump_start", "jump", true],
			["jump_start", "jump_land", false], ["jump_start", "locomotion", false], ["jump", "jump_land", false],
			["jump", "locomotion", false], ["jump_land", "locomotion", true], ["jump_land", "jump_start", false],
			["jump_land", "roll", false]]:
		if not (sm.has_node(e[0]) and sm.has_node(e[1])):
			continue
		var t: AnimationNodeStateMachineTransition = AnimationNodeStateMachineTransition.new()
		t.xfade_time = 0.08
		if e[2]:
			t.advance_mode = AnimationNodeStateMachineTransition.ADVANCE_MODE_AUTO
			t.switch_mode = AnimationNodeStateMachineTransition.SWITCH_MODE_AT_END
		sm.add_transition(e[0], e[1], t)
	tree.tree_root = sm
	return tree


## Returns {skeleton, player, tree, sims, sockets}. opts: tree(bool), springs(bool), manual(bool), materials(bool)
static func assemble(model: Node3D, recipe: Dictionary, opts: Dictionary = {}) -> Dictionary:
	var skel: Skeleton3D = CharacterLoader.find_skeleton(model)
	if skel == null:
		return {}
	skel.unique_name_in_owner = true
	var ap: AnimationPlayer = AnimationPlayer.new()
	ap.name = "AnimationPlayer"
	model.add_child(ap)
	ap.root_node = NodePath("..")
	ap.add_animation_library("", clip_library(CharacterLoader.CLIPS_GLB))
	var out: Dictionary = {"skeleton": skel, "player": ap, "tree": null, "sims": {}, "sockets": {}}
	if opts.get("materials", true):
		ClaraMaterials.apply(model)
	if opts.get("springs", true):
		out["sims"] = add_springs(skel, recipe)
	out["sockets"] = add_sockets(skel, recipe)
	if opts.get("tree", true):
		out["tree"] = build_tree(ap, model)
		(out["tree"] as AnimationTree).active = true
	if opts.get("manual", false):
		ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		skel.modifier_callback_mode_process = Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_MANUAL
	return out
