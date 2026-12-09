extends "res://scripts/characters/clara_reel.gd"
## Review render of a Meshy-rigged GLB under the Clara reel lighting setups.
## User args (after --): --src=<dir with clara_meshy_*.glb> --out=<dir> --size=WxH --setups=lamp,fog,interior

const SHOTS: Array = [
	["idle", "", 0.0, "full"], ["walk", "walk", 0.3, "full"], ["run", "run", 0.2, "full"],
	["side", "walk", 0.3, "side"], ["back", "", 0.0, "back"], ["face", "", 0.0, "face"], ["upper", "", 0.0, "upper"]]


func _load_glb(path: String) -> Node:
	var doc: GLTFDocument = GLTFDocument.new()
	var state: GLTFState = GLTFState.new()
	if doc.append_from_file(path, state) != OK:
		return null
	return doc.generate_scene(state)


func _run() -> void:
	var src: String = String(_args.get("src", ""))
	var out: String = String(_args.get("out", "user://meshy-review"))
	DirAccess.make_dir_recursive_absolute(out)
	var size: PackedStringArray = String(_args.get("size", "640x960")).split("x")
	get_window().size = Vector2i(int(size[0]), int(size[1]))
	get_viewport().use_debanding = true
	_build_stage()
	var model: Node = _load_glb(src + "/clara_meshy_rigged.glb")
	if model == null:
		_fail("cannot load rigged glb from " + src)
		return
	add_child(model)
	var player: AnimationPlayer = AnimationPlayer.new()
	model.add_child(player)
	var lib: AnimationLibrary = AnimationLibrary.new()
	for clip: String in ["walk", "run"]:
		var donor: Node = _load_glb("%s/clara_meshy_%s_armature.glb" % [src, clip])
		if donor == null:
			_fail("cannot load clip " + clip)
			return
		var aps: Array[Node] = donor.find_children("*", "AnimationPlayer", true, false)
		var source: AnimationPlayer = aps[0] as AnimationPlayer
		lib.add_animation(clip, source.get_animation(source.get_animation_list()[0]))
		donor.free()
	player.add_animation_library("", lib)
	var skel: Skeleton3D = model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	for setup: String in String(_args.get("setups", "lamp,fog,interior")).split(","):
		_apply_setup(setup)
		for shot: Array in SHOTS:
			player.stop()
			skel.reset_bone_poses()
			if shot[1] != "":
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
