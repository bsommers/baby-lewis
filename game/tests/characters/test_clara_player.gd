extends "res://tests/test_base.gd"
## The player scene shows Clara, facing the way she moves, and animates her from the locomotion state.


func test_player_is_clara() -> void:
	var arena: Node3D = Node3D.new()
	var floor_body: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(60, 1, 60)
	shape.shape = box
	floor_body.add_child(shape)
	floor_body.position = Vector3(0, -0.5, 0)
	arena.add_child(floor_body)
	var player: CharacterBody3D = (load("res://scenes/player.tscn") as PackedScene).instantiate() as CharacterBody3D
	arena.add_child(player)
	tree.root.add_child(arena)
	for i: int in 20:
		await tree.physics_frame
	var visual: Node3D = player.get_node("Model/Clara") as Node3D
	var clara: Node3D = visual.get("clara") as Node3D
	check(clara != null, "Clara spawned under the player")
	if clara == null:
		arena.queue_free()
		return
	check(not (player.get_node("Model/Visual") as Node3D).visible, "placeholder capsule hidden")
	var anim: AnimationTree = clara.get_node("AnimationTree") as AnimationTree
	var playback: AnimationNodeStateMachinePlayback = anim.get("parameters/playback") as AnimationNodeStateMachinePlayback
	check(playback.get_current_node() == &"locomotion", "tree starts by itself: %s" % playback.get_current_node())
	var rig: Skeleton3D = CharacterLoader.find_skeleton(clara)
	var arm: int = rig.find_bone("LeftUpperArm")
	var turned: float = rig.get_bone_pose_rotation(arm).angle_to(rig.get_bone_rest(arm).basis.get_rotation_quaternion())
	check(turned > 0.5, "idle brings the arms down from the T-pose: %.2f rad" % turned)
	player.set("input_override", Vector2(0, 1))
	for i: int in 60:
		await tree.physics_frame
	var speed: float = float(anim.get("parameters/locomotion/blend_position"))
	check(speed > 1.4, "running blends by speed: %.2f" % speed)
	var sk: Skeleton3D = CharacterLoader.find_skeleton(clara)
	var head: int = sk.find_bone("Head")
	var toes: int = sk.find_bone("LeftToes")
	var forward: float = (sk.global_transform * sk.get_bone_global_rest(toes)).origin.z - (sk.global_transform * sk.get_bone_global_rest(head)).origin.z
	check(forward < 0.0, "faces -Z, the way she runs: %.3f" % forward)
	player.set("dodge_override", true)
	for i: int in 10:
		await tree.physics_frame
		await tree.process_frame
	check(playback.get_current_node() == &"roll", "dodge plays the roll: %s" % playback.get_current_node())
	for i: int in 60:
		await tree.physics_frame
		await tree.process_frame
	check(playback.get_current_node() == &"locomotion", "back to locomotion: %s" % playback.get_current_node())
	# a standing jump goes take-off, air, landing, then back
	player.set("input_override", Vector2.ZERO)
	await _step(60)
	player.set("jump_override", true)
	var seen: Array[StringName] = await _states_for(playback, 110)
	check(seen == [&"locomotion", &"jump_start", &"jump", &"jump_land", &"locomotion"] or seen == [&"jump_start", &"jump", &"jump_land", &"locomotion"], "standing jump: %s" % [seen])
	# a running jump runs on from the touchdown without crouching
	player.set("input_override", Vector2(0, 1))
	await _step(60)
	player.set("jump_override", true)
	seen = await _states_for(playback, 80)
	check(&"jump" in seen and &"jump_land" not in seen and seen.back() == &"locomotion", "running jump: %s" % [seen])
	arena.queue_free()
	await tree.process_frame


func _step(frames: int) -> void:
	for i: int in frames:
		await tree.physics_frame
		await tree.process_frame


## The distinct tree states passed through over `frames` frames, in order.
func _states_for(playback: AnimationNodeStateMachinePlayback, frames: int) -> Array[StringName]:
	var seen: Array[StringName] = []
	for i: int in frames:
		await _step(1)
		var now: StringName = playback.get_current_node()
		if seen.is_empty() or seen.back() != now:
			seen.append(now)
	return seen
