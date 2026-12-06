extends "res://tests/test_case.gd"
## W1-F look-dev: victorian shaders compile, the look/v1 preset maps onto Environment/CameraAttributes,
## the gas-lamp shadow budget holds, flicker stays within +-4 %, wetness reaches grouped materials,
## and the look-dev street builds. (Headless: shaders are parsed by the dummy renderer's compiler,
## a failed compile yields an empty uniform list.)

const SHADER_DIR: String = "res://vfx/shaders/victorian"
const MAT_DIR: String = "res://vfx/materials/victorian"
const LAMP: String = "res://scenes/lookdev/gas_lamp.tscn"
const STREET: String = "res://scenes/lookdev/lookdev_street.tscn"
## shader -> a uniform that must be present after a successful compile
const SHADERS: Dictionary = {
	"character_soft": "skin_ramp_blend",
	"wet_surface": "wetness",
	"brick_soot_blend": "procedural_bricks",
	"thames_water": "foam_distance_m",
	"window_interior": "room_depth",
	"post_soft_bloom": "chroma_px",
}


func _uniforms(sh: Shader) -> PackedStringArray:
	var out: PackedStringArray = []
	for u: Dictionary in sh.get_shader_uniform_list(true):
		out.append(String(u["name"]))
	return out


func test_every_shader_compiles() -> void:
	var holder: Node3D = Node3D.new()
	tree.root.add_child(holder)
	for n: String in SHADERS:
		var sh: Shader = load("%s/%s.gdshader" % [SHADER_DIR, n]) as Shader
		if not check(sh != null, "%s: failed to load" % n):
			continue
		var names: PackedStringArray = _uniforms(sh)
		check(names.has(String(SHADERS[n])), "%s: did not compile (uniform %s missing; got %s)" % [n, SHADERS[n], names])
		var mat: ShaderMaterial = ShaderMaterial.new()
		mat.shader = sh
		if sh.get_mode() == Shader.MODE_CANVAS_ITEM:
			var rect: ColorRect = ColorRect.new()
			rect.material = mat
			holder.add_child(rect)
		else:
			var mi: MeshInstance3D = MeshInstance3D.new()
			mi.mesh = BoxMesh.new()
			mi.material_override = mat
			holder.add_child(mi)
			check(mi.material_override == mat, "%s: material not assigned" % n)
	await tree.process_frame
	holder.queue_free()
	await tree.process_frame


func test_materials_load() -> void:
	var files: PackedStringArray = DirAccess.get_files_at(MAT_DIR)
	var count: int = 0
	for f: String in files:
		var fn: String = f.trim_suffix(".remap")
		if not fn.ends_with(".tres"):
			continue
		var m: ShaderMaterial = load("%s/%s" % [MAT_DIR, fn]) as ShaderMaterial
		if check(m != null and m.shader != null, "%s: not a ShaderMaterial with a shader" % fn):
			check(not _uniforms(m.shader).is_empty(), "%s: shader did not compile" % fn)
			count += 1
	check(count >= 6, "expected >= 6 victorian materials, got %d" % count)


