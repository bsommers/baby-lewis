extends "res://scripts/characters/clara_reel.gd"
## Review render of the Meshy Clara playing the shared game clips under the Clara reel lighting setups.
## User args (after --): --out=<dir> --size=WxH --setups=lamp,fog,interior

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
	var model: Node3D = ClaraMeshy.spawn(false)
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
			for i: int in 8:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var path: String = "%s/meshy-%s-%s.png" % [out, setup, shot[0]]
			get_viewport().get_texture().get_image().save_png(path)
			print("SHOT ", path)
	print("REEL_DONE")
	get_tree().quit(0)


## No procedural Clara here: build only the environment, lights, floor and camera.
func _build_stage() -> void:
	super()
	_clara.queue_free()
