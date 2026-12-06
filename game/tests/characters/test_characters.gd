extends "res://tests/test_base.gd"
## P1a character pipeline tests: recipe -> GLB -> Godot import, humanoid BoneMap, retargeted clips, feet on floor,
## spring bones, budgets. Run by tests/characters/run_characters.gd.

const RECIPE: String = "res://data/characters/crowd_man_01.json"
const GLB: String = "res://assets/characters/crowd_man_01.glb"
const FOOT_TOL: float = 0.05  ## metres
const SPRING_MIN_ANGLE: float = 0.02  ## radians the hem must swing when the character moves


func _recipe() -> Dictionary:
	return CharacterLoader.load_recipe(RECIPE)


func _spawn(springs: bool = true) -> Node3D:
	var root: Node3D = CharacterLoader.spawn(GLB, CharacterLoader.CLIPS_GLB, springs, true)
	if root != null:
		tree.root.add_child(root)
	return root


func _free(n: Node) -> void:
	if n != null:
		n.queue_free()
	await tree.process_frame


func test_recipe_and_glb_import() -> void:
	var r: Dictionary = _recipe()
	check(r.get("schema", "") == "character/v1", "recipe schema tag")
	check(int(r.get("seed", -1)) >= 0 and String(r.get("id", "")) == "crowd_man_01", "recipe id/seed")
	var root: Node3D = _spawn()
	check(root != null, "GLB spawns")
	if root == null:
		return
	check(CharacterLoader.find_skeleton(root) != null, "skeleton imported and renamed to GeneralSkeleton (BoneMap applied)")
	await _free(root)


func test_humanoid_bones_mapped() -> void:
	var root: Node3D = _spawn()
	if root == null:
		check(false, "spawn failed")
		return
	var sk: Skeleton3D = CharacterLoader.find_skeleton(root)
	var profile: SkeletonProfileHumanoid = SkeletonProfileHumanoid.new()
	var pnames: PackedStringArray = []
	for i: int in profile.bone_size:
		pnames.append(profile.get_bone_name(i))
	for b: String in CharacterBoneMaps.REQUIRED:
		check(sk.find_bone(b) >= 0, "required humanoid bone missing: " + b)
	var fingers: bool = bool(_recipe().get("rig", {}).get("fingers", true))
	if fingers:
		for b: String in ["LeftIndexProximal", "RightThumbDistal", "LeftLittleDistal"]:
			check(sk.find_bone(b) >= 0, "finger bone missing: " + b)
	# every bone is either a humanoid profile bone or a known extra (coat hem chain); nothing keeps a raw MPFB name
	for i: int in sk.get_bone_count():
		var n: String = sk.get_bone_name(i)
		check(n in pnames or n.begins_with(CharacterLoader.SPRING_PREFIX), "unmapped bone left on skeleton: " + n)
	await _free(root)


func test_clips_exist_loop_and_resolve() -> void:
	var root: Node3D = _spawn()
	if root == null:
		check(false, "spawn failed")
		return
	var ap: AnimationPlayer = root.get_node("AnimationPlayer")
	var sk: Skeleton3D = CharacterLoader.find_skeleton(root)
	for clip: String in ["Idle", "Walk"]:
		check(ap.has_animation(clip), "clip missing: " + clip)
		if not ap.has_animation(clip):
			continue
		var a: Animation = ap.get_animation(clip)
		check(a.loop_mode != Animation.LOOP_NONE, clip + " does not loop")
		check(a.length > 0.5, clip + " too short")
		var tracks_ok: int = 0
		for t: int in a.get_track_count():
			var bone: String = String(a.track_get_path(t)).get_slice(":", 1)
			if sk.find_bone(bone) >= 0:
				tracks_ok += 1
		check(tracks_ok >= 20, "%s: only %d tracks resolve to skeleton bones" % [clip, tracks_ok])
		# seamless loop: pose at t=0 and t=length agree
		var hips: int = sk.find_bone("Hips")
		ap.play(clip)
		ap.seek(0.0, true)
		sk.advance(0.0)
		var p0: Vector3 = sk.get_bone_pose_position(hips)
		var q0: Quaternion = sk.get_bone_pose_rotation(hips)
		ap.seek(a.length - 0.0001, true)
		sk.advance(0.0)
		var p1: Vector3 = sk.get_bone_pose_position(hips)
		var q1: Quaternion = sk.get_bone_pose_rotation(hips)
		check(p0.distance_to(p1) < 0.03 and q0.angle_to(q1) < 0.1, "%s loop seam: dpos=%.3f dang=%.3f" % [clip, p0.distance_to(p1), q0.angle_to(q1)])
	await _free(root)


