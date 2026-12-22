extends Node3D
## Clara animation reel: renders pose x lighting-setup frames to PNG (driven by tools/chars/clara_reel.sh under Xvfb).
## User args (after --): --out=<dir> --prefix=<name> --size=WxH --setups=lamp,fog,interior --poses=idle,walk,... --settle=<frames>
## Poses use manual stepping of the AnimationPlayer + skeleton so springs, tails and skirt really move (root translated at the clip speed).

const POSES: Dictionary = {
	"idle": {"clip": "Idle", "t": 1.0, "speed": 0.0, "cam": "full"},
	"walk": {"clip": "Walk", "t": 1.6, "speed": 1.4, "cam": "full"},
	"sprint": {"clip": "Sprint", "t": 1.3, "speed": 5.6, "cam": "full"},
	"roll": {"clip": "Roll", "t": 0.45, "speed": 0.0, "cam": "full"},
	"punch": {"clip": "Punch_Cross", "t": 0.30, "speed": 0.0, "cam": "full"},
	"skirt_test": {"clip": "Idle", "t": 1.0, "speed": 0.0, "cam": "side", "override": "highstep"},
	"face": {"clip": "Idle", "t": 1.0, "speed": 0.0, "cam": "face"},
	"feet": {"clip": "Idle", "t": 1.0, "speed": 0.0, "cam": "feet"},
	"back": {"clip": "Idle", "t": 1.0, "speed": 0.0, "cam": "back"},
	"cape": {"clip": "Idle", "t": 1.0, "speed": 0.0, "cam": "upper"},
}

var _args: Dictionary = {}
var _clara: Node3D
var _player: AnimationPlayer
var _skel: Skeleton3D
var _cam: Camera3D
var _env: WorldEnvironment
var _lights: Node3D
var _floor: MeshInstance3D


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--") and "=" in a:
			var kv: PackedStringArray = a.substr(2).split("=", true, 1)
			_args[kv[0]] = kv[1]
	_run.call_deferred()


func _fail(msg: String) -> void:
	push_error("clara_reel: " + msg)
	get_tree().quit(1)


func _run() -> void:
	var out: String = String(_args.get("out", "/tmp/clara-reel"))
	DirAccess.make_dir_recursive_absolute(out)
	var prefix: String = String(_args.get("prefix", "clara"))
	var size: PackedStringArray = String(_args.get("size", "640x960")).split("x")
	get_window().size = Vector2i(int(size[0]), int(size[1]))
	get_viewport().size = Vector2i(int(size[0]), int(size[1]))
	get_viewport().use_debanding = true
	var setups: PackedStringArray = String(_args.get("setups", "lamp,fog,interior")).split(",")
	var poses: PackedStringArray = String(_args.get("poses", "idle,walk,sprint,roll,punch,skirt_test,face")).split(",")
	var settle: int = int(_args.get("settle", "6"))
	_build_stage()
	for setup: String in setups:
		_apply_setup(setup)
		for pose: String in poses:
			await _render_pose(pose, setup, out, prefix, settle)
	if _args.has("faces"):
		await _render_faces(out, prefix)
	print("REEL_DONE")
	get_tree().quit(0)


func _build_stage() -> void:
	_env = WorldEnvironment.new()
	_env.environment = Environment.new()
	add_child(_env)
	_lights = Node3D.new()
	add_child(_lights)
	_floor = MeshInstance3D.new()
	var pl: PlaneMesh = PlaneMesh.new()
	pl.size = Vector2(40, 40)
	_floor.mesh = pl
	var fm: StandardMaterial3D = StandardMaterial3D.new()
	fm.albedo_color = Color(0.11, 0.105, 0.10)
	fm.roughness = 0.38
	fm.metallic_specular = 0.6
	var nt: NoiseTexture2D = NoiseTexture2D.new()
	var fn: FastNoiseLite = FastNoiseLite.new()
	fn.frequency = 0.04
	fn.noise_type = FastNoiseLite.TYPE_CELLULAR
	fn.cellular_return_type = FastNoiseLite.RETURN_CELL_VALUE
	fn.seed = 7
	nt.noise = fn
	nt.as_normal_map = true
	nt.bump_strength = 6.0
	nt.width = 1024
	nt.height = 1024
	nt.seamless = true
	fm.normal_enabled = true
	fm.normal_texture = nt
	fm.normal_scale = 0.8
	fm.uv1_scale = Vector3(14, 14, 1)
	_floor.material_override = fm
	add_child(_floor)
	_add_clara()
	_cam = Camera3D.new()
	_cam.current = true
	add_child(_cam)


func _add_clara() -> void:
	_clara = ClaraMeshy.spawn(false, true, String(_args.get("springs", "1")) != "0")
	add_child(_clara)
	_player = _clara.get_node("AnimationPlayer") as AnimationPlayer
	_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	_skel = CharacterLoader.find_skeleton(_clara)