func test_look_json_applies() -> void:
	var lm: Node = autoload("LookManager")
	check(lm.load_preset("victorian-gaslight"), "preset loads")
	lm.district_id = ""
	var got: Array[String] = []
	var cb: Callable = func(id: String) -> void: got.append(id)
	Events.look_applied.connect(cb)
	var env: Environment = Environment.new()
	var attrs: CameraAttributesPractical = CameraAttributesPractical.new()
	lm.apply_to(env, attrs, false)
	Events.look_applied.disconnect(cb)
	eq(got, ["victorian-gaslight"] as Array[String], "look_applied emitted once with the id")
	# Volumetric fog
	check(env.volumetric_fog_enabled, "fog enabled")
	eq(env.volumetric_fog_density, 0.035, "fog density (Soho base)")
	check(env.volumetric_fog_albedo.is_equal_approx(Color("#6E7F86")), "fog albedo #6E7F86")
	eq(env.volumetric_fog_anisotropy, 0.6, "fog anisotropy")
	eq(env.volumetric_fog_length, 64.0, "fog length")
	eq(env.volumetric_fog_detail_spread, 0.8, "fog detail spread")
	check(env.volumetric_fog_temporal_reprojection_enabled, "fog temporal reprojection")
	# Glow: levels 2..5 on (JSON floats cast to int), others off
	check(env.glow_enabled, "glow enabled")
	for lvl: int in range(1, 8):
		eq(env.get_glow_level(lvl - 1), 1.0 if lvl >= 2 and lvl <= 5 else 0.0, "glow level %d" % lvl)
	eq(env.glow_intensity, 0.9, "glow intensity")
	eq(env.glow_strength, 1.1, "glow strength")
	eq(env.glow_bloom, 0.08, "glow bloom")
	eq(env.glow_hdr_threshold, 0.9, "glow hdr threshold")
	eq(env.glow_hdr_scale, 2.0, "glow hdr scale")
	eq(int(env.glow_blend_mode), int(Environment.GLOW_BLEND_MODE_SOFTLIGHT), "glow blend softlight")
	# Tonemap
	eq(int(env.tonemap_mode), int(Environment.TONE_MAPPER_AGX), "tonemap AgX")
	eq(env.tonemap_white, 6.0, "tonemap white")
	eq(env.tonemap_exposure, float(lm.preset["tonemap"]["exposure"]), "tonemap exposure")
	# Effects
	check(env.ssr_enabled and env.ssao_enabled and env.ssil_enabled and env.sdfgi_enabled, "SSR/SSAO/SSIL/SDFGI on")
	eq(env.ssr_max_steps, 64, "ssr steps")
	# Ambient floor / background never black
	check(env.ambient_light_color.is_equal_approx(Color("#1B2430")), "ambient floor #1B2430")
	check(env.background_color.is_equal_approx(Color("#1B2430")), "background #1B2430")
	# LUT
	check(env.adjustment_enabled, "adjustments enabled")
	var lut: Texture3D = env.adjustment_color_correction as Texture3D
	if check(lut != null, "LUT loaded from .cube"):
		eq(lut.get_width(), 17, "LUT size")
		eq(lut.get_depth(), 17, "LUT depth")
	# Camera
	check(not attrs.auto_exposure_enabled, "auto exposure off")
	check(not attrs.dof_blur_far_enabled, "DOF off in gameplay")
	lm.set_dof(attrs, true, {}, 2.5)
	check(attrs.dof_blur_far_enabled and is_equal_approx(attrs.dof_blur_far_distance, 2.5), "dialog DOF on at speaker")


func test_district_override() -> void:
	var lm: Node = autoload("LookManager")
	lm.load_preset("victorian-gaslight")
	var env: Environment = Environment.new()
	lm.apply_to(env, null, false)
	eq(env.volumetric_fog_density, 0.035, "base density")
	lm.set_district("river")
	eq(env.volumetric_fog_density, 0.05, "river density re-applied to the last env")
	eq(lm.wetness, 0.85, "river wetness")
	lm.set_district("soho")
	eq(env.volumetric_fog_density, 0.035, "soho density")
	eq(lm.preset["volumetric_fog"]["density"], 0.035, "preset not mutated by overrides")
	lm.load_preset("victorian-gaslight")


func test_quality_gate_only_switches_off() -> void:
	var lm: Node = autoload("LookManager")
	lm.load_preset("victorian-gaslight")
	lm.preset["ssil"]["enabled"] = false
	var env: Environment = Environment.new()
	lm.apply_to(env)  # with the Settings quality gate
	check(not env.ssil_enabled, "quality gate must not switch on what the look disables")
	lm.load_preset("victorian-gaslight")


func _spawn_lamps(parent: Node3D, n: int) -> Array:
	var ps: PackedScene = load(LAMP) as PackedScene
	var lamps: Array = []
	for i: int in n:
		var l: Node3D = ps.instantiate() as Node3D
		parent.add_child(l)
		l.global_position = Vector3(float(i) * 3.0 + 1.0, 0.0, 0.0)  # distance grows with i
		lamps.append(l)
	return lamps


