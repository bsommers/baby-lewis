extends Node
## LookManager — applies `look/v1` presets (data/look/*.json) to the active WorldEnvironment,
## CameraAttributes and post stack (ARCHITECTURE.md section 3.7, spec/04). Owner: W1-F (look-dev).
## Order: LookManager sets the art values, then Settings.apply_to_environment() may switch effects
## off for lower quality presets; an effect is on only when the look AND the quality preset allow it.
##
## Wetness: shaders declare `uniform float wetness`. LookManager pushes it to every ShaderMaterial on
## nodes in group WET_GROUP (fallback) and, when a `wetness` global shader parameter exists
## (project.godot [shader_globals]), to that too.
## Gas lamps: nodes in group LAMP_GROUP; apply_shadow_budget() lets only the N nearest cast shadows.

const LOOK_DIR: String = "res://data/look"
const DEFAULT_PRESET: String = "victorian-gaslight"
const WET_GROUP: StringName = &"look_wet"
const LAMP_GROUP: StringName = &"gas_lamp"
const POST_SHADER: String = "res://vfx/shaders/victorian/post_soft_bloom.gdshader"

const GLOW_BLEND: Dictionary = {
	"additive": Environment.GLOW_BLEND_MODE_ADDITIVE, "screen": Environment.GLOW_BLEND_MODE_SCREEN,
	"softlight": Environment.GLOW_BLEND_MODE_SOFTLIGHT, "replace": Environment.GLOW_BLEND_MODE_REPLACE,
	"mix": Environment.GLOW_BLEND_MODE_MIX,
}
const TONEMAP: Dictionary = {
	"linear": Environment.TONE_MAPPER_LINEAR, "reinhard": Environment.TONE_MAPPER_REINHARDT,
	"filmic": Environment.TONE_MAPPER_FILMIC, "aces": Environment.TONE_MAPPER_ACES,
	"agx": Environment.TONE_MAPPER_AGX,
}

var preset_id: String = ""
var preset: Dictionary = {}
var district_id: String = ""
## Global wetness 0..1 (spec/04 wetness system).
var wetness: float = 0.0
## Last targets of apply_to(), reused by set_district().
var _env: Environment = null
var _attrs: CameraAttributes = null
var _respect_quality: bool = true
var _lut_cache: Dictionary = {}


func load_preset(id: String) -> bool:
	var path: String = "%s/%s.json" % [LOOK_DIR, id]
	if not FileAccess.file_exists(path):
		push_warning("LookManager: %s not found" % path)
		return false
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(parsed) != TYPE_DICTIONARY or parsed.get("schema", "") != "look/v1":
		push_warning("LookManager: %s is not look/v1" % path)
		return false
	preset_id = id
	preset = parsed
	district_id = ""
	if preset.has("wetness"):
		set_wetness(float(preset["wetness"]))
	return true


## Applies the loaded preset (plus the current district override) to `env` and `attrs`.
## `respect_quality` = false skips the Settings quality gate (tests, look-dev comparisons).
func apply_to(env: Environment, attrs: CameraAttributes = null, respect_quality: bool = true) -> void:
	if env == null:
		push_warning("LookManager.apply_to: null Environment")
		return
	if preset.is_empty() and not load_preset(DEFAULT_PRESET):
		return
	_env = env
	_attrs = attrs
	_respect_quality = respect_quality
	var look: Dictionary = effective_look()
	apply_look(env, look)
	if attrs != null:
		apply_camera(attrs, look)
	if respect_quality:
		_apply_quality_gate(env)
	Events.look_applied.emit(preset_id)


## Per-district override (e.g. fog density 0.035 Soho / 0.05 river). Re-applies to the last env.
func set_district(id: String) -> void:
	district_id = id
	var over: Dictionary = preset.get("districts", {}).get(id, {})
	if over.has("wetness"):
		set_wetness(float(over["wetness"]))
	elif preset.has("wetness"):
		set_wetness(float(preset["wetness"]))
	if _env != null:
		apply_to(_env, _attrs, _respect_quality)


