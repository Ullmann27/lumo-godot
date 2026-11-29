extends SceneTree
## Real Godot 4.6.3 math/geometry checks. These are not device or visual approval.
const COURSES = preload("res://scripts/games/kart_reference_courses.gd")
const RULES = preload("res://scripts/games/kart_reference_rules.gd")
const PRECISION = preload("res://scripts/games/kart_precision_jump.gd")
const LOOP = preload("res://scripts/games/kart_physical_loop.gd")
var failures: Array[String] = []
var checks: int = 0

class StraightWorld extends RefCounted:
	var length: float = 10000.0
	func frame(_distance: float) -> Basis:
		return Basis.IDENTITY
	func position_at(distance: float, lateral: float = 0.0) -> Vector3:
		return Vector3(lateral, 0.0, -distance)
	func reset_transform(distance: float, lateral: float = 0.0) -> Transform3D:
		return Transform3D(Basis.IDENTITY, position_at(distance, lateral))


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		push_error(message)


func _run() -> void:
	_check(Engine.get_version_info().string.begins_with("4.6.3"), "Required runtime: Godot 4.6.3")
	for id: String in COURSES.IDS:
		var plan: Dictionary = COURSES.plan(id)
		var curve: Curve3D = plan.curve
		_check(curve.get_baked_length() > 1000.0, id + ": complete circuit length")
		_check(curve.sample_baked(0).distance_to(curve.sample_baked(curve.get_baked_length())) < 0.20, id + ": continuous circuit closure")
		_check(plan.checkpoints.size() == 8, id + ": eight ordered checkpoint sectors")
		for area: Dictionary in COURSES.reserved_ranges(id):
			_check(area.has("kind") and not str(area.kind).is_empty() and float(area.end) > float(area.start), id + ": complete item-zone hazard contract")
		var previous_end: float = 0.0
		for section: Dictionary in plan.sections:
			_check(absf(float(section.start) - previous_end) < 0.1, id + ": no unassigned interval before " + str(section.id))
			_check(float(section.end) > float(section.start), id + ": positive section length " + str(section.id))
			previous_end = float(section.end)
		_check(absf(previous_end - float(plan.length)) < 0.1, id + ": sections cover complete lap")
		for fraction: float in [0.0, 0.1, 0.25, 0.5, 0.75, 0.95]:
			_check(COURSES.width_at(id, float(plan.length) * fraction) >= 13.0, id + ": safe authored road width")
		print("[ReferenceCourse] %s %.3fm sections=%d" % [id, curve.get_baked_length(), plan.sections.size()])
	var mine: Dictionary = COURSES.plan("tiefenrausch")
	var speed: Dictionary = mine.speed_zone
	_check(float(speed.full_end) - float(speed.full_start) >= 300.0, "x5 interval has real settling distance")
	_check(float(speed.runout_end) - float(speed.runout_start) >= 690.0, "runout has a full braking corridor")
	_check(absf(LOOP.advance_of(mine.loop) - float(mine.loop.route_advance)) < 0.5, "Loop joins consume exactly the reserved base route")
	_test_spatial_jump()
	_test_hazards()
	_test_loop_entry(mine.loop)
	_test_loop(mine.loop)
	var report: Dictionary = {"engine": Engine.get_version_info().string, "checks": checks,
		"failures": failures, "passed": failures.is_empty(), "device_measured": false}
	print("[ReferenceQuality] " + JSON.stringify(report))
	print("[ReferenceQuality] PASS" if failures.is_empty() else "[ReferenceQuality] FAIL")
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--report="):
			var path: String = arg.trim_prefix("--report=")
			DirAccess.make_dir_recursive_absolute(path.get_base_dir())
			var file := FileAccess.open(path, FileAccess.WRITE)
			if file != null:
				file.store_string(JSON.stringify(report, "\t"))
	quit(0 if failures.is_empty() else 1)


