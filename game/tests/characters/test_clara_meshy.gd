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
