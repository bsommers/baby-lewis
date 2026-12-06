extends Node3D
## P1a test scene: the procedural crowd man walks (retargeted CC0 Walk clip) across a floor while the coat hem
## springs react. Keys: 1 idle, 2 walk, 3 formal walk, Space toggles forward motion. Headless-safe (no input needed).
## User args (after `--`): --clip=<Idle|Walk|Walk_Formal> --speed=<m/s>

const GLB: String = "res://assets/characters/crowd_man_01.glb"

var _root: Node3D
var _ap: AnimationPlayer
var _speed: float = 1.3
var _moving: bool = true


func _ready() -> void:
	var clip: String = "Walk"
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--clip="):
			clip = a.get_slice("=", 1)
		elif a.begins_with("--speed="):
			_speed = a.get_slice("=", 1).to_float()
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.16, 0.18, 0.22)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.5, 0.52, 0.6)
	var we: WorldEnvironment = WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -35, 0)
	sun.shadow_enabled = true
	add_child(sun)
	var floor_mesh: MeshInstance3D = MeshInstance3D.new()
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(40, 40)
	floor_mesh.mesh = plane
	var fm: StandardMaterial3D = StandardMaterial3D.new()
	fm.albedo_color = Color(0.3, 0.3, 0.32)
	floor_mesh.material_override = fm
	add_child(floor_mesh)
	_root = CharacterLoader.spawn(GLB)
	if _root == null:
		push_error("char_test: could not spawn " + GLB)
		return
	add_child(_root)
	_ap = _root.get_node("AnimationPlayer") as AnimationPlayer
	_ap.play(clip)
	var cam: Camera3D = Camera3D.new()
	cam.name = "Cam"
	add_child(cam)
	cam.position = Vector3(3.2, 1.2, 0.0)
	cam.fov = 40.0
	cam.look_at(Vector3(0, 0.95, 0))
	cam.current = true


func _process(delta: float) -> void:
	if _root == null:
		return
	if _moving and _ap.current_animation != "Idle":
		_root.position.z += _speed * delta
		if _root.position.z > 3.0:
			_root.position.z = -3.0
	var cam: Camera3D = get_node("Cam")
	cam.position.z = _root.position.z
	cam.look_at(Vector3(0, 0.95, _root.position.z))


func _unhandled_key_input(event: InputEvent) -> void:
	var k: InputEventKey = event as InputEventKey
	if k == null or not k.pressed:
		return
	match k.keycode:
		KEY_1: _ap.play("Idle")
		KEY_2: _ap.play("Walk")
		KEY_3: _ap.play("Walk_Formal")
		KEY_SPACE: _moving = not _moving
