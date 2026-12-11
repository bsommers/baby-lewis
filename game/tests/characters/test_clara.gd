extends "res://tests/test_base.gd"
## P1b hero-character tests (Clara): budgets, bone mapping, clips, spring swing at walk and sprint, thigh-skirt penetration
## (CPU-skinned vertices against the recipe's capsule colliders), feet on the floor, face shape keys, sockets, AnimationTree.

const SCENE: String = "res://scenes/characters/clara.tscn"
const RECIPE: String = "res://data/characters/clara_vane.json"
const FEET_TOL: float = 0.03
const SWING_WALK_MIN: float = 0.03  ## rad, tail bone swing vs the animation-only baseline at 1.4 m/s
const SWING_SPRINT_MIN: float = 0.08  ## rad at 5.6 m/s
const SKIN_STEP: int = 5
const REQUIRED_CLIPS: PackedStringArray = ["Idle", "Walk", "Walk_Formal", "Sprint", "Jog", "Roll", "Punch_Jab", "Punch_Cross", "Crouch_Idle", "Crouch_Walk", "Talk", "Interact"]
const LOOPING: PackedStringArray = ["Idle", "Walk", "Walk_Formal", "Sprint", "Jog", "Crouch_Idle", "Crouch_Walk", "Talk"]


func _spawn(springs: bool = true, tree_on: bool = false) -> Clara:
	var c: Clara = (load(SCENE) as PackedScene).instantiate() as Clara
	c.manual_step = true
	c.use_tree = tree_on
	c.use_springs = springs
	tree.root.add_child(c)
	return c


func _free(n: Node) -> void:
	if n != null:
		n.queue_free()
	await tree.process_frame


func _recipe() -> Dictionary:
	return ClaraRig.load_json(RECIPE)


