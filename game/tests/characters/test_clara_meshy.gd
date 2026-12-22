extends "res://tests/test_base.gd"
## The Meshy-built Clara must retarget to the humanoid profile and play the shared game clips.

const CLIPS: PackedStringArray = ["Idle", "Walk", "Walk_Formal", "Sprint", "Jog", "Roll", "Punch_Jab", "Punch_Cross", "Crouch_Idle", "Crouch_Walk", "Talk", "Interact"]
const LOOPING: PackedStringArray = ["Idle", "Walk", "Walk_Formal", "Sprint", "Jog", "Crouch_Idle", "Crouch_Walk", "Talk"]
const FEET_TOL: float = 0.05
const MAX_TRIS: int = 16000
const MAX_SKIRT_STRETCH: float = 0.18  ## m, longest stretch of a skirt edge in motion


func test_humanoid_bones_and_budget() -> void:
	var root: Node3D = ClaraMeshy.spawn(false, true)
	check(root != null, "spawns with a GeneralSkeleton")
	if root == null:
		return
	tree.root.add_child(root)
	var sk: Skeleton3D = CharacterLoader.find_skeleton(root)
	for bone: String in CharacterBoneMaps.REQUIRED:
		check(sk.find_bone(bone) >= 0, "humanoid bone " + bone)
	var tris: int = 0
	var top: float = 0.0
	for n: Node in root.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = (n as MeshInstance3D).mesh
		for s: int in mesh.get_surface_count():
			tris += (mesh.surface_get_arrays(s)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
		top = maxf(top, mesh.get_aabb().end.y)
	check(tris > 0 and tris <= MAX_TRIS, "triangle budget: %d" % tris)
	check(absf(top - 1.68) < 0.05, "height 1.68 m: %.3f" % top)
	root.queue_free()
	await tree.process_frame


func test_game_clips_drive_the_rig() -> void:
	var root: Node3D = ClaraMeshy.spawn(false, true)
	if root == null:
		check(false, "spawn")
		return
	tree.root.add_child(root)
	var sk: Skeleton3D = CharacterLoader.find_skeleton(root)
	var ap: AnimationPlayer = root.get_node("AnimationPlayer") as AnimationPlayer
	for clip: String in CLIPS:
		check(ap.has_animation(clip), "clip " + clip)
		if not ap.has_animation(clip):
			continue
		sk.reset_bone_poses()
		ap.play(clip)
		ap.seek(0.3, true)
		var turned: float = 0.0
		for bone: String in ["LeftUpperArm", "RightUpperArm", "LeftUpperLeg", "RightUpperLeg"]:
			var i: int = sk.find_bone(bone)
			turned = maxf(turned, sk.get_bone_pose_rotation(i).angle_to(sk.get_bone_rest(i).basis.get_rotation_quaternion()))
		check(turned > 0.1, "%s moves the limbs (%.2f rad)" % [clip, turned])
	sk.reset_bone_poses()
	ap.play("Idle")
	ap.seek(1.0, true)
	for foot: String in ["LeftToes", "RightToes"]:
		var y: float = (sk.global_transform * sk.get_bone_global_pose(sk.find_bone(foot))).origin.y
		check(absf(y - 0.033) < FEET_TOL, "%s on the floor in Idle: %.3f" % [foot, y])
	root.queue_free()
	await tree.process_frame


## Largest rotation of a coat tail tip away from its Idle pose while walking forward.
func _tail_swing(springs: bool) -> float:
	var root: Node3D = ClaraMeshy.spawn(false, true, springs)
	tree.root.add_child(root)
	await tree.process_frame
	var sk: Skeleton3D = CharacterLoader.find_skeleton(root)
	var bone: int = sk.find_bone("coat_tail_bl_03")
	var last: Array = [Quaternion()]
	var sim: SpringBoneSimulator3D = sk.get_node_or_null("TailSprings") as SpringBoneSimulator3D
	if sim != null:
		sim.modification_processed.connect(func() -> void: last[0] = sk.get_bone_global_pose(bone).basis.get_rotation_quaternion())
	var ap: AnimationPlayer = root.get_node("AnimationPlayer") as AnimationPlayer
	ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	var ref: Quaternion = Quaternion()
	var worst: float = 0.0
	ap.play("Idle")
	for i: int in 190:
		if i == 40:
			ref = last[0]
			ap.play("Walk")
		if i >= 40:
			root.position.z += 1.4 / 60.0
		ap.advance(1.0 / 60.0)
		sk.advance(1.0 / 60.0)
		await tree.process_frame
		if sim == null:
			last[0] = sk.get_bone_global_pose(bone).basis.get_rotation_quaternion()
		if i >= 40:
			worst = maxf(worst, (last[0] as Quaternion).angle_to(ref))
	root.queue_free()
	await tree.process_frame
	return worst


func test_coat_springs_and_sockets() -> void:
	var root: Node3D = ClaraMeshy.spawn(false, true)
	tree.root.add_child(root)
	await tree.process_frame
	var sk: Skeleton3D = CharacterLoader.find_skeleton(root)
	var sim: SpringBoneSimulator3D = sk.get_node_or_null("TailSprings") as SpringBoneSimulator3D
	check(sim != null and sim.setting_count == 4, "four coat spring chains")
	for socket: String in ["hand_r", "hand_l", "head_top", "back", "hip"]:
		check(root.find_child(socket, true, false) is Marker3D, "socket " + socket)
	var head: Marker3D = root.find_child("head_top", true, false) as Marker3D
	sk.advance(0.0)
	await tree.process_frame
	check(head != null and head.global_position.y > 1.45, "head socket is at the head: %s" % (head.global_position if head != null else Vector3.ZERO))
	root.queue_free()
	await tree.process_frame
	var with_s: float = await _tail_swing(true)
	var without: float = await _tail_swing(false)
	print("INFO meshy swing: springs %.3f rad, anim only %.3f rad" % [with_s, without])
	check(absf(with_s - without) > 0.03, "coat tail swings: %.3f vs %.3f rad" % [with_s, without])


func test_face_shapes() -> void:
	var root: Node3D = ClaraMeshy.spawn(false, true, false)
	tree.root.add_child(root)
	await tree.process_frame
	var names: PackedStringArray = FaceShapes.shape_names(root)
	for shape: String in FaceShapes.VISEMES + FaceShapes.EXPRESSIONS + FaceShapes.BLINKS:
		check(shape in names, "face shape " + shape)
	check(FaceShapes.set_viseme(root, "aa", 1.0), "viseme can be set")
	root.queue_free()
	await tree.process_frame


func test_blinks_by_herself() -> void:
	var root: Node3D = ClaraMeshy.spawn(false, true, false)
	tree.root.add_child(root)
	await tree.process_frame
	var blink: ClaraBlink = root.get_node("Blink") as ClaraBlink
	blink.set_process(false)
	var mesh: MeshInstance3D = FaceShapes.face_meshes(root)[0]
	var left: int = mesh.find_blend_shape_by_name("blink_l")
	var starts: Array[float] = []
	var peak: float = 0.0
	var shut: bool = false
	for i: int in 60 * 30:  # half a minute at 60 Hz
		blink.advance(1.0 / 60.0)
		var w: float = mesh.get_blend_shape_value(left)
		peak = maxf(peak, w)
		if w > 0.0 and not shut:
			starts.append(i / 60.0)
		shut = w > 0.0
	check(peak > 0.99, "eyes close fully: %.2f" % peak)
	check(starts.size() >= 4 and starts.size() <= 15, "blinks in 30 s: %d" % starts.size())
	for i: int in range(1, starts.size()):
		var gap: float = starts[i] - starts[i - 1]
		check(gap > ClaraBlink.GAP_MIN and gap < ClaraBlink.GAP_MAX + 0.5, "gap between blinks %.2f s" % gap)
	root.queue_free()
	await tree.process_frame


## The skirt has large triangles and no legs under it: a shin weight there drags a corner out into a spike.
## The very hem is left out: it joins the stockings and has to bend a little with them.
func test_skirt_does_not_follow_shins() -> void:
	var root: Node3D = ClaraMeshy.spawn(false, true, false)
	var mi: MeshInstance3D = root.find_children("*", "MeshInstance3D", true, false)[0]
	var checked: int = 0
	var bad: int = 0
	for s: int in mi.mesh.get_surface_count():
		var arrays: Array = mi.mesh.surface_get_arrays(s)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var per: int = bones.size() / verts.size()
		for v: int in verts.size():
			var names: Dictionary = {}
			for j: int in per:
				if weights[v * per + j] > 0.05:
					names[String(mi.skin.get_bind_name(bones[v * per + j]))] = true
			if not names.keys().any(func(n: String) -> bool: return n.begins_with("coat_tail")) or verts[v].y < 0.40:
				continue
			checked += 1
			if names.keys().any(func(n: String) -> bool: return n.ends_with("LowerLeg") or n.ends_with("Foot")):
				bad += 1
	print("INFO meshy skirt: %d cloth vertices, %d follow a shin or foot" % [checked, bad])
	check(checked > 500 and bad == 0, "%d of %d skirt vertices follow a shin or foot" % [bad, checked])
	root.free()


## A hem vertex tied to the wrong bone, or a skirt front that lags the thigh, drags cloth triangles out into flaps.
## Follows every skirt edge through the fast and deep poses and checks how much longer than at rest it gets.
func test_skirt_does_not_tear_in_motion() -> void:
	var root: Node3D = ClaraMeshy.spawn(false, true, false)
	tree.root.add_child(root)
	await tree.process_frame
	var sk: Skeleton3D = CharacterLoader.find_skeleton(root)
	var ap: AnimationPlayer = root.get_node("AnimationPlayer") as AnimationPlayer
	var mi: MeshInstance3D = root.find_children("*", "MeshInstance3D", true, false)[0]
	var arrays: Array = mi.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var per: int = bones.size() / verts.size()
	var cloth: PackedByteArray = []
	cloth.resize(verts.size())
	for v: int in verts.size():
		for j: int in per:
			if verts[v].y < 0.9 and weights[v * per + j] > 0.05 and String(mi.skin.get_bind_name(bones[v * per + j])).begins_with("coat_tail"):
				cloth[v] = 1
	var edges: Dictionary = {}
	var used: Dictionary = {}
	for t: int in range(0, idx.size(), 3):
		for e: int in 3:
			var a: int = idx[t + e]
			var b: int = idx[t + (e + 1) % 3]
			if cloth[a] == 1 or cloth[b] == 1:
				edges[Vector2i(mini(a, b), maxi(a, b))] = verts[a].distance_to(verts[b])
				used[a] = true
				used[b] = true
	check(edges.size() > 1000, "skirt edges found: %d" % edges.size())
	for clip: String in ["Walk", "Jog", "Sprint", "Crouch_Idle", "Crouch_Walk"]:
		var worst: float = 0.0
		ap.play(clip)
		for f: int in 8:
			ap.seek(ap.get_animation(clip).length * f / 8.0, true)
			var xf: Array[Transform3D] = []
			for i: int in mi.skin.get_bind_count():
				xf.append(sk.get_bone_global_pose(sk.find_bone(mi.skin.get_bind_name(i))) * mi.skin.get_bind_pose(i))
			var posed: Dictionary = {}
			for v: int in used:
				var p: Vector3 = Vector3.ZERO
				for j: int in per:
					p += (xf[bones[v * per + j]] * verts[v]) * weights[v * per + j]
				posed[v] = p
			for e: Vector2i in edges:
				worst = maxf(worst, (posed[e.x] as Vector3).distance_to(posed[e.y]) - float(edges[e]))
		print("INFO meshy skirt stretch %s: %.3f m" % [clip, worst])
		check(worst < MAX_SKIRT_STRETCH, "%s: a skirt edge stretches by %.3f m" % [clip, worst])
	root.queue_free()
	await tree.process_frame


func test_clips_loop_and_tree_states() -> void:
	var root: Node3D = ClaraMeshy.spawn(true, true)
	tree.root.add_child(root)
	await tree.process_frame
	var ap: AnimationPlayer = root.get_node("AnimationPlayer") as AnimationPlayer
	for clip: String in LOOPING:
		check(ap.has_animation(clip) and ap.get_animation(clip).loop_mode != Animation.LOOP_NONE, clip + " loops")
	var sm: AnimationNodeStateMachine = (root.get_node("AnimationTree") as AnimationTree).tree_root as AnimationNodeStateMachine
	for st: String in ["locomotion", "crouch", "walk_formal", "roll", "punch_jab", "punch_cross", "talk", "interact", "jump_start", "jump", "jump_land"]:
		check(sm.has_node(st), "state " + st)
	var loco: AnimationNodeBlendSpace1D = sm.get_node("locomotion") as AnimationNodeBlendSpace1D
	check(loco != null and loco.get_blend_point_count() == 4, "locomotion blends idle, walk, jog and sprint")
	root.queue_free()
	await tree.process_frame


func test_thigh_and_calf_colliders() -> void:
	var root: Node3D = ClaraMeshy.spawn(false, true)
	check(root.find_children("*", "SpringBoneCollisionCapsule3D", true, false).size() >= 4, "coat springs collide with both thighs and calves")
	root.free()


## In both walks one boot is always down: the lowest boot vertex stays near the floor.
func test_boots_stay_on_floor_when_walking() -> void:
	var root: Node3D = ClaraMeshy.spawn(false, true, false)
	tree.root.add_child(root)
	await tree.process_frame
	var sk: Skeleton3D = CharacterLoader.find_skeleton(root)
	var ap: AnimationPlayer = root.get_node("AnimationPlayer") as AnimationPlayer
	var mi: MeshInstance3D = root.find_children("*", "MeshInstance3D", true, false)[0]
	var arrays: Array = mi.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var per: int = bones.size() / verts.size()
	for clip: String in ["Walk", "Walk_Formal"]:
		ap.play(clip)
		var low: float = 1000.0
		var high: float = -1000.0
		for f: int in 24:
			ap.seek(ap.get_animation(clip).length * f / 24.0, true)
			var xf: Array[Transform3D] = []
			for i: int in mi.skin.get_bind_count():
				xf.append(sk.get_bone_global_pose(sk.find_bone(mi.skin.get_bind_name(i))) * mi.skin.get_bind_pose(i))
			var lowest: float = 1000.0
			for v: int in verts.size():
				if verts[v].y > 0.12:
					continue
				var p: Vector3 = Vector3.ZERO
				for j: int in per:
					p += (xf[bones[v * per + j]] * verts[v]) * weights[v * per + j]
				lowest = minf(lowest, p.y)
			low = minf(low, lowest)
			high = maxf(high, lowest)
		print("INFO meshy boots %s: lowest vertex between %.3f and %.3f m" % [clip, low, high])
		check(low > -FEET_TOL and high < FEET_TOL, "%s: lowest boot vertex between %.3f and %.3f m" % [clip, low, high])
	root.queue_free()
	await tree.process_frame
