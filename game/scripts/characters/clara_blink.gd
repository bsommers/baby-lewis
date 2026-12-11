class_name ClaraBlink
extends Node
## Blinks the `blink_l` / `blink_r` shapes of the parent character at irregular intervals.
## Seeded, so a run is repeatable. Call advance() yourself when set_process(false).

const GAP_MIN: float = 2.0  ## s between blinks
const GAP_MAX: float = 6.0
const CLOSE: float = 0.07
const HOLD: float = 0.04
const OPEN: float = 0.12
const SEED: int = 1854

var weight: float = 0.0  ## current lid closure, 0 open to 1 shut

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _wait: float = 0.0
var _phase: float = -1.0  ## s into the current blink, negative while waiting
var _meshes: Array[MeshInstance3D] = []


func _init() -> void:
	name = "Blink"
	_rng.seed = SEED
	_wait = _rng.randf_range(GAP_MIN, GAP_MAX)


static func weight_at(t: float) -> float:
	if t < 0.0 or t >= CLOSE + HOLD + OPEN:
		return 0.0
	if t < CLOSE:
		return smoothstep(0.0, CLOSE, t)
	return 1.0 - smoothstep(CLOSE + HOLD, CLOSE + HOLD + OPEN, t)


func _ready() -> void:
	_meshes = FaceShapes.face_meshes(get_parent())


func _process(delta: float) -> void:
	advance(delta)


func advance(delta: float) -> void:
	if _phase < 0.0:
		_wait -= delta
		if _wait > 0.0:
			return
		_phase = 0.0
	else:
		_phase += delta
	_set_weight(weight_at(_phase))
	if _phase >= CLOSE + HOLD + OPEN:
		_phase = -1.0
		_wait = _rng.randf_range(GAP_MIN, GAP_MAX)


func _set_weight(w: float) -> void:
	weight = w
	for m: MeshInstance3D in _meshes:
		for shape: String in FaceShapes.BLINKS:
			var i: int = m.find_blend_shape_by_name(shape)
			if i >= 0:
				m.set_blend_shape_value(i, w)
