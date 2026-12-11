extends "res://scripts/characters/clara_reel.gd"
## Review render of the Meshy Clara playing the shared game clips under the Clara reel lighting setups.
## User args (after --): --out=<dir> --springs=0|1 --size=WxH --setups=lamp,fog,interior

## name, game clip ("" = rest pose), time, camera
const SHOTS: Array = [
	["idle", "Idle", 1.0, "full"], ["walk", "Walk", 0.35, "full"], ["jog", "Jog", 0.3, "full"],
	["sprint", "Sprint", 0.3, "full"], ["roll", "Roll", 0.45, "full"], ["punch", "Punch_Cross", 0.3, "full"],
	["crouch", "Crouch_Idle", 0.5, "full"], ["talk", "Talk", 1.0, "upper"], ["side", "Walk", 0.35, "side"],
	["back", "Idle", 1.0, "back"], ["face", "Idle", 1.0, "face"]]


func _run() -> void:
	var out: String = String(_args.get("out", "user://meshy-review"))
	DirAccess.make_dir_recursive_absolute(out)
	var size: PackedStringArray = String(_args.get("size", "640x960")).split("x")
	get_window().size = Vector2i(int(size[0]), int(size[1]))
	get_viewport().use_debanding = true
	_build_stage()
	var model: Node3D = ClaraMeshy.spawn(false, false, String(_args.get("springs", "1")) != "0", false)
	if model == null:
		_fail("cannot spawn " + ClaraMeshy.MODEL)
		return
	add_child(model)
	var player: AnimationPlayer = model.get_node("AnimationPlayer") as AnimationPlayer
	var skel: Skeleton3D = CharacterLoader.find_skeleton(model)
	for setup: String in String(_args.get("setups", "lamp,fog,interior")).split(","):
		_apply_setup(setup)
		for shot: Array in SHOTS:
			player.stop()
			skel.reset_bone_poses()
			player.play(shot[1])
			player.seek(shot[2], true)
			player.pause()
			_cam_for(shot[3], Vector3.ZERO)
			# posing is a jump cut: restart the springs from the new pose and let them settle
			for sim: Node in skel.find_children("*", "SpringBoneSimulator3D", false, false):
				await get_tree().process_frame
				(sim as SpringBoneSimulator3D).reset()
			for i: int in 90:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var path: String = "%s/meshy-%s-%s.png" % [out, setup, shot[0]]
			get_viewport().get_texture().get_image().save_png(path)
			print("SHOT ", path)
	if _args.has("faces"):
		_apply_setup("fog")
		player.play("Idle")
		player.seek(1.0, true)
		player.pause()
		skel.advance(0.0)
		await get_tree().process_frame
		var face: Vector3 = (skel.global_transform * skel.get_bone_global_pose(skel.find_bone("Head"))).origin + Vector3(0, 0.07, 0.08)
		_cam.position = face + Vector3(0, 0, 0.62)
		_cam.fov = 18.0
		_cam.look_at(face)
		for shape: String in [""] + Array(FaceShapes.VISEMES + FaceShapes.EXPRESSIONS + FaceShapes.BLINKS):
			for other: String in FaceShapes.VISEMES + FaceShapes.EXPRESSIONS + FaceShapes.BLINKS:
				FaceShapes.set_shape(model, other, 1.0 if other == shape else 0.0)
			for i: int in 6:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/face-%s.png" % [out, shape if shape != "" else "0_neutral"])
	print("REEL_DONE")
	get_tree().quit(0)


## No procedural Clara here: build only the environment, lights, floor and camera.
func _build_stage() -> void:
	super()
	_clara.queue_free()