func set_wetness(v: float) -> void:
	wetness = clampf(v, 0.0, 1.0)
	if ProjectSettings.has_setting("shader_globals/wetness"):  # get_list() is editor-only
		RenderingServer.global_shader_parameter_set(&"wetness", wetness)
	if not is_inside_tree():
		return
	for n: Node in get_tree().get_nodes_in_group(WET_GROUP):
		apply_wetness_to_node(n, wetness)


## Sets `wetness` on every ShaderMaterial of `n` (material_override and surface overrides).
static func apply_wetness_to_node(n: Node, v: float) -> void:
	var mats: Array[Material] = []
	if n is GeometryInstance3D:
		mats.append((n as GeometryInstance3D).material_override)
	if n is MeshInstance3D:
		var mi: MeshInstance3D = n
		for i: int in mi.get_surface_override_material_count():
			mats.append(mi.get_surface_override_material(i))
	for m: Material in mats:
		# Setting an undeclared uniform is harmless; Shader.get_shader_uniform_list() is editor-only.
		if m is ShaderMaterial:
			(m as ShaderMaterial).set_shader_parameter(&"wetness", v)


## The preset with the current district override deep-merged in.
func effective_look() -> Dictionary:
	var look: Dictionary = preset.duplicate(true)
	var over: Dictionary = preset.get("districts", {}).get(district_id, {})
	for k: String in over:
		if typeof(over[k]) == TYPE_DICTIONARY and typeof(look.get(k)) == TYPE_DICTIONARY:
			(look[k] as Dictionary).merge(over[k], true)
		else:
			look[k] = over[k]
	return look


## Shadow budget: only the `budget` lamps nearest to `origin` cast shadows (budget < 0: from preset).
## Lamps are nodes in LAMP_GROUP exposing `set_cast_shadow(bool)`, or Light3D nodes. Returns the count lit.
func apply_shadow_budget(origin: Vector3, budget: int = -1, lamps: Array = []) -> int:
	if budget < 0:
		budget = shadow_budget()
	if lamps.is_empty() and is_inside_tree():
		lamps = get_tree().get_nodes_in_group(LAMP_GROUP)
	var sorted: Array = lamps.filter(func(l: Variant) -> bool: return l is Node3D and is_instance_valid(l))
	sorted.sort_custom(func(a: Node3D, b: Node3D) -> bool:
		return a.global_position.distance_squared_to(origin) < b.global_position.distance_squared_to(origin))
	var on: int = 0
	for i: int in sorted.size():
		var cast: bool = i < budget
		var l: Node3D = sorted[i]
		if l.has_method("set_cast_shadow"):
			l.call("set_cast_shadow", cast)
		elif l is Light3D:
			(l as Light3D).shadow_enabled = cast
		if cast:
			on += 1
	return on


## Shadowed-lamp budget from the preset (gas_lamp.shadow_budget), capped by quality (Low = 4).
func shadow_budget() -> int:
	var n: int = int(preset.get("gas_lamp", {}).get("shadow_budget", 12))
	var settings: Node = get_node_or_null("/root/Settings")
	if settings != null and settings.has_method("preset"):
		var p: Dictionary = settings.call("preset")
		if p.has("lamp_shadows"):
			n = mini(n, int(p["lamp_shadows"]))
		elif not bool(p.get("fog", true)):
			n = mini(n, 4)
	return n


