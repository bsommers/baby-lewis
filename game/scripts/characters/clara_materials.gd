class_name ClaraMaterials
extends RefCounted
## Builds the character_soft ShaderMaterials for Clara from the baked textures in res://assets/characters/clara/.
## Body atlas (2K, all garments + hands), head (2K), hair (1K, Kajiya-Kay), eyes (catchlight mask).
## GLB materials only carry names; this swaps them per mesh. Wear (soot, damp, elbows, hem mud) is baked into the maps.

const SHADER: Shader = preload("res://vfx/shaders/victorian/character_soft.gdshader")
const DIR: String = "res://assets/characters/clara/"


static func _tex(n: String) -> Texture2D:
	return load(DIR + n) as Texture2D


static func _base(albedo: String, rough: String, normal: String = "") -> ShaderMaterial:
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("albedo_tex", _tex(albedo))
	m.set_shader_parameter("roughness_tex", _tex(rough))
	m.set_shader_parameter("roughness", 1.0)
	if normal != "":
		m.set_shader_parameter("normal_tex", _tex(normal))
		m.set_shader_parameter("use_normal_map", true)
	return m


static func body_material() -> ShaderMaterial:
	var m: ShaderMaterial = _base("clara_body_albedo.png", "clara_body_rough.png", "clara_body_normal.png")
	m.set_shader_parameter("normal_strength", 0.8)
	m.set_shader_parameter("skin_amount", 1.0)
	m.set_shader_parameter("skin_mask_tex", _tex("clara_body_skinmask.png"))
	m.set_shader_parameter("specular", 0.3)
	m.set_shader_parameter("rim_intensity", 0.16)
	m.set_shader_parameter("rim_power", 3.0)
	return m


static func head_material() -> ShaderMaterial:
	var m: ShaderMaterial = _base("clara_head_albedo.png", "clara_head_rough.png", "clara_head_normal.png")
	m.set_shader_parameter("normal_strength", 0.6)
	m.set_shader_parameter("skin_amount", 1.0)
	m.set_shader_parameter("skin_ramp_blend", 0.3)
	m.set_shader_parameter("specular", 0.35)
	m.set_shader_parameter("rim_intensity", 0.18)
	return m


static func hair_material() -> ShaderMaterial:
	var m: ShaderMaterial = load("res://vfx/materials/victorian/clara_hair.tres").duplicate() as ShaderMaterial
	m.set_shader_parameter("albedo_tex", _tex("clara_hair_albedo.png"))
	m.set_shader_parameter("hair_shift_tex", _tex("clara_hair_shift.png"))
	m.set_shader_parameter("albedo_color", Color(1, 1, 1, 1))
	m.set_shader_parameter("roughness", 0.55)
	m.set_shader_parameter("hair_spec_strength", 0.5)
	m.set_shader_parameter("rim_intensity", 0.2)
	return m


static func eye_material() -> ShaderMaterial:
	var m: ShaderMaterial = _base("clara_eye_albedo.png", "clara_eye_catch.png")
	m.set_shader_parameter("roughness", 0.12)
	m.set_shader_parameter("catchlight_mask", _tex("clara_eye_catch.png"))
	m.set_shader_parameter("catchlight_uniform", 0.0)
	m.set_shader_parameter("catchlight", 0.9)
	m.set_shader_parameter("specular", 0.6)
	m.set_shader_parameter("rim_intensity", 0.0)
	return m


static func mouth_material() -> ShaderMaterial:
	var m: ShaderMaterial = _base("clara_head_albedo.png", "clara_head_rough.png")
	m.set_shader_parameter("roughness", 0.4)
	return m


## Replaces the materials of every mesh under `root` by name. Returns the number of surfaces set.
static func apply(root: Node) -> int:
	var body: ShaderMaterial = body_material()
	var head: ShaderMaterial = head_material()
	var hair: ShaderMaterial = hair_material()
	var eye: ShaderMaterial = eye_material()
	var mouth: ShaderMaterial = mouth_material()
	var n: int = 0
	for node: Node in root.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi.mesh == null:
			continue
		var nm: String = String(mi.name)
		for s: int in mi.mesh.get_surface_count():
			var mat: Material = body
			if nm.begins_with("Head"):
				mat = head if s == 0 else mouth
			elif nm.begins_with("Hair"):
				mat = hair
			elif nm.begins_with("Eyes"):
				mat = eye
			mi.set_surface_override_material(s, mat)
			n += 1
		if nm.begins_with("Hair") or nm.begins_with("Tails") or nm.begins_with("Bonnet") or nm.begins_with("Ribbons"):
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return n