func test_shadow_budget_holds() -> void:
	var lm: Node = autoload("LookManager")
	lm.load_preset("victorian-gaslight")
	var holder: Node3D = Node3D.new()
	tree.root.add_child(holder)
	var lamps: Array = _spawn_lamps(holder, 20)
	await tree.process_frame
	var n: int = lm.apply_shadow_budget(Vector3.ZERO, 5, lamps)
	eq(n, 5, "explicit budget 5")
	for i: int in lamps.size():
		eq(lamps[i].is_casting_shadow(), i < 5, "lamp %d shadow (nearest 5 only)" % i)
	# Move the origin to the far end: the nearest set flips.
	lm.apply_shadow_budget(Vector3(60.0, 0.0, 0.0), 5, lamps)
	check(lamps[19].is_casting_shadow() and not lamps[0].is_casting_shadow(), "budget follows the camera")
	# Preset budget via the group lookup.
	var budget: int = lm.shadow_budget()
	check(budget > 0 and budget <= 12, "preset budget in 1..12, got %d" % budget)
	var lit: int = lm.apply_shadow_budget(Vector3.ZERO)
	var casting: int = 0
	for l: Node in tree.get_nodes_in_group(&"gas_lamp"):
		if l.is_casting_shadow():
			casting += 1
	check(casting <= budget and lit == casting, "group budget holds: %d casting, budget %d" % [casting, budget])
	holder.queue_free()
	await tree.process_frame


func test_lamp_values_and_flicker() -> void:
	var holder: Node3D = Node3D.new()
	tree.root.add_child(holder)
	var lamp: Node3D = _spawn_lamps(holder, 1)[0]
	await tree.process_frame
	var light: OmniLight3D = lamp.get_node("Light")
	eq(light.light_temperature, 2000.0, "2000 K")
	eq(light.omni_range, 8.0, "range 8")
	eq(light.light_volumetric_fog_energy, 2.5, "fog energy 2.5")
	var lo: float = 9.0
	var hi: float = 0.0
	for i: int in 400:
		lamp.call("_update", 0.05)
		var k: float = lamp.flicker_factor()
		lo = minf(lo, k)
		hi = maxf(hi, k)
	check(lo >= 0.96 - 1e-4 and hi <= 1.04 + 1e-4, "flicker within +-4%%: %.3f..%.3f" % [lo, hi])
	check(hi - lo > 0.005, "flicker actually varies")
	holder.queue_free()
	await tree.process_frame


func test_wetness_reaches_group_materials() -> void:
	var lm: Node = autoload("LookManager")
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = BoxMesh.new()
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = load(SHADER_DIR + "/wet_surface.gdshader") as Shader
	mi.material_override = mat
	mi.add_to_group(lm.WET_GROUP)
	tree.root.add_child(mi)
	lm.set_wetness(0.3)
	eq(float(mat.get_shader_parameter(&"wetness")), 0.3, "wetness pushed to group material")
	lm.set_wetness(1.7)
	eq(float(mat.get_shader_parameter(&"wetness")), 1.0, "wetness clamped")
	mi.queue_free()
	await tree.process_frame


func test_post_layer() -> void:
	var lm: Node = autoload("LookManager")
	lm.load_preset("victorian-gaslight")
	var cl: CanvasLayer = lm.make_post_layer()
	var rect: ColorRect = cl.get_node("PostSoftBloom")
	var m: ShaderMaterial = rect.material as ShaderMaterial
	check(m != null and m.shader != null, "post material")
	if m != null:
		check(float(m.get_shader_parameter(&"chroma_px")) <= 0.6, "chromatic softness <= 0.6 px")
	cl.free()


func test_lookdev_street_builds() -> void:
	var ps: PackedScene = load(STREET) as PackedScene
	if not check(ps != null, "lookdev_street loads"):
		return
	var s: Node3D = ps.instantiate() as Node3D
	tree.root.add_child(s)
	await tree.process_frame
	var lamps: int = 0
	for l: Node in tree.get_nodes_in_group(&"gas_lamp"):
		if s.is_ancestor_of(l):
			lamps += 1
	eq(lamps, 6, "6 gas lamps")
	for cam: String in ["street_wide", "lamp_close", "character_mid", "river"]:
		check(s.get_node_or_null("Bookmarks/" + cam) is Camera3D, "bookmark %s" % cam)
	check(s.call("use_bookmark", "river"), "switch bookmark")
	check(s.get_node_or_null("Water") is MeshInstance3D, "water strip")
	check(s.get_node_or_null("Clara/Coat") is MeshInstance3D, "Clara capsule")
	check(s.get_node("Fog").get_child_count() >= 2, "fog banks")
	check(s.get_node_or_null("Generated/Setts") is MeshInstance3D, "setts ground")
	var env: Environment = (s.get_node("WorldEnvironment") as WorldEnvironment).environment
	check(env.volumetric_fog_enabled or not bool(autoload("Settings").call("preset")["fog"]), "look applied to the street")
	s.queue_free()
	await tree.process_frame