func _clear_lights() -> void:
	for c: Node in _lights.get_children():
		c.queue_free()
		_lights.remove_child(c)


func _omni(pos: Vector3, col: Color, energy: float, rng: float, vol: float = 1.0) -> OmniLight3D:
	var o: OmniLight3D = OmniLight3D.new()
	o.position = pos
	o.light_color = col
	o.light_energy = energy
	o.omni_range = rng
	o.shadow_enabled = true
	o.light_volumetric_fog_energy = vol
	_lights.add_child(o)
	return o


func _apply_setup(setup: String) -> void:
	_clear_lights()
	var e: Environment = _env.environment
	e.background_mode = Environment.BG_COLOR
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.glow_enabled = true
	e.glow_intensity = 0.35
	e.glow_bloom = 0.0
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.volumetric_fog_enabled = false
	e.fog_enabled = false
	match setup:
		"lamp":
			e.background_color = Color(0.05, 0.075, 0.09)
			e.ambient_light_color = Color(0.20, 0.28, 0.32)
			e.ambient_light_energy = 0.55
			e.fog_enabled = true
			e.fog_light_color = Color(0.10, 0.15, 0.17)
			e.fog_density = 0.06
			e.fog_aerial_perspective = 0.5
			_omni(Vector3(-1.1, 2.7, -1.2), Color(1.0, 0.62, 0.30), 55.0, 9.0, 0.6)   # lamp behind-left (rim) high
			_lamp_prop(Vector3(-1.1, 0.0, -1.2))
			_omni(Vector3(1.8, 1.1, 2.6), Color(0.55, 0.75, 0.85), 3.0, 7.0, 0.1)    # cool fill from the front right
			_floor.visible = true
		"fog":
			e.background_color = Color(0.20, 0.25, 0.26)
			e.ambient_light_color = Color(0.46, 0.54, 0.56)
			e.ambient_light_energy = 0.9
			e.fog_enabled = true
			e.fog_light_color = Color(0.24, 0.30, 0.31)
			e.fog_density = 0.09
			var d: DirectionalLight3D = DirectionalLight3D.new()
			d.rotation_degrees = Vector3(-52, 30, 0)
			d.light_color = Color(0.85, 0.9, 0.9)
			d.light_energy = 0.7
			d.shadow_enabled = true
			_lights.add_child(d)
			_floor.visible = true
		"interior":
			e.background_color = Color(0.07, 0.045, 0.03)
			e.ambient_light_color = Color(0.32, 0.22, 0.15)
			e.ambient_light_energy = 0.5
			_omni(Vector3(1.6, 2.1, 1.8), Color(1.0, 0.72, 0.42), 5.0, 10.0, 0.0)
			_omni(Vector3(-2.0, 1.4, 1.5), Color(0.9, 0.55, 0.3), 0.8, 8.0, 0.0)
			_omni(Vector3(0.0, 2.2, -2.2), Color(1.0, 0.75, 0.5), 1.8, 8.0, 0.0)
			_floor.visible = true


func _lamp_prop(pos: Vector3) -> void:
	var post: MeshInstance3D = MeshInstance3D.new()
	var cm: CylinderMesh = CylinderMesh.new()
	cm.top_radius = 0.035
	cm.bottom_radius = 0.06
	cm.height = 2.6
	post.mesh = cm
	post.position = pos + Vector3(0, 1.3, 0)
	var pm: StandardMaterial3D = StandardMaterial3D.new()
	pm.albedo_color = Color(0.03, 0.035, 0.035)
	pm.roughness = 0.5
	post.material_override = pm
	_lights.add_child(post)
	var lan: MeshInstance3D = MeshInstance3D.new()
	var sm: SphereMesh = SphereMesh.new()
	sm.radius = 0.11
	sm.height = 0.3
	lan.mesh = sm
	lan.position = pos + Vector3(0, 2.7, 0)
	var lm: StandardMaterial3D = StandardMaterial3D.new()
	lm.albedo_color = Color(1.0, 0.75, 0.4)
	lm.emission_enabled = true
	lm.emission = Color(1.0, 0.7, 0.35)
	lm.emission_energy_multiplier = 6.0
	lan.material_override = lm
	_lights.add_child(lan)
	var halo: MeshInstance3D = MeshInstance3D.new()
	var q: QuadMesh = QuadMesh.new()
	q.size = Vector2(2.4, 2.4)
	halo.mesh = q
	halo.position = pos + Vector3(0, 2.7, 0.2)
	var gt: GradientTexture2D = GradientTexture2D.new()
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	var gr: Gradient = Gradient.new()
	gr.set_color(0, Color(1.0, 0.7, 0.35, 0.75))
	gr.set_color(1, Color(1.0, 0.6, 0.25, 0.0))
	gr.add_point(0.25, Color(1.0, 0.65, 0.3, 0.25))
	gt.gradient = gr
	gt.width = 256
	gt.height = 256
	var hm: StandardMaterial3D = StandardMaterial3D.new()
	hm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	hm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	hm.albedo_texture = gt
	hm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	hm.no_depth_test = false
	halo.material_override = hm
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lights.add_child(halo)


