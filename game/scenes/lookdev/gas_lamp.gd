extends Node3D
## Reusable Victorian gas lamp (spec/04): OmniLight3D at 2000 K (#FFB45A), range 8 m, volumetric fog
## energy 2.5, slow noise flicker (+-4 %). Joins group "gas_lamp"; LookManager.apply_shadow_budget()
## switches shadows on for only the N nearest lamps. Values come from the look preset's `gas_lamp` block
## when `use_look_preset` is on.

const GROUP: StringName = &"gas_lamp"

@export var use_look_preset: bool = true
@export var energy: float = 1.2
@export var light_range: float = 8.0
@export var fog_energy: float = 2.5
@export var flicker: float = 0.04
@export var flicker_speed: float = 1.6
@export var lit: bool = true
## Use the Meshy lantern (res://assets/props/hero/lamp_head.glb) in place of the code-built glass, cap and struts.
@export var hero_head: bool = true
## How far below the Head node the Meshy lantern's base sits (its glass then centres on the light).
const HERO_DROP: float = 0.3

@onready var light: OmniLight3D = $Light
@onready var glass: MeshInstance3D = get_node_or_null("Head/Glass")

var _noise: FastNoiseLite = FastNoiseLite.new()
var _t: float = 0.0


func _ready() -> void:
	add_to_group(GROUP)
	if use_look_preset:
		var lm: Node = get_node_or_null("/root/LookManager")
		if lm != null:
			var gl: Dictionary = (lm.get("preset") as Dictionary).get("gas_lamp", {})
			energy = float(gl.get("energy", energy))
			var r: Variant = gl.get("range", light_range)
			light_range = float(r) if typeof(r) != TYPE_ARRAY else float((r as Array)[(r as Array).size() / 2])
			fog_energy = float(gl.get("volumetric_fog_energy", fog_energy))
			flicker = float(gl.get("flicker", flicker))
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.frequency = 1.0
	_noise.seed = int(hash(get_path())) & 0x7fffffff if is_inside_tree() else 0
	_t = float(_noise.seed % 1000)
	light.light_temperature = 2000.0
	light.light_color = Color("#FFB45A")
	light.omni_range = light_range
	light.light_volumetric_fog_energy = fog_energy
	light.omni_shadow_mode = OmniLight3D.SHADOW_CUBE
	light.shadow_blur = 1.5
	light.visible = lit
	if not lit and glass != null:
		var cold: StandardMaterial3D = StandardMaterial3D.new()
		cold.albedo_color = Color(0.10, 0.12, 0.13)
		cold.roughness = 0.15
		glass.material_override = cold
	if hero_head:
		_use_hero_head()
	set_cast_shadow(false)
	_update(0.0)


func _use_hero_head() -> void:
	var head: Node3D = get_node_or_null("Head") as Node3D
	if head == null:
		return
	var model: Node3D = HeroProp.spawn(head, "lamp_head", Vector3(0, -HERO_DROP, 0))
	if model == null:
		return
	for c: Node in head.get_children():
		if c != model and c is MeshInstance3D:
			(c as MeshInstance3D).visible = false
	HeroProp.glow(model, Color("#FFB45A"), 1.6 if lit else 0.0)


func _process(delta: float) -> void:
	_update(delta)


func _update(delta: float) -> void:
	_t += delta * flicker_speed
	var n: float = _noise.get_noise_1d(_t)  # -1..1
	var k: float = 1.0 + clampf(n, -1.0, 1.0) * flicker
	light.light_energy = energy * k if lit else 0.0


## Current flicker factor relative to the base energy (tests: stays within 1 +- flicker).
func flicker_factor() -> float:
	return light.light_energy / energy if energy > 0.0 else 1.0


func set_cast_shadow(on: bool) -> void:
	light.shadow_enabled = on and lit


func is_casting_shadow() -> bool:
	return light.shadow_enabled