func _mesh_tris(n: Node) -> int:
	var total: int = 0
	for m: Node in n.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = (m as MeshInstance3D).mesh
		for s: int in mesh.get_surface_count():
			var arr: Array = mesh.surface_get_arrays(s)
			var idx: Variant = arr[Mesh.ARRAY_INDEX]
			total += (idx as PackedInt32Array).size() / 3 if idx != null else (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	return total


## CPU skinning of every SKIN_STEP-th vertex into skeleton space (valid inside modification_processed or after advance without springs).
func _skinned(c: Clara, mesh_name: String, step: int = SKIN_STEP) -> PackedVector3Array:
	var out: PackedVector3Array = []
	var mi: MeshInstance3D = c.find_child(mesh_name, true, false) as MeshInstance3D
	if mi == null or mi.skin == null:
		return out
	var sk: Skeleton3D = c.skeleton
	var skin: Skin = mi.skin
	var xf: Array[Transform3D] = []
	for i: int in skin.get_bind_count():
		var bi: int = sk.find_bone(skin.get_bind_name(i)) if skin.get_bind_name(i) != "" else skin.get_bind_bone(i)
		xf.append(sk.get_bone_global_pose(bi) * skin.get_bind_pose(i) if bi >= 0 else Transform3D.IDENTITY)
	var arr: Array = mi.mesh.surface_get_arrays(0)
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var bn: PackedInt32Array = arr[Mesh.ARRAY_BONES]
	var wt: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
	var per: int = bn.size() / v.size()
	var i2: int = 0
	while i2 < v.size():
		var p: Vector3 = Vector3.ZERO
		for k: int in per:
			var w: float = wt[i2 * per + k]
			if w > 0.0:
				p += (xf[bn[i2 * per + k]] * v[i2]) * w
		out.append(p)
		i2 += step
	return out


func test_budgets_and_height() -> void:
	var r: Dictionary = _recipe()
	check(r.get("schema", "") == "character/v1" and String(r.get("id", "")) == "clara_vane", "recipe schema/id")
	var c: Clara = _spawn(false)
	await tree.process_frame
	var sk: Skeleton3D = c.skeleton
	var tris: int = _mesh_tris(c)
	print("INFO clara budgets: tris=%d/%d bones=%d/%d" % [tris, int(r["budgets"]["tris"]), sk.get_bone_count(), int(r["budgets"]["bones"])])
	check(tris <= int(r["budgets"]["tris"]), "tris %d over budget" % tris)
	check(sk.get_bone_count() <= int(r["budgets"]["bones"]), "bones %d over budget" % sk.get_bone_count())
	check(tris <= 60000 and sk.get_bone_count() <= 80, "hero budget 60k tris / 80 bones")
	var top: float = -1000.0
	var bot: float = 1000.0
	for n: String in ["Head", "Boots"]:
		var mi: MeshInstance3D = c.find_child(n, true, false) as MeshInstance3D
		var bb: AABB = mi.get_aabb()
		top = maxf(top, bb.end.y)
		bot = minf(bot, bb.position.y)
	var h: float = float(r["body"]["height_m"])
	check(absf(top - h) < 0.04 and absf(bot) < FEET_TOL, "height top %.3f vs %.3f, soles at %.3f" % [top, h, bot])
	await _free(c)


func test_bones_mapped_and_extras() -> void:
	var c: Clara = _spawn(false)
	await tree.process_frame
	var sk: Skeleton3D = c.skeleton
	for b: String in CharacterBoneMaps.REQUIRED:
		check(sk.find_bone(b) >= 0, "required humanoid bone missing: " + b)
	for b: String in ["LeftIndexProximal", "RightThumbDistal", "LeftLittleDistal", "RightRingIntermediate"]:
		check(sk.find_bone(b) >= 0, "finger bone missing: " + b)
	var profile: SkeletonProfileHumanoid = SkeletonProfileHumanoid.new()
	var pn: PackedStringArray = []
	for i: int in profile.bone_size:
		pn.append(profile.get_bone_name(i))
	var extras: int = 0
	for i: int in sk.get_bone_count():
		var n: String = sk.get_bone_name(i)
		if n in pn:
			continue
		extras += 1
		check(n.begins_with(("coat_tail_")) or n.begins_with("skirt_") or n.begins_with("ribbon_"), "unmapped bone left on skeleton: " + n)
	# 4 tail chains x 3 + 8 skirt + 2 ribbon chains x 2
	check(extras == 12 + 8 + 4, "expected 24 spring bones, found %d" % extras)
	await _free(c)


func test_clips_present_and_looping() -> void:
	var c: Clara = _spawn(false)
	await tree.process_frame
	var ap: AnimationPlayer = c.player
	var sk: Skeleton3D = c.skeleton
	for clip: String in REQUIRED_CLIPS:
		check(ap.has_animation(clip), "clip missing: " + clip)
		if not ap.has_animation(clip):
			continue
		var a: Animation = ap.get_animation(clip)
		check(a.length > 0.3, clip + " too short")
		if clip in LOOPING:
			check(a.loop_mode != Animation.LOOP_NONE, clip + " does not loop")
		var ok: int = 0
		for t: int in a.get_track_count():
			if sk.find_bone(String(a.track_get_path(t)).get_slice(":", 1)) >= 0:
				ok += 1
		check(ok >= 40, "%s: only %d tracks resolve (fingers on)" % [clip, ok])
	await _free(c)


func test_animation_tree_states() -> void:
	var c: Clara = _spawn(false, true)
	await tree.process_frame
	check(c.tree != null and c.tree.tree_root is AnimationNodeStateMachine, "AnimationTree with a state machine")
	if c.tree != null:
		var sm: AnimationNodeStateMachine = c.tree.tree_root as AnimationNodeStateMachine
		for st: String in ["locomotion", "crouch", "walk_formal", "roll", "punch_jab", "punch_cross", "talk", "interact"]:
			check(sm.has_node(st), "state missing: " + st)
		var loco: AnimationNodeBlendSpace1D = sm.get_node("locomotion") as AnimationNodeBlendSpace1D
		check(loco != null and loco.get_blend_point_count() == 4, "locomotion blend space has idle/walk/jog/sprint")
	await _free(c)


func test_sockets_springs_colliders() -> void:
	var c: Clara = _spawn(true)
	await tree.process_frame
	for s: String in ["hand_r", "hand_l", "head_top", "back", "hip"]:
		check(c.sockets.has(s) and (c.sockets[s] as Node3D).is_inside_tree(), "socket missing: " + s)
	for g: String in ["TailSprings", "SkirtSprings", "RibbonSprings"]:
		check(c.sims.has(g), "spring group missing: " + g)
	var tails: SpringBoneSimulator3D = c.sims.get("TailSprings")
	var skirt: SpringBoneSimulator3D = c.sims.get("SkirtSprings")
	check(tails != null and tails.setting_count == 4, "4 tail chains")
	check(skirt != null and skirt.setting_count == 8, "8 skirt ring bones")
	var caps: int = 0
	for n: Node in c.find_children("*", "SpringBoneCollisionCapsule3D", true, false):
		caps += 1
	check(caps >= 4, "thigh/calf capsule colliders present (%d)" % caps)
	# per-garment settings come from the garment JSON, not hardcoded
	var g: Dictionary = ClaraRig.load_json("res://data/characters/garments/redingote_clara.json")
	check(is_equal_approx(tails.get_stiffness(0), float(g["spring"]["setting"]["stiffness"])), "tail stiffness comes from the garment JSON")
	await _free(c)


func _step(c: Clara, dt: float) -> void:
	c.player.advance(dt)
	c.skeleton.advance(dt)
	await tree.process_frame


## Max angle (rad) of `bone` relative to its pose after a settled stand, while the character moves at `speed` playing `clip`.
func _swing(clip: String, speed: float, springs: bool, bone_name: String, frames: int = 150) -> float:
	var c: Clara = _spawn(springs)
	await tree.process_frame
	var sk: Skeleton3D = c.skeleton
	var bone: int = sk.find_bone(bone_name)
	var last: Array = [Quaternion()]
	var sim: SpringBoneSimulator3D = c.sims.get("TailSprings") if springs else null
	if sim == null:
		for s: Variant in c.sims.values():
			sim = s
	if sim != null:
		sim.modification_processed.connect(func() -> void: last[0] = sk.get_bone_global_pose(bone).basis.get_rotation_quaternion())
	c.player.play("Idle")
	for i: int in 40:
		await _step(c, 1.0 / 60.0)
		if sim == null:
			last[0] = sk.get_bone_global_pose(bone).basis.get_rotation_quaternion()
	var ref: Quaternion = last[0]
	c.player.play(clip)
	var worst: float = 0.0
	for i: int in frames:
		c.position.z += speed / 60.0
		await _step(c, 1.0 / 60.0)
		if sim == null:
			last[0] = sk.get_bone_global_pose(bone).basis.get_rotation_quaternion()
		worst = maxf(worst, (last[0] as Quaternion).angle_to(ref))
	await _free(c)
	return worst


func test_spring_swing_walk_and_sprint() -> void:
	var out: Array[String] = []
	for case: Array in [["Walk", 1.4, SWING_WALK_MIN], ["Sprint", 5.6, SWING_SPRINT_MIN]]:
		for bone: String in ["coat_tail_bl_03", "skirt_05"]:
			var with_s: float = await _swing(case[0], case[1], true, bone)
			var without: float = await _swing(case[0], case[1], false, bone)
			out.append("%s %s: springs %.3f rad, anim only %.3f rad" % [case[0], bone, with_s, without])
			check(absf(with_s - without) > float(case[2]), "%s %s: spring swing (%.3f vs %.3f) below %.3f rad" % [case[0], bone, with_s, without, case[2]])
	for l: String in out:
		print("INFO swing " + l)


func _capsules(c: Clara) -> Array[Dictionary]:
	var sk: Skeleton3D = c.skeleton
	var out: Array[Dictionary] = []
	for col: Dictionary in _recipe().get("colliders", []):
		var bn: String = ClaraRig.skeleton_bone(sk, String(col["bone"]))
		var bi: int = sk.find_bone(bn)
		var kid: int = -1
		for k: int in sk.get_bone_children(bi):
			if not sk.get_bone_name(k).begins_with(CharacterLoader.SPRING_PREFIX) and not sk.get_bone_name(k).begins_with("coat_tail_"):
				kid = k
				break
		out.append({"a": sk.get_bone_global_pose(bi).origin, "b": sk.get_bone_global_pose(kid).origin, "r": float(col["radius"])})
	return out


func _seg_dist(p: Vector3, a: Vector3, b: Vector3) -> float:
	var ab: Vector3 = b - a
	var t: float = clampf((p - a).dot(ab) / maxf(ab.length_squared(), 1e-9), 0.0, 1.0)
	return p.distance_to(a + ab * t)


## Fraction of sampled garment vertices inside a thigh/calf capsule (shrunk by `margin`) and the deepest penetration, for one frame.
func _penetration(c: Clara, meshes: PackedStringArray, margin: float) -> Vector2:
	var caps: Array[Dictionary] = _capsules(c)
	var inside: int = 0
	var total: int = 0
	var deepest: float = 0.0
	for m: String in meshes:
		for p: Vector3 in _skinned(c, m):
			total += 1
			for cp: Dictionary in caps:
				var d: float = float(cp["r"]) - margin - _seg_dist(p, cp["a"], cp["b"])
				if d > 0.0:
					inside += 1
					deepest = maxf(deepest, d)
					break
	return Vector2(float(inside) / float(maxi(total, 1)), deepest)


func test_no_thigh_skirt_penetration() -> void:
	var c: Clara = _spawn(true)
	await tree.process_frame
	var cases: Array = [["Idle", 0.0, 0.0, 0.0], ["Walk", 1.4, 0.0, 0.0], ["Walk_Formal", 1.2, 0.0, 0.0], ["Sprint", 5.6, 0.02, 0.04]]
	var skirt_meshes: PackedStringArray = ["Skirt", "Petticoat", "Tails"]
	var worst: Array = [Vector2.ZERO]
	var sk: Skeleton3D = c.skeleton
	var sim: SpringBoneSimulator3D = c.sims["SkirtSprings"]
	for cs: Array in cases:
		c.position = Vector3.ZERO
		c.player.play(cs[0])
		var frac_max: float = 0.0
		var deep_max: float = 0.0
		var sample: Array = [false]
		sim.modification_processed.connect(func() -> void:
			if sample[0]:
				var v: Vector2 = _penetration(c, skirt_meshes, 0.0)
				worst[0] = v
				sample[0] = false)
		for i: int in 150:
			c.position.z += float(cs[1]) / 60.0
			sample[0] = (i % 10 == 9 and i > 40)
			await _step(c, 1.0 / 60.0)
			if i % 10 == 9 and i > 40:
				frac_max = maxf(frac_max, (worst[0] as Vector2).x)
				deep_max = maxf(deep_max, (worst[0] as Vector2).y)
		print("INFO penetration %s: max fraction %.4f, deepest %.4f m" % [cs[0], frac_max, deep_max])
		check(frac_max <= float(cs[2]) and deep_max <= 0.03 + float(cs[3]), "%s: %.2f%% of skirt/tail samples inside thigh/calf capsules, deepest %.3f m" % [cs[0], frac_max * 100.0, deep_max])
		for cn: Dictionary in sim.get_signal_connection_list("modification_processed"):
			sim.modification_processed.disconnect(cn["callable"])
	await _free(c)


func test_feet_on_floor() -> void:
	var c: Clara = _spawn(false)
	await tree.process_frame
	c.player.play("Idle")
	await _step(c, 0.5)
	var lo: float = 1000.0
	for p: Vector3 in _skinned(c, "Boots", 1):
		lo = minf(lo, p.y)
	print("INFO idle sole height %.4f m" % lo)
	check(absf(lo) <= FEET_TOL, "idle sole %.3f m from the floor" % lo)
	for clip: String in ["Walk", "Walk_Formal"]:
		var a: Animation = c.player.get_animation(clip)
		c.player.play(clip)
		var lows_min: float = 1000.0
		var lows_max: float = -1000.0
		for i: int in 24:
			c.player.seek(a.length * float(i) / 24.0, true)
			c.skeleton.advance(0.0)
			var m: float = 1000.0
			for p: Vector3 in _skinned(c, "Boots", 2):
				m = minf(m, p.y)
			lows_min = minf(lows_min, m)
			lows_max = maxf(lows_max, m)
		print("INFO %s lowest boot vertex per frame in [%.3f, %.3f] m" % [clip, lows_min, lows_max])
		check(lows_min >= -FEET_TOL and lows_max <= FEET_TOL + 0.01, "%s: boots leave the floor band [%.3f, %.3f]" % [clip, lows_min, lows_max])
	await _free(c)


func test_face_shape_keys() -> void:
	var c: Clara = _spawn(false)
	await tree.process_frame
	var names: PackedStringArray = FaceShapes.shape_names(c)
	for v: String in FaceShapes.VISEMES:
		check(v in names, "viseme missing: " + v)
	check(FaceShapes.VISEMES.size() == 15 and FaceShapes.EXPRESSIONS.size() == 8, "15 visemes + 8 expressions declared")
	for e: String in FaceShapes.EXPRESSIONS + FaceShapes.BLINKS:
		check(e in names, "expression missing: " + e)
	check(c.set_viseme("aa", 0.8) and c.set_expression("smile_warm", 0.5), "set_viseme / set_expression find their shapes")
	var head: MeshInstance3D = c.find_child("Head", true, false) as MeshInstance3D
	check(head != null and head.find_blend_shape_by_name("viseme_aa") >= 0, "shapes live on the separate Head mesh")
	if head != null:
		check(is_equal_approx(head.get_blend_shape_value(head.find_blend_shape_by_name("viseme_aa")), 0.8), "viseme weight stored")
		# the shapes really move vertices (aa opens the mouth by more than 5 mm, blink closes the lid by more than 2 mm)
		var base: PackedVector3Array = head.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var bs: Array = head.mesh.surface_get_blend_shape_arrays(0)
		for pair: Array in [["viseme_aa", 0.005], ["blink_l", 0.002], ["expr_shocked", 0.004], ["viseme_oh", 0.004]]:
			var idx: int = head.find_blend_shape_by_name(pair[0])
			var vs: PackedVector3Array = bs[idx][Mesh.ARRAY_VERTEX]
			var mx: float = 0.0
			for i: int in vs.size():
				mx = maxf(mx, vs[i].length() if head.mesh.blend_shape_mode == Mesh.BLEND_SHAPE_MODE_RELATIVE else (vs[i] - base[i]).length())
			check(mx > float(pair[1]), "%s moves vertices only %.4f m" % [pair[0], mx])
	await _free(c)


func test_materials_and_textures() -> void:
	var c: Clara = _spawn(false)
	await tree.process_frame
	var surfaces: int = 0
	for n: Node in c.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = n as MeshInstance3D
		for s: int in mi.mesh.get_surface_count():
			surfaces += 1
			var m: Material = mi.get_surface_override_material(s)
			check(m is ShaderMaterial, "%s surface %d has no character_soft material" % [mi.name, s])
			if m is ShaderMaterial:
				check((m as ShaderMaterial).get_shader_parameter("albedo_tex") != null, "%s albedo texture missing" % mi.name)
	check(surfaces >= 15, "expected 15+ surfaces, found %d" % surfaces)
	var body: Texture2D = load("res://assets/characters/clara/clara_body_albedo.png") as Texture2D
	var head: Texture2D = load("res://assets/characters/clara/clara_head_albedo.png") as Texture2D
	var hair: Texture2D = load("res://assets/characters/clara/clara_hair_albedo.png") as Texture2D
	check(body.get_width() == 2048 and head.get_width() == 2048 and hair.get_width() == 1024, "texture sizes 2K body, 2K head, 1K hair")
	await _free(c)


func test_sockets_follow_their_bones() -> void:
	var c: Clara = _spawn(false)
	await tree.process_frame
	c.skeleton.advance(0.0)
	await tree.process_frame
	var head: Marker3D = c.sockets.get("head_top") as Marker3D
	check(head != null and head.global_position.y > 1.45, "head socket is at the head: %s" % (head.global_position if head != null else Vector3.ZERO))
	await _free(c)