func test_walk_feet_stay_on_floor() -> void:
	var root: Node3D = _spawn(false)
	if root == null:
		check(false, "spawn failed")
		return
	var ap: AnimationPlayer = root.get_node("AnimationPlayer")
	var sk: Skeleton3D = CharacterLoader.find_skeleton(root)
	var toes: Array[int] = [sk.find_bone("LeftToes"), sk.find_bone("RightToes")]
	var foot: Array[int] = [sk.find_bone("LeftFoot"), sk.find_bone("RightFoot")]
	var rest_toe_y: float = sk.get_bone_global_rest(toes[0]).origin.y
	var rest_ankle_y: float = sk.get_bone_global_rest(foot[0]).origin.y
	var a: Animation = ap.get_animation("Walk")
	ap.play("Walk")
	var low_max: float = -1000.0
	var low_min: float = 1000.0
	var any_below: float = 1000.0
	var n: int = 48
	for i: int in n:
		ap.seek(a.length * float(i) / float(n), true)
		sk.advance(0.0)
		var ys: Array[float] = []
		for t: int in toes:
			ys.append(sk.get_bone_global_pose(t).origin.y)
		var low: float = minf(ys[0], ys[1])
		low_max = maxf(low_max, low)
		low_min = minf(low_min, low)
		any_below = minf(any_below, low)
	print("INFO walk feet: lowest toe y per frame in [%.3f, %.3f] m (rest toe %.3f, rest ankle %.3f)" % [low_min, low_max, rest_toe_y, rest_ankle_y])
	check(low_min > -FOOT_TOL, "foot sinks %.3f m below the floor" % low_min)
	check(low_max < FOOT_TOL + rest_toe_y, "no foot near the floor in some frame (lowest toe %.3f m up)" % low_max)
	await _free(root)


## Modifier (spring) output is only visible while the skeleton is being updated, not through the pose getters afterwards,
## so with springs the rotation is captured from SkeletonModifier3D.modification_processed.
func _hem_rot(sk: Skeleton3D, bone: int) -> Quaternion:
	return sk.get_bone_global_pose(bone).basis.get_rotation_quaternion()


## One fixed 1/60 s step. Skeleton3D.advance() only accumulates the delta; modifiers (springs) run at end of frame.
func _step(ap: AnimationPlayer, sk: Skeleton3D) -> void:
	ap.advance(1.0 / 60.0)
	sk.advance(1.0 / 60.0)
	await tree.process_frame


func _run_hem(springs: bool) -> float:
	var root: Node3D = _spawn(springs)
	var ap: AnimationPlayer = root.get_node("AnimationPlayer")
	var sk: Skeleton3D = CharacterLoader.find_skeleton(root)
	var bone: int = sk.find_bone("coat_hem_bl_02")
	var last: Array = [Quaternion()]
	var sim: SpringBoneSimulator3D = sk.get_node_or_null("CoatSprings") as SpringBoneSimulator3D
	if sim != null:
		sim.modification_processed.connect(func() -> void: last[0] = _hem_rot(sk, bone))
	ap.play("Idle")
	for i: int in 40:
		await _step(ap, sk)
		if sim == null:
			last[0] = _hem_rot(sk, bone)
	var ref: Quaternion = last[0]
	var worst: float = 0.0
	# walk the whole character forward then stop: hem must lag / swing
	for i: int in 50:
		if i < 30:
			root.position.z += 0.06
		await _step(ap, sk)
		if sim == null:
			last[0] = _hem_rot(sk, bone)
		worst = maxf(worst, (last[0] as Quaternion).angle_to(ref))
	await _free(root)
	return worst


func test_spring_bones_react() -> void:
	var with_springs: float = await _run_hem(true)
	var without: float = await _run_hem(false)
	print("INFO spring hem swing: with=%.4f rad, without=%.4f rad" % [with_springs, without])
	check(with_springs > SPRING_MIN_ANGLE, "hem bone barely moves with springs (%.4f rad)" % with_springs)
	check(with_springs > without + SPRING_MIN_ANGLE * 0.5, "spring motion not distinguishable from animation (%.4f vs %.4f)" % [with_springs, without])


func _mesh_tris(n: Node) -> int:
	var total: int = 0
	for m: Node in n.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = (m as MeshInstance3D).mesh
		for s: int in mesh.get_surface_count():
			var arr: Array = mesh.surface_get_arrays(s)
			var idx: Variant = arr[Mesh.ARRAY_INDEX]
			total += (idx as PackedInt32Array).size() / 3 if idx != null else (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	return total


func test_budgets_from_recipe() -> void:
	var r: Dictionary = _recipe()
	var root: Node3D = _spawn()
	if root == null:
		check(false, "spawn failed")
		return
	var sk: Skeleton3D = CharacterLoader.find_skeleton(root)
	var tris: int = _mesh_tris(root)
	print("INFO budgets: tris=%d/%d bones=%d/%d" % [tris, int(r["budgets"]["tris"]), sk.get_bone_count(), int(r["budgets"]["bones"])])
	check(tris <= int(r["budgets"]["tris"]), "tris %d over budget %d" % [tris, int(r["budgets"]["tris"])])
	check(sk.get_bone_count() <= int(r["budgets"]["bones"]), "bones %d over budget %d" % [sk.get_bone_count(), int(r["budgets"]["bones"])])
	# height in metres, Y-up: the mesh bounds must match the recipe within 3 cm
	var top: float = -1000.0
	var bot: float = 1000.0
	for m: Node in root.find_children("Body", "MeshInstance3D", true, false):
		var bb: AABB = (m as MeshInstance3D).get_aabb()
		top = maxf(top, bb.end.y)
		bot = minf(bot, bb.position.y)
	var h: float = float(r["body"]["height_m"])
	check(absf((top - bot) - h) < 0.03 and absf(bot) < 0.03, "height %.3f vs recipe %.3f (floor %.3f)" % [top - bot, h, bot])
	await _free(root)
