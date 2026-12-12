extends "res://tests/test_base.gd"
## The Case 2 boiler timer and the explosion beat (driven by step(), no real time).

var _log: Array = []


func _boiler(duration: float = 100.0) -> BoilerPressure:
	var b: BoilerPressure = BoilerPressure.new()
	b.duration = duration
	b.valve_fact = ""
	b.autostart = false
	b.start()
	_log.clear()
	b.band_changed.connect(func(band: int) -> void: _log.append(["band", band]))
	b.warning.connect(func(s: float) -> void: _log.append(["warn", s]))
	b.burst.connect(func() -> void: _log.append(["burst"]))
	b.valve_freed.connect(func() -> void: _log.append(["freed"]))
	return b


func _count(kind: String) -> int:
	return _log.filter(func(e: Array) -> bool: return e[0] == kind).size()


func _bands() -> Array:
	return _log.filter(func(e: Array) -> bool: return e[0] == "band").map(func(e: Array) -> int: return e[1])


func test_pressure_rises_monotonic_to_burst() -> void:
	var b: BoilerPressure = _boiler()
	var last: float = b.pressure
	check(is_equal_approx(last, b.start_pressure), "starts at start pressure")
	for i: int in 99:
		b.step(1.0)
		check(b.pressure > last, "rose at second %d" % i)
		last = b.pressure
	check(not b.has_burst, "not burst before the duration")
	b.step(1.0)
	check(b.has_burst and is_equal_approx(b.pressure, b.burst_pressure), "burst exactly at the duration")
	b.free()


func test_bands_change_at_thresholds() -> void:
	var b: BoilerPressure = _boiler()
	check(b.band_for(59.9) == BoilerPressure.Band.GREEN and b.band_for(60.0) == BoilerPressure.Band.AMBER, "green/amber edge")
	check(b.band_for(84.9) == BoilerPressure.Band.AMBER and b.band_for(85.0) == BoilerPressure.Band.RED, "amber/red edge")
	# rate is 0.8/s from 20: amber at 50 s, red at 81.25 s
	b.step(49.0)
	check(_count("band") == 0, "still green at 49 s")
	b.step(2.0)
	check(_count("band") == 1 and _bands()[0] == BoilerPressure.Band.AMBER, "amber at 51 s")
	b.step(30.0)
	check(_count("band") == 1, "still amber at 81 s")
	b.step(1.0)
	check(_count("band") == 2 and _bands()[1] == BoilerPressure.Band.RED, "red at 82 s")
	b.free()


func test_warning_fires_at_configured_seconds() -> void:
	var b: BoilerPressure = _boiler()
	b.warning_seconds = PackedFloat32Array([30.0, 10.0])
	b.step(69.0)
	check(_count("warn") == 0, "no warning with 31 s left")
	b.step(2.0)
	check(_count("warn") == 1 and is_equal_approx(_log[_log.size() - 1][1], 30.0), "warning at 30 s left")
	b.step(1.0)
	check(_count("warn") == 1, "each warning only once")
	b.step(20.0)
	check(_count("warn") == 2, "second warning at 10 s left")
	b.free()


func test_free_valve_stops_the_burst_and_bleeds() -> void:
	var b: BoilerPressure = _boiler()
	b.step(80.0)
	var peak: float = b.pressure
	check(b.free_valve() and b.freed, "valve freed")
	b.step(2.0)
	check(b.pressure < peak, "pressure falls once freed")
	var last: float = b.pressure
	b.step(1.0)
	check(b.pressure < last, "and keeps falling")
	b.step(500.0)
	check(is_equal_approx(b.pressure, b.start_pressure), "bleeds down to the start pressure, not below")
	check(not b.has_burst and _count("burst") == 0, "never bursts")
	check(_count("freed") == 1, "valve_freed emitted once")
	b.free_valve()
	check(_count("freed") == 1, "second free_valve is a no-op")
	check(b.band_for(b.pressure) == BoilerPressure.Band.GREEN and b.current_band() == BoilerPressure.Band.GREEN, "back in green")
	b.free()


func test_free_valve_is_gated_on_the_casebook_fact() -> void:
	var b: BoilerPressure = _boiler()
	b.valve_fact = "test_fact_not_set_xyz"
	var cb: Node = tree.root.get_node_or_null("Casebook")
	if cb != null:
		check(not b.free_valve() and not b.freed, "refused without the fact")
		cb.call("set_fact", b.valve_fact)
		check(b.free_valve() and b.freed, "allowed once the fact is set")
		cb.call("reset")
	b.free()


func test_burst_fires_exactly_once() -> void:
	var b: BoilerPressure = _boiler()
	b.step(100.0)
	b.step(100.0)
	b.step(100.0)
	check(_count("burst") == 1, "burst once, got %d" % _count("burst"))
	check(not b.free_valve(), "too late to free it")
	b.force_burst()
	check(_count("burst") == 1, "force_burst after burst does nothing")
	b.free()


func test_force_burst() -> void:
	var b: BoilerPressure = _boiler()
	b.step(10.0)
	b.force_burst()
	check(_count("burst") == 1 and b.has_burst, "Crale's fire bursts it early")
	b.free()