func _cam_for(kind: String, root_pos: Vector3) -> void:
	var p: Vector3 = root_pos
	match kind:
		"full":
			_cam.fov = 30.0
			_cam.position = p + Vector3(1.6, 1.15, 3.7)
			_cam.look_at(p + Vector3(0, 0.88, 0))
		"side":
			_cam.fov = 30.0
			_cam.position = p + Vector3(4.0, 0.9, 1.3)
			_cam.look_at(p + Vector3(0, 0.78, 0))
		"feet":
			_cam.fov = 28.0
			_cam.position = p + Vector3(1.2, 0.5, 1.8)
			_cam.look_at(p + Vector3(0, 0.25, 0))
		"back":
			_cam.fov = 30.0
			_cam.position = p + Vector3(-1.2, 1.15, -3.7)
			_cam.look_at(p + Vector3(0, 0.88, 0))
		"upper":
			_cam.fov = 26.0
			_cam.position = p + Vector3(1.3, 1.5, 2.2)
			_cam.look_at(p + Vector3(0, 1.2, 0))
		"face":
			_cam.fov = 22.0
			_cam.position = p + Vector3(0.55, 1.62, 1.55)
			_cam.look_at(p + Vector3(-0.0, 1.55, 0))


func _highstep(sk: Skeleton3D) -> void:
	## skirt clip test: left thigh up ~85 degrees, knee bent, right leg planted -- the worst case for thigh vs skirt/tail
	var li: int = sk.find_bone("LeftUpperLeg")
	var lk: int = sk.find_bone("LeftLowerLeg")
	var rest: Quaternion = sk.get_bone_rest(li).basis.get_rotation_quaternion()
	sk.set_bone_pose_rotation(li, rest * Quaternion(Vector3.RIGHT, deg_to_rad(85.0)))
	var rk: Quaternion = sk.get_bone_rest(lk).basis.get_rotation_quaternion()
	sk.set_bone_pose_rotation(lk, rk * Quaternion(Vector3.RIGHT, deg_to_rad(75.0)))


func _render_pose(pose: String, setup: String, out: String, prefix: String, settle: int) -> void:
	var cfg: Dictionary = POSES[pose]
	var ap: AnimationPlayer = _player
	var sk: Skeleton3D = _skel
	var clip: String = cfg["clip"]
	_clara.position = Vector3.ZERO
	ap.play(clip)
	ap.seek(0.0, true)
	var dt: float = 1.0 / 60.0
	var steps: int = int(float(cfg["t"]) / dt)
	var spd: float = float(cfg["speed"])
	for i: int in steps:
		ap.advance(dt)
		if cfg.get("override", "") == "highstep" and i > steps - 40:
			_highstep(sk)
		sk.advance(dt)
		_clara.position.z += spd * dt
		await get_tree().process_frame
	if cfg.get("override", "") == "highstep":
		for i: int in 30:
			ap.advance(dt)
			_highstep(sk)
			sk.advance(dt)
			await get_tree().process_frame
	for i: int in settle:
		await get_tree().process_frame
	_cam_for(String(cfg["cam"]), _clara.position)
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	var path: String = "%s/%s-%s-%s.png" % [out, prefix, setup, pose]
	img.save_png(path)
	print("SHOT ", path)


func _render_faces(out: String, prefix: String) -> void:
	_apply_setup("interior")
	var combos: Array = [["", 0.0, "", 0.0], ["viseme_aa", 1.0, "", 0.0], ["viseme_oh", 1.0, "", 0.0], ["", 0.0, "expr_smile_warm", 1.0],
		["", 0.0, "expr_shocked", 1.0], ["", 0.0, "expr_sceptical", 1.0], ["", 0.0, "expr_angry", 1.0], ["", 0.0, "blink_l", 1.0]]
	var ap: AnimationPlayer = _player
	_clara.position = Vector3.ZERO
	ap.play("Idle")
	ap.advance(1.0)
	_skel.advance(1.0)
	var i: int = 0
	for c: Array in combos:
		FaceShapes.clear_visemes(_clara)
		for s: String in FaceShapes.EXPRESSIONS + FaceShapes.BLINKS:
			FaceShapes.set_shape(_clara, s, 0.0)
		if c[0] != "":
			FaceShapes.set_shape(_clara, c[0], c[1])
		if c[2] != "":
			FaceShapes.set_shape(_clara, c[2], c[3])
		_cam_for("face", Vector3.ZERO)
		_cam.position = Vector3(0.0, 1.57, 1.0)
		_cam.fov = 18.0
		_cam.look_at(Vector3(0, 1.55, 0))
		for k: int in 4:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s-face-%d.png" % [out, prefix, i])
		i += 1