func _test_spatial_jump() -> void:
	var kicker: Dictionary = COURSES.plan("tiefenrausch").precision_jump
	var flat := Transform3D(Basis.IDENTITY, Vector3(0, 0, -51.5))
	for input: Vector3 in [Vector3(0, 0, -44), Vector3(0, 0, -18), Vector3(0, 0, -78), Vector3(12, 0, -44)]:
		var origin := Vector3(0, 4.5, 0)
		var velocity: Vector3 = PRECISION.spatial_launch_velocity(input, Basis.IDENTITY, kicker)
		for tilt: float in [0.0, 0.08, -0.06]:
			var landing := Transform3D(Basis(Vector3.RIGHT, tilt), flat.origin)
			var predicted: Dictionary = PRECISION.spatial_prediction(origin, velocity, 18.0, landing, 5.4, 15.5)
			_check(float(predicted.time) > 0.0, "Ballistic landing plane has a descending intersection")
			# Independent fine-step integration measures the exact crossing plane,
			# rather than comparing the predictor with its own helper function.
			var p: Vector3 = origin
			var v: Vector3 = velocity
			var before: Vector3 = p
			var dt: float = 0.0005
			var steps: int = 0
			while landing.basis.y.dot(p - landing.origin) >= 0.0 and steps < 20000:
				before = p
				p += v * dt
				v.y -= 18.0 * dt
				steps += 1
			var a: float = landing.basis.y.dot(before - landing.origin)
			var b: float = landing.basis.y.dot(p - landing.origin)
			var measured: Vector3 = before.lerp(p, a / maxf(0.000001, a - b))
			_check(measured.distance_to(predicted.position) < 0.06, "3D predictor matches independent flight including landing inclination")
	var good: Dictionary = PRECISION.spatial_prediction(Vector3(0,4.5,0), PRECISION.spatial_launch_velocity(Vector3(0,0,-44), Basis.IDENTITY, kicker), 18, flat, 5.4, 15.5)
	_check(bool(good.reachable), "Valid aligned approach is reachable")
	var side: Dictionary = PRECISION.spatial_prediction(Vector3(0,4.5,0), PRECISION.spatial_launch_velocity(Vector3(12,0,-44), Basis.IDENTITY, kicker), 18, flat, 5.4, 15.5)
	_check(str(side.classification) == PRECISION.LANDING_SIDE, "Sideways miss is not reported green")
	var short: Dictionary = PRECISION.spatial_prediction(Vector3(0,4.5,0), PRECISION.spatial_launch_velocity(Vector3(0,0,-18), Basis.IDENTITY, kicker), 18, flat, 5.4, 15.5)
	_check(str(short.classification) == PRECISION.LANDING_SHORT, "Too-short approach is classified")
	var long: Dictionary = PRECISION.spatial_prediction(Vector3(0,4.5,0), PRECISION.spatial_launch_velocity(Vector3(0,0,-78), Basis.IDENTITY, kicker), 18, flat, 5.4, 15.5)
	_check(str(long.classification) == PRECISION.LANDING_LONG, "Too-fast approach is classified")
	var inverse: float = PRECISION.speed_for_distance(1800.0, kicker)
	_check(inverse > 80.0 and absf(PRECISION.landing_distance(inverse, kicker) - 1800.0) < 0.01, "Inverse jump solver has no stale 80m/s cap")


func _test_hazards() -> void:
	var apex: Dictionary = COURSES.plan("apex_lagune")
	for tick in range(720):
		var active: int = 0
		var clear: int = 0
		for lane in range(3):
			var phase: Dictionary = RULES.water_state(apex.water_window, float(tick) * 0.01, lane)
			active += 1 if phase.active else 0
			clear += 1 if not phase.active else 0
		_check(active <= 1 and clear >= 2, "Water window always leaves safe lanes")
	_check(RULES.swept_contact(Vector3(-5,0,0), Vector3(5,0,0), Vector3.ZERO, Vector3.ZERO, Vector3.ONE), "Swept contact detects a fast crossing")
	_check(not RULES.swept_contact(Vector3(-5,3,0), Vector3(5,3,0), Vector3.ZERO, Vector3.ZERO, Vector3.ONE), "Clean high jump is not a shark collision")
	_check(RULES.swept_contact(Vector3.ZERO, Vector3.ZERO, Vector3(0,-5,0), Vector3(0,5,0), Vector3.ONE), "Moving shark contact uses shark motion")
	_check(RULES.ring_crossing(Vector3(0,0,5), Vector3(0,0,-5), Transform3D.IDENTITY, 5.0), "Successful ring crossing is spatial")
	_check(not RULES.ring_crossing(Vector3(6,0,5), Vector3(6,0,-5), Transform3D.IDENTITY, 5.0), "Outside ring does not count")
	_check(not RULES.ring_crossing(Vector3(0,0,-5), Vector3(0,0,5), Transform3D.IDENTITY, 5.0), "Backward passage does not count")
	_check(float(apex.shark_bay.respawn) > float(apex.shark_bay.gap_end) + 20.0, "Shark reset lies beyond the attack corridor")
	_check(RULES.simulation_step(280.0) * 280.0 <= RULES.MAX_SPATIAL_STEP_M + 0.001, "High-speed tick stays within sweep budget")


