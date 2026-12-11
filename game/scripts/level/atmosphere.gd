extends RefCounted
## Cheap street atmosphere for a district: chimney smoke and a camera-following drizzle. All procedural.

static var _puff: Texture2D


static func _soft_puff() -> Texture2D:
	if _puff == null:
		var g: Gradient = Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		var t: GradientTexture2D = GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		t.width = 64
		t.height = 64
		_puff = t
	return _puff


## Slow smoke from a chimney pot at `pos` (parent space). Drifts with the breeze, widens and fades.
static func smoke(parent: Node3D, pos: Vector3, seed_value: int) -> GPUParticles3D:
	var p: GPUParticles3D = GPUParticles3D.new()
	p.name = "ChimneySmoke"
	p.position = pos
	p.amount = 18
	p.lifetime = 9.0
	p.preprocess = 9.0
	p.randomness = 1.0
	p.seed = seed_value
	p.fixed_fps = 20
	p.visibility_aabb = AABB(Vector3(-6, -1, -6), Vector3(12, 12, 12))
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pm: ParticleProcessMaterial = ParticleProcessMaterial.new()
	pm.direction = Vector3(0.0, 1.0, 0.0)
	pm.spread = 12.0
	pm.initial_velocity_min = 0.35
	pm.initial_velocity_max = 0.6
	pm.gravity = Vector3(0.12, 0.05, -0.06)  # breeze down the street, slightly buoyant
	pm.damping_min = 0.05
	pm.damping_max = 0.12
	pm.scale_min = 0.9
	pm.scale_max = 1.4
	var sc: Curve = Curve.new()
	sc.add_point(Vector2(0, 0.5))
	sc.add_point(Vector2(1, 4.5))
	var sct: CurveTexture = CurveTexture.new()
	sct.curve = sc
	pm.scale_curve = sct
	var ramp: Gradient = Gradient.new()
	ramp.set_color(0, Color(0.20, 0.20, 0.22, 0.0))
	ramp.add_point(0.12, Color(0.22, 0.22, 0.24, 0.5))
	ramp.set_color(1, Color(0.16, 0.17, 0.19, 0.0))
	var rt: GradientTexture1D = GradientTexture1D.new()
	rt.gradient = ramp
	pm.color_ramp = rt
	p.process_material = pm
	var q: QuadMesh = QuadMesh.new()
	q.size = Vector2(1.0, 1.0)
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = _soft_puff()
	m.albedo_color = Color(0.34, 0.36, 0.40, 0.75)
	m.disable_receive_shadows = true
	q.material = m
	p.draw_pass_1 = q
	parent.add_child(p)
	return p


## Thin drizzle in a box that the caller moves to follow the camera.
static func drizzle(parent: Node3D) -> GPUParticles3D:
	var p: GPUParticles3D = GPUParticles3D.new()
	p.name = "Drizzle"
	p.amount = 1500
	p.lifetime = 0.9
	p.preprocess = 1.0
	p.local_coords = false
	p.visibility_aabb = AABB(Vector3(-12, -8, -12), Vector3(24, 16, 24))
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pm: ParticleProcessMaterial = ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(11, 0.5, 11)
	pm.direction = Vector3(0.12, -1.0, 0.0)
	pm.spread = 2.0
	pm.initial_velocity_min = 8.5
	pm.initial_velocity_max = 10.0
	pm.gravity = Vector3.ZERO
	p.process_material = pm
	var q: QuadMesh = QuadMesh.new()
	q.size = Vector2(0.008, 0.3)
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	m.albedo_color = Color(0.55, 0.62, 0.7, 0.10)
	m.disable_receive_shadows = true
	q.material = m
	p.draw_pass_1 = q
	parent.add_child(p)
	return p