## A CanvasLayer with the custom post pass (vignette, grain, chromatic softness) configured from `post`.
func make_post_layer(layer: int = 90) -> CanvasLayer:
	var cl: CanvasLayer = CanvasLayer.new()
	cl.name = "LookPost"
	cl.layer = layer
	var rect: ColorRect = ColorRect.new()
	rect.name = "PostSoftBloom"
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = load(POST_SHADER) as Shader
	var post: Dictionary = preset.get("post", {})
	mat.set_shader_parameter(&"vignette", float(post.get("vignette", 0.25)))
	mat.set_shader_parameter(&"vignette_softness", float(post.get("vignette_softness", 0.55)))
	mat.set_shader_parameter(&"grain", float(post.get("film_grain", 0.035)))
	mat.set_shader_parameter(&"chroma_px", minf(float(post.get("chromatic_px", 0.6)), 0.6))
	mat.set_shader_parameter(&"soft_bloom", float(post.get("soft_bloom", 0.06)))
	rect.material = mat
	cl.add_child(rect)
	return cl


# --- mapping -------------------------------------------------------------------------------------

static func _col(v: Variant, fallback: Color) -> Color:
	return Color.html(v) if typeof(v) == TYPE_STRING and Color.html_is_valid(v) else fallback


func apply_look(env: Environment, look: Dictionary) -> void:
	var bg: Dictionary = look.get("background", {})
	if bg.get("mode", "") == "color":
		env.background_mode = Environment.BG_COLOR
		env.background_color = _col(bg.get("color"), env.background_color)
		env.background_energy_multiplier = float(bg.get("energy", env.background_energy_multiplier))
	var amb: Dictionary = look.get("ambient", {})
	if amb.get("source", "") == "color":
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = _col(amb.get("color"), env.ambient_light_color)
	env.ambient_light_energy = float(amb.get("energy", env.ambient_light_energy))
	env.ambient_light_sky_contribution = float(amb.get("sky_contribution", env.ambient_light_sky_contribution))

	var fog: Dictionary = look.get("volumetric_fog", {})
	if not fog.is_empty():
		env.volumetric_fog_enabled = bool(fog.get("enabled", true))
		env.volumetric_fog_density = float(fog.get("density", env.volumetric_fog_density))
		env.volumetric_fog_albedo = _col(fog.get("albedo"), env.volumetric_fog_albedo)
		env.volumetric_fog_emission = _col(fog.get("emission"), env.volumetric_fog_emission)
		env.volumetric_fog_emission_energy = float(fog.get("emission_energy", env.volumetric_fog_emission_energy))
		env.volumetric_fog_anisotropy = float(fog.get("anisotropy", env.volumetric_fog_anisotropy))
		env.volumetric_fog_length = float(fog.get("length", env.volumetric_fog_length))
		env.volumetric_fog_detail_spread = float(fog.get("detail_spread", env.volumetric_fog_detail_spread))
		env.volumetric_fog_gi_inject = float(fog.get("gi_inject", env.volumetric_fog_gi_inject))
		env.volumetric_fog_ambient_inject = float(fog.get("ambient_inject", env.volumetric_fog_ambient_inject))
		env.volumetric_fog_sky_affect = float(fog.get("sky_affect", env.volumetric_fog_sky_affect))
		env.volumetric_fog_temporal_reprojection_enabled = bool(fog.get("temporal_reprojection", true))
		env.volumetric_fog_temporal_reprojection_amount = float(
			fog.get("temporal_reprojection_amount", env.volumetric_fog_temporal_reprojection_amount))

	var glow: Dictionary = look.get("glow", {})
	if not glow.is_empty():
		env.glow_enabled = bool(glow.get("enabled", true))
		if glow.has("levels"):
			var on: Array[int] = []
			for v: Variant in glow["levels"]:
				on.append(int(v))  # JSON numbers parse as float; Array.has(2) would miss 2.0
			for i: int in range(1, 8):  # Godot glow levels 1..7 live at index 0..6
				env.set_glow_level(i - 1, 1.0 if on.has(i) else 0.0)
		env.glow_intensity = float(glow.get("intensity", env.glow_intensity))
		env.glow_strength = float(glow.get("strength", env.glow_strength))
		env.glow_bloom = float(glow.get("bloom", env.glow_bloom))
		env.glow_blend_mode = GLOW_BLEND.get(String(glow.get("blend_mode", "softlight")), Environment.GLOW_BLEND_MODE_SOFTLIGHT)
		env.glow_hdr_threshold = float(glow.get("hdr_threshold", env.glow_hdr_threshold))
		env.glow_hdr_scale = float(glow.get("hdr_scale", env.glow_hdr_scale))

	var tm: Dictionary = look.get("tonemap", {})
	if not tm.is_empty():
		env.tonemap_mode = TONEMAP.get(String(tm.get("mode", "agx")), Environment.TONE_MAPPER_AGX)
		env.tonemap_exposure = float(tm.get("exposure", env.tonemap_exposure))
		env.tonemap_white = float(tm.get("white", env.tonemap_white))

	var ssr: Dictionary = look.get("ssr", {})
	if not ssr.is_empty():
		env.ssr_enabled = bool(ssr.get("enabled", true))
		env.ssr_max_steps = int(ssr.get("max_steps", env.ssr_max_steps))
		env.ssr_fade_in = float(ssr.get("fade_in", env.ssr_fade_in))
		env.ssr_fade_out = float(ssr.get("fade_out", env.ssr_fade_out))
		env.ssr_depth_tolerance = float(ssr.get("depth_tolerance", env.ssr_depth_tolerance))
	var ssao: Dictionary = look.get("ssao", {})
	if not ssao.is_empty():
		env.ssao_enabled = bool(ssao.get("enabled", true))
		env.ssao_radius = float(ssao.get("radius", env.ssao_radius))
		env.ssao_intensity = float(ssao.get("intensity", env.ssao_intensity))
		env.ssao_power = float(ssao.get("power", env.ssao_power))
		env.ssao_light_affect = float(ssao.get("light_affect", env.ssao_light_affect))
	var ssil: Dictionary = look.get("ssil", {})
	if not ssil.is_empty():
		env.ssil_enabled = bool(ssil.get("enabled", true))
		env.ssil_radius = float(ssil.get("radius", env.ssil_radius))
		env.ssil_intensity = float(ssil.get("intensity", env.ssil_intensity))
	var sdfgi: Dictionary = look.get("sdfgi", {})
	if not sdfgi.is_empty():
		env.sdfgi_enabled = bool(sdfgi.get("enabled", true))
		env.sdfgi_use_occlusion = bool(sdfgi.get("use_occlusion", env.sdfgi_use_occlusion))
		env.sdfgi_cascades = int(sdfgi.get("cascades", env.sdfgi_cascades))
		env.sdfgi_min_cell_size = float(sdfgi.get("min_cell_size", env.sdfgi_min_cell_size))
		env.sdfgi_energy = float(sdfgi.get("energy", env.sdfgi_energy))

	var grade: Dictionary = look.get("grade", {})
	if not grade.is_empty():
		var lut: Texture = load_lut(String(grade.get("lut", "")))
		env.adjustment_enabled = true
		env.adjustment_brightness = float(grade.get("brightness", 1.0))
		env.adjustment_contrast = float(grade.get("contrast", 1.0))
		env.adjustment_saturation = float(grade.get("saturation", 1.0))
		env.adjustment_color_correction = lut


