extends "res://tests/test_base.gd"
## The Meshy-built Clara must retarget to the humanoid profile and play the shared game clips.

const CLIPS: PackedStringArray = ["Idle", "Walk", "Walk_Formal", "Sprint", "Jog", "Roll", "Punch_Jab", "Punch_Cross", "Crouch_Idle", "Crouch_Walk", "Talk", "Interact"]
const FEET_TOL: float = 0.05
const MAX_TRIS: int = 16000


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
