class_name ExplosionBeat
extends Node3D
## The boiling-house explosion: the shutters blow outward, a short flash, a heavy spray of melted chocolate,
## then quiet. Triggered by BoilerPressure.burst (via boiler_path) or by calling trigger().
## step(delta) is the whole animation; _process only forwards the frame delta.

signal finished

enum State { IDLE, BLAST, QUIET, DONE }

@export var shutters: Array[NodePath] = []
@export var boiler_path: NodePath
## Whole beat, trigger to `finished`.
@export var duration: float = 6.0
@export var flash_time: float = 0.25
@export var flash_energy: float = 12.0
@export var fling_speed: float = 14.0
@export var fling_time: float = 1.2
@export var spray_amount: int = 160
@export var spray_lifetime: float = 3.0

var state: int = State.IDLE
var elapsed: float = 0.0
var flash: OmniLight3D
var spray: GPUParticles3D

var _shutter_nodes: Array[Node3D] = []
var _origins: Array[Vector3] = []
var _dirs: Array[Vector3] = []
var _spins: Array[float] = []


func _ready() -> void:
	set_process(false)
	if boiler_path.is_empty():
		return
	var boiler: Node = get_node_or_null(boiler_path)
	if boiler != null and boiler.has_signal("burst"):
		boiler.connect("burst", trigger)


func _process(delta: float) -> void:
	step(delta)


func trigger() -> void:
	if state != State.IDLE:
		return
	state = State.BLAST
	elapsed = 0.0
	_build_flash()
	_build_spray()
	_collect_shutters()
	spray.restart()
	spray.emitting = true
	set_process(true)


func step(delta: float) -> void:
	if state == State.IDLE or state == State.DONE or delta <= 0.0:
		return
	elapsed += delta
	_step_flash()
	_step_shutters()
	if state == State.BLAST and elapsed >= spray_lifetime * 0.5:
		state = State.QUIET
	if elapsed >= duration:
		state = State.DONE
		spray.emitting = false
		flash.light_energy = 0.0
		set_process(false)
		finished.emit()


func _build_flash() -> void:
	flash = OmniLight3D.new()
	flash.name = "Flash"
	flash.light_color = Color("FFB86B")
	flash.light_energy = flash_energy
	flash.omni_range = 18.0
	flash.position = Vector3(0, 2.0, 0)
	add_child(flash)


func _build_spray() -> void:
	spray = GPUParticles3D.new()
	spray.name = "ChocolateSpray"
	spray.amount = spray_amount
	spray.lifetime = spray_lifetime
	spray.one_shot = true
	spray.explosiveness = 0.95
	spray.emitting = false
	spray.local_coords = false
	spray.visibility_aabb = AABB(Vector3(-25, -6, -25), Vector3(50, 40, 50))
	var pm: ParticleProcessMaterial = ParticleProcessMaterial.new()
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 75.0
	pm.initial_velocity_min = 5.0
	pm.initial_velocity_max = 11.0
	pm.gravity = Vector3(0, -16.0, 0)
	pm.scale_min = 0.6
	pm.scale_max = 1.6
	pm.color = Color("5A3A26")
	spray.process_material = pm
	var blob: SphereMesh = SphereMesh.new()
	blob.radius = 0.09
	blob.height = 0.18
	blob.radial_segments = 8
	blob.rings = 4
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color("5A3A26")
	mat.roughness = 0.25
	mat.metallic_specular = 0.7
	blob.material = mat
	spray.draw_pass_1 = blob
	add_child(spray)


func _collect_shutters() -> void:
	_shutter_nodes.clear()
	_origins.clear()
	_dirs.clear()
	_spins.clear()
	var centre: Vector3 = global_position if is_inside_tree() else position
	for i: int in shutters.size():
		var s: Node3D = get_node_or_null(shutters[i]) as Node3D
		if s == null:
			continue
		var at: Vector3 = s.global_position if s.is_inside_tree() else s.position
		var d: Vector3 = Vector3(at.x - centre.x, 0.0, at.z - centre.z)
		d = d.normalized() if d.length() > 0.01 else Vector3(0, 0, 1)
		_shutter_nodes.append(s)
		_origins.append(at)
		_dirs.append(d)
		_spins.append(3.0 + float(i % 3))


func _step_flash() -> void:
	flash.light_energy = flash_energy * clampf(1.0 - elapsed / flash_time, 0.0, 1.0)


func _step_shutters() -> void:
	var t: float = minf(elapsed, fling_time)
	for i: int in _shutter_nodes.size():
		var p: Vector3 = _origins[i] + _dirs[i] * fling_speed * t
		p.y += 4.0 * t - 0.5 * 9.8 * t * t
		var s: Node3D = _shutter_nodes[i]
		if s.is_inside_tree():
			s.global_position = p
		else:
			s.position = p
		s.rotation.z = _spins[i] * t