## Loads a colour LUT: a Texture3D/Texture2D resource, or a .cube file parsed into an ImageTexture3D.
## Relative paths resolve under LOOK_DIR. Returns null when missing (grade then uses only the adjustments).
func load_lut(path: String) -> Texture:
	if path == "":
		return null
	if not path.begins_with("res://") and not path.begins_with("user://"):
		path = "%s/%s" % [LOOK_DIR, path.trim_prefix("look/")]
	if _lut_cache.has(path):
		return _lut_cache[path]
	var tex: Texture = null
	if path.get_extension().to_lower() == "cube":
		tex = parse_cube(path)
	elif ResourceLoader.exists(path):
		tex = load(path) as Texture
	_lut_cache[path] = tex
	return tex


## Parses an Adobe/Resolve .cube 3D LUT (LUT_3D_SIZE N, red fastest) into an ImageTexture3D.
static func parse_cube(path: String) -> ImageTexture3D:
	if not FileAccess.file_exists(path):
		return null
	var size: int = 0
	var vals: PackedFloat32Array = []
	for raw: String in FileAccess.get_file_as_string(path).split("\n"):
		var line: String = raw.strip_edges()
		if line == "" or line.begins_with("#") or line.begins_with("TITLE") or line.begins_with("DOMAIN"):
			continue
		if line.begins_with("LUT_3D_SIZE"):
			size = int(line.get_slice(" ", 1))
			continue
		if line.begins_with("LUT_1D_SIZE"):
			return null
		var p: PackedStringArray = line.split(" ", false)
		if p.size() >= 3:
			vals.append(float(p[0]))
			vals.append(float(p[1]))
			vals.append(float(p[2]))
	if size < 2 or vals.size() != size * size * size * 3:
		push_warning("LookManager: bad .cube %s" % path)
		return null
	var slices: Array[Image] = []
	for b: int in size:
		var data: PackedByteArray = []
		data.resize(size * size * 3)
		for g: int in size:
			for r: int in size:
				var src: int = ((b * size + g) * size + r) * 3
				var dst: int = (g * size + r) * 3
				for c: int in 3:
					data[dst + c] = clampi(roundi(vals[src + c] * 255.0), 0, 255)
		slices.append(Image.create_from_data(size, size, false, Image.FORMAT_RGB8, data))
	var tex: ImageTexture3D = ImageTexture3D.new()
	var err: Error = tex.create(Image.FORMAT_RGB8, size, size, size, false, slices)
	return tex if err == OK else null