func test_needle_angle_monotonic_and_clamped() -> void:
	var b: BoilerPressure = _boiler()
	var last: float = b.needle_angle(b.start_pressure)
	check(is_equal_approx(last, b.needle_min_degrees), "needle at the start stop")
	var falling: bool = b.needle_max_degrees < b.needle_min_degrees
	for p: int in range(21, 101):
		var a: float = b.needle_angle(float(p))
		check((a < last) if falling else (a > last), "needle moves one way at %d" % p)
		last = a
	check(is_equal_approx(b.needle_angle(500.0), b.needle_max_degrees), "clamped high")
	check(is_equal_approx(b.needle_angle(-50.0), b.needle_min_degrees), "clamped low")
	b.free()


func test_needle_node_is_rotated() -> void:
	var root: Node3D = Node3D.new()
	var gauge: Node3D = Node3D.new()
	gauge.name = "PressureGauge"
	var needle: Node3D = Node3D.new()
	needle.name = "Needle"
	gauge.add_child(needle)
	root.add_child(gauge)
	var b: BoilerPressure = BoilerPressure.new()
	b.duration = 100.0
	b.valve_fact = ""
	b.autostart = false
	b.gauge_path = NodePath("../PressureGauge")
	root.add_child(b)
	tree.root.add_child(root)
	b.set_process(false)
	b.start()
	b.step(50.0)
	check(is_equal_approx(needle.rotation_degrees.z, b.needle_angle()), "needle follows pressure")
	check(not is_equal_approx(needle.rotation_degrees.z, b.needle_min_degrees), "and has moved")
	root.free()


func test_missing_gauge_is_fine() -> void:
	var b: BoilerPressure = _boiler()
	b.gauge_path = NodePath("nowhere")
	b.step(5.0)
	check(b.pressure > b.start_pressure, "runs without a gauge")
	b.free()


func test_pause_freezes_it() -> void:
	var b: BoilerPressure = _boiler()
	b.step(10.0)
	var held: float = b.pressure
	b.set_dialog_open(true)
	b.step(50.0)
	check(is_equal_approx(b.pressure, held), "frozen while a dialogue is open")
	b.set_dialog_open(true)
	b.set_dialog_open(false)
	b.step(50.0)
	check(is_equal_approx(b.pressure, held), "still frozen with one dialogue left open")
	b.set_dialog_open(false)
	b.step(10.0)
	check(b.pressure > held, "runs again when the dialogue ends")
	b.free()


func test_pause_follows_events_signals() -> void:
	var ev: Node = tree.root.get_node_or_null("Events")
	if ev == null:
		return
	var b: BoilerPressure = BoilerPressure.new()
	b.duration = 100.0
	b.valve_fact = ""
	tree.root.add_child(b)
	b.set_process(false)
	ev.emit_signal("dialog_started", "t")
	check(b.paused, "paused on dialog_started")
	b.step(10.0)
	check(is_equal_approx(b.pressure, b.start_pressure), "no rise while talking")
	ev.emit_signal("dialog_ended", "t", "end")
	check(not b.paused, "resumed on dialog_ended")
	b.step(10.0)
	check(b.pressure > b.start_pressure, "rises again")
	b.free()
	b = null


func test_explosion_emits_finished_and_builds_particles() -> void:
	var beat: ExplosionBeat = ExplosionBeat.new()
	beat.duration = 5.0
	var shutter: Node3D = Node3D.new()
	shutter.name = "Shutter"
	shutter.position = Vector3(3, 2, 0)
	beat.add_child(shutter)
	beat.shutters = [NodePath("Shutter")]
	tree.root.add_child(beat)
	beat.set_process(false)
	var done: Array = [0]
	beat.finished.connect(func() -> void: done[0] += 1)
	check(beat.spray == null and beat.state == ExplosionBeat.State.IDLE, "nothing before the trigger")
	beat.trigger()
	beat.set_process(false)
	check(beat.spray != null and beat.spray.one_shot and beat.spray.emitting, "spray built and emitting")
	check(beat.spray.process_material is ParticleProcessMaterial and (beat.spray.process_material as ParticleProcessMaterial).gravity.y < -5.0, "spray is heavy")
	var col: Color = (beat.spray.process_material as ParticleProcessMaterial).color
	check(col.r > col.g and col.g > col.b and col.r < 0.5, "brown")
	check(beat.flash != null and beat.flash.light_energy > 1.0, "flash lit")
	beat.step(0.1)
	var early: float = shutter.position.x
	beat.step(1.0)
	check(shutter.position.x > 3.0 and shutter.position.x > early, "shutter flung outward")
	check(beat.flash.light_energy == 0.0, "flash is brief")
	check(done[0] == 0, "not finished yet")
	beat.trigger()
	check(beat.get_children().filter(func(n: Node) -> bool: return n is GPUParticles3D).size() == 1, "second trigger is ignored")
	for i: int in 10:
		beat.step(0.5)
	check(done[0] == 1 and beat.state == ExplosionBeat.State.DONE, "finished emitted once")
	check(not beat.spray.emitting, "spray stopped")
	beat.free()


func test_burst_triggers_the_beat() -> void:
	var root: Node3D = Node3D.new()
	var b: BoilerPressure = BoilerPressure.new()
	b.name = "Boiler"
	b.valve_fact = ""
	b.autostart = false
	var beat: ExplosionBeat = ExplosionBeat.new()
	beat.boiler_path = NodePath("../Boiler")
	root.add_child(b)
	root.add_child(beat)
	tree.root.add_child(root)
	b.set_process(false)
	b.start()
	b.force_burst()
	check(beat.state == ExplosionBeat.State.BLAST, "burst sets off the beat")
	root.free()
