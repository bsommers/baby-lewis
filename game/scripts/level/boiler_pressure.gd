class_name BoilerPressure
extends Node
## The Case 2 boiler timer. Pressure climbs from start to burst over `duration` seconds of play (paused while a
## dialogue is open). Freeing the valve stops the climb and bleeds the pressure down; otherwise `burst` fires once.
## The logic is pure: tests drive step(delta), _process just forwards the frame delta.

enum Band { GREEN, AMBER, RED }

signal band_changed(band: int)
signal warning(seconds_left: float)
signal valve_freed
signal burst

@export var start_pressure: float = 20.0
@export var burst_pressure: float = 100.0
## Seconds of play from start to burst.
@export var duration: float = 180.0
## Pressure at which the needle leaves green / enters red.
@export var amber_pressure: float = 60.0
@export var red_pressure: float = 85.0
## `warning(seconds_left)` fires once as the time to burst falls to each of these.
@export var warning_seconds: PackedFloat32Array = PackedFloat32Array([30.0, 10.0])
## Pressure lost per second once the valve is free.
@export var bleed_rate: float = 12.0
## Casebook fact that must hold before free_valve() works; "" disables the gate.
@export var valve_fact: String = "valve_freed"
@export var autostart: bool = true
## Optional PressureGauge node; a child named Needle is rotated about its Z axis.
@export var gauge_path: NodePath
@export var needle_min_degrees: float = 135.0
@export var needle_max_degrees: float = -135.0

var pressure: float = 0.0
var running: bool = false
var paused: bool = false
var freed: bool = false
var has_burst: bool = false

var _started: bool = false
var _band: int = Band.GREEN
var _warned: Dictionary = {}
var _dialogs_open: int = 0


func _ready() -> void:
	pressure = start_pressure
	_band = band_for(pressure)
	var ev: Node = _autoload("Events")
	if ev != null:
		if ev.has_signal("dialog_started"):
			ev.connect("dialog_started", _on_dialog_started)
		if ev.has_signal("dialog_ended"):
			ev.connect("dialog_ended", _on_dialog_ended)
		if valve_fact != "" and ev.has_signal("fact_set"):
			ev.connect("fact_set", _on_fact_set)
	_update_needle()
	if autostart:
		start()


func _process(delta: float) -> void:
	step(delta)


func start() -> void:
	if not _started:
		_started = true
		pressure = start_pressure
		_band = band_for(pressure)
	running = not has_burst


func rise_rate() -> float:
	return (burst_pressure - start_pressure) / maxf(duration, 0.001)


func seconds_left() -> float:
	if freed or has_burst:
		return INF
	return maxf(burst_pressure - pressure, 0.0) / rise_rate()


func band_for(p: float) -> int:
	if p >= red_pressure:
		return Band.RED
	if p >= amber_pressure:
		return Band.AMBER
	return Band.GREEN


func band_name(band: int = -1) -> String:
	var b: int = _band if band < 0 else band
	return ["green", "amber", "red"][clampi(b, 0, 2)]


func current_band() -> int:
	return _band


## Needle angle in degrees for a pressure, clamped to the dial.
func needle_angle(p: float = NAN) -> float:
	var v: float = pressure if is_nan(p) else p
	var t: float = clampf(inverse_lerp(start_pressure, burst_pressure, v), 0.0, 1.0)
	return lerpf(needle_min_degrees, needle_max_degrees, t)


func step(delta: float) -> void:
	if not running or paused or has_burst or delta <= 0.0:
		return
	if freed:
		pressure = maxf(pressure - bleed_rate * delta, start_pressure)
	else:
		pressure = minf(pressure + rise_rate() * delta, burst_pressure)
		_check_warnings()
	_check_band()
	_update_needle()
	if not freed and pressure >= burst_pressure - 0.0001:
		pressure = burst_pressure
		has_burst = true
		running = false
		burst.emit()


## Moves the needle so the burst is `seconds` away (the last act runs to its own clock).
func set_seconds_left(seconds: float) -> void:
	if freed or has_burst:
		return
	pressure = clampf(burst_pressure - rise_rate() * seconds, start_pressure, burst_pressure)
	_warned.clear()
	_check_band()
	_update_needle()


## Called when the player completes the valve step. Returns false if the Casebook fact is not yet true,
## or the boiler has already burst.
func free_valve() -> bool:
	if freed or has_burst:
		return freed
	if valve_fact != "":
		var cb: Node = _autoload("Casebook")
		if cb != null and cb.has_method("has_fact") and not bool(cb.call("has_fact", valve_fact)):
			return false
	freed = true
	valve_freed.emit()
	return true


## Crale's own fire: skips the climb and blows now.
func force_burst() -> void:
	if has_burst or freed:
		return
	pressure = burst_pressure
	_check_band()
	_update_needle()
	has_burst = true
	running = false
	burst.emit()


func set_dialog_open(open: bool) -> void:
	_dialogs_open = maxi(_dialogs_open + (1 if open else -1), 0)
	paused = _dialogs_open > 0


func _check_band() -> void:
	var b: int = band_for(pressure)
	if b != _band:
		_band = b
		band_changed.emit(b)


func _check_warnings() -> void:
	var left: float = seconds_left()
	for s: float in warning_seconds:
		if left <= s and not _warned.has(s):
			_warned[s] = true
			warning.emit(s)


func _update_needle() -> void:
	if gauge_path.is_empty() or not is_inside_tree():
		return
	var gauge: Node = get_node_or_null(gauge_path)
	var needle: Node = gauge.get_node_or_null("Needle") if gauge != null else null
	if needle is Node3D:
		(needle as Node3D).rotation_degrees.z = needle_angle()
	elif needle is Node2D:
		(needle as Node2D).rotation_degrees = needle_angle()


func _autoload(autoload_name: String) -> Node:
	var loop: SceneTree = Engine.get_main_loop() as SceneTree
	return loop.root.get_node_or_null(autoload_name) if loop != null else null


func _on_dialog_started(_id: String) -> void:
	set_dialog_open(true)


func _on_dialog_ended(_id: String, _end_node: String) -> void:
	set_dialog_open(false)


func _on_fact_set(fact_id: String) -> void:
	if fact_id == valve_fact:
		free_valve()