func apply_camera(attrs: CameraAttributes, look: Dictionary) -> void:
	var cam: Dictionary = look.get("camera", {})
	attrs.exposure_multiplier = float(cam.get("exposure_multiplier", attrs.exposure_multiplier))
	attrs.exposure_sensitivity = float(cam.get("exposure_sensitivity", attrs.exposure_sensitivity))
	attrs.auto_exposure_enabled = bool(cam.get("auto_exposure", false))
	if attrs is CameraAttributesPractical:
		set_dof(attrs as CameraAttributesPractical, bool(look.get("dof", {}).get("gameplay", false)), look)


## DOF on for dialog/cinematics (focus distance in metres to the speaker's eyes), off in gameplay.
func set_dof(attrs: CameraAttributesPractical, on: bool, look: Dictionary = {}, focus_m: float = -1.0) -> void:
	var dof: Dictionary = (look if not look.is_empty() else preset).get("dof", {})
	attrs.dof_blur_far_enabled = on
	attrs.dof_blur_near_enabled = false
	if on:
		attrs.dof_blur_far_distance = focus_m if focus_m > 0.0 else float(dof.get("dialog_far_distance", 6.0))
		attrs.dof_blur_far_transition = float(dof.get("dialog_far_transition", 4.0))
		attrs.dof_blur_amount = float(dof.get("dialog_amount", 0.08))


func _apply_quality_gate(env: Environment) -> void:
	var settings: Node = get_node_or_null("/root/Settings")
	if settings == null or not settings.has_method("apply_to_environment"):
		return
	var want: Dictionary = {
		"sdfgi_enabled": env.sdfgi_enabled, "ssr_enabled": env.ssr_enabled, "ssao_enabled": env.ssao_enabled,
		"ssil_enabled": env.ssil_enabled, "volumetric_fog_enabled": env.volumetric_fog_enabled,
		"glow_enabled": env.glow_enabled,
	}
	var cascades: int = env.sdfgi_cascades
	var ssr_steps: int = env.ssr_max_steps
	settings.call("apply_to_environment", env)
	for k: String in want:
		env.set(k, bool(env.get(k)) and bool(want[k]))
	env.sdfgi_cascades = mini(env.sdfgi_cascades, cascades)
	env.ssr_max_steps = mini(env.ssr_max_steps, ssr_steps)