func _test_loop_entry(layout: Dictionary) -> void:
	var world := StraightWorld.new()
	var start: float = float(layout.start)
	for velocity: float in [20.0, 90.0, 240.0]:
		for dt: float in [1.0/120.0, 1.0/60.0, 1.0/30.0, 0.1]:
			var lead: float = velocity * dt * 0.37
			var from: Vector3 = world.position_at(start - lead, 2.2)
			var to: Vector3 = from + Vector3.FORWARD * velocity * dt
			var hit: Dictionary = LOOP.entry_crossing(world, layout, from, to)
			_check(not hit.is_empty(), "Ground-to-loop sweep detects the actual plane even in a 100ms frame")
			_check(absf(float(hit.fraction) - 0.37) < 0.001, "Entry consumes only the true pre-contact fraction")
			_check(absf(float(hit.lateral) - 2.2) < 0.001, "Loop entry retains the actual steering lane")
			_check(hit.point.distance_to(world.position_at(start, 2.2)) < 0.001, "The transition point is on the physical deck entry")
			var state = LOOP.new()
			state.enter(layout, velocity, start, float(hit.lateral))
			state.advance(world, dt * (1.0 - float(hit.fraction)), 0.0, 0.0, true)
			_check(absf(lead + float(state._distance_along) - velocity * dt) < 0.02,
				"Road and loop consume one elapsed frame without a skipped or duplicate step")
	_check(LOOP.entry_crossing(world, layout, world.position_at(start + 2.0), world.position_at(start - 2.0)).is_empty(), "Reverse motion cannot enter a forward loop")
	_check(LOOP.entry_crossing(world, layout, world.position_at(start - 4.0), world.position_at(start - 1.0)).is_empty(), "A kart before the plane is never pulled into the loop")


func _test_loop(layout: Dictionary) -> void:
	var world := StraightWorld.new()
	var state = LOOP.new()
	state.enter(layout, 240.0, float(layout.start))
	var previous: Vector3 = LOOP.point(world, layout, 0.0)
	var previous_progress: float = 0.0
	var upside_down: bool = false
	var measured_length: float = 0.0
	var steps: int = 0
	while state.active and steps < 10000:
		var transform: Transform3D = state.advance(world, 1.0 / 240.0, 0.0, 0.0, true)
		_check(transform.basis.is_finite() and absf(transform.basis.determinant() - 1.0) < 0.001, "Loop orientation stays orthonormal")
		_check(state.progress >= previous_progress, "Loop progression cannot skip or reverse")
		var step: float = transform.origin.distance_to(previous)
		_check(step < 1.5, "Loop advances continuously at measured speed")
		measured_length += step
		upside_down = upside_down or transform.basis.y.dot(Vector3.UP) < -0.98
		previous = transform.origin
		previous_progress = state.progress
		steps += 1
	_check(not state.failed and state.progress == 1.0 and upside_down, "Full 360-degree traversal reaches the exit")
	_check(LOOP.point(world, layout, 1.0).distance_to(world.position_at(float(layout.start) + LOOP.advance_of(layout))) < 0.01, "Loop exits continuously on the real route")
	_check(measured_length > TAU * float(layout.radius), "Full path includes approach, complete circle and return")
	var failed = LOOP.new()
	failed.enter(layout, 3.0, float(layout.start))
	failed.advance(world, 1.0/60.0, 0.0, 1.0, false)
	_check(failed.failed and not failed.active, "Insufficient loop momentum has an explicit failure state")
	print("[ReferenceLoop] actual_path=%.3fm ticks=%d upside_down=%s" % [measured_length, steps, upside_down])
