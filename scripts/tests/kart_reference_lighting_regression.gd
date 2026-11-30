extends SceneTree
## Component checks with real Environment/light resources and authored tunnel
## intervals. This checks grade continuity, not final rendering or readability.
const LIGHTING = preload("res://scripts/games/kart_reference_lighting.gd")
const PROFILE = preload("res://scripts/games/kart_reference_light_profile.gd")
const COURSES = preload("res://scripts/games/kart_reference_courses.gd")
var checks: int = 0
var failures: int = 0


func _initialize() -> void:
	var course: Dictionary = COURSES.plan("tiefenrausch")
	var ranges: Dictionary = LIGHTING.transition_ranges(course)
	_check(LIGHTING.transition_ranges(COURSES.plan("apex_lagune")).is_empty(), "Apex daylight grade stays independent")
	_check(absf(float(ranges.entry_start) - 180.0) < 0.001, "entry follows the actual tunnel")
	_check(float(ranges.entry_end) - float(ranges.entry_start) >= 120.0, "entry gives more than two seconds at normal top speed")
	_check(float(ranges.exit_end) - float(ranges.exit_start) >= 180.0, "daylight recovery spans the physical exit")
	_check(not LIGHTING.shadow_enabled(true) and LIGHTING.shadow_enabled(false), "LOW preserves its zero dynamic-shadow budget")
	for sample: float in [0.0, float(ranges.entry_start), float(ranges.exit_end), float(course.length) - 1.0]:
		_check(LIGHTING.target_weight(ranges, sample) < 0.00001, "exterior stays daylight")
	for sample: float in [float(ranges.entry_end), 1000.0, 1400.0, 2400.0, 3000.0, float(ranges.exit_start)]:
		_check(LIGHTING.target_weight(ranges, sample) > 0.99999, "spiral, jump, x5, loop and runout keep one cave grade")
	for boundary: float in [float(ranges.entry_start), float(ranges.entry_end), float(ranges.exit_start), float(ranges.exit_end)]:
		_check(absf(LIGHTING.target_weight(ranges, boundary - 0.1) - LIGHTING.target_weight(ranges, boundary + 0.1)) < 0.00001,
			"portal grade has no boundary jump")
	for sample: float in [220.0, 1400.0, float(ranges.exit_end) - 35.0]:
		_check(absf(LIGHTING.target_weight(ranges, sample) - LIGHTING.target_weight(ranges, sample + float(course.length))) < 0.00001,
			"second lap uses the same light state")
	var reference: float = LIGHTING.advance_weight(0.0, 1.0, 0.6)
	for hz: int in [30, 60, 120]:
		var accumulated: float = 0.0
		for step in range(int(float(hz) * 0.6)):
			accumulated = LIGHTING.advance_weight(accumulated, 1.0, 1.0 / float(hz))
		_check(absf(accumulated - reference) < 0.000001, "light adaptation is time-based at %d Hz" % hz)
	_check(LIGHTING.advance_weight(0.3, 0.9, 0.0) == 0.3, "no time means no temporal adaptation")
	var world := Node3D.new()
	world.set_meta(&"reference_course", course)
	_check(not LIGHTING.prepare(world), "geometry-only world receives no invented environment")
	var environment := WorldEnvironment.new()
	environment.name = "ReferenceEnvironment"
	environment.environment = Environment.new()
	environment.environment.ambient_light_color = Color("9cbaca")
	environment.environment.ambient_light_energy = 0.30
	environment.environment.fog_density = 0.00044
	environment.environment.fog_light_color = Color("36576c")
	environment.environment.tonemap_exposure = 0.92
	world.add_child(environment)
	var sun := DirectionalLight3D.new()
	sun.name = "ReferenceSun"
	sun.light_energy = 0.64
	world.add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.name = "ReferenceSkyFill"
	fill.light_energy = 0.08
	world.add_child(fill)
	_check(LIGHTING.prepare(world), "one real environment is bound")
	_check(world.get_child_count() == 3, "preparation creates no duplicate light or environment")
	LIGHTING.update(world, 1500.0, 1.0 / 60.0)
	_check(is_equal_approx(sun.light_energy, PROFILE.CAVE_SUN_ENERGY), "capture positioned inside begins with cave light")
	_check(environment.environment.ambient_light_energy >= 0.60, "cave retains a neutral diffuse-light floor for all road orientations")
	_check((-fill.basis.z).dot(Vector3.UP) > 0.5, "bounded cave bounce illuminates the downward-facing loop crown")
	_check(LIGHTING.prepare(world), "preparation is idempotent")
	LIGHTING.update(world, 1510.0, 1.0 / 60.0)
	_check(is_equal_approx(sun.light_energy, PROFILE.CAVE_SUN_ENERGY), "rebinding does not redefine daylight from a cave frame")
	LIGHTING.update(world, 40.0, 1.0 / 60.0)
	_check(is_equal_approx(sun.light_energy, 0.64), "rescue into daylight grades the destination immediately")
	_check(is_equal_approx(environment.environment.tonemap_exposure, 0.92), "rescue restores the original exposure")
	LIGHTING.update(world, 1500.0 + float(course.length), 1.0 / 60.0)
	_check(is_equal_approx(sun.light_energy, PROFILE.CAVE_SUN_ENERGY), "lap-two cave fixture is correct")
	world.free()
	for low_detail: bool in [true, false]:
		var profile_world := Node3D.new()
		var profile: Dictionary = PROFILE.create(profile_world, true, low_detail)
		_check(profile_world.get_child_count() == 3, "profile creates one environment and two lights")
		_check(bool(profile.sun.shadow_enabled) == (not low_detail), "LOW has no directional shadow source")
		_check(not bool(profile.fill.shadow_enabled), "cave bounce does not add a shadow pass")
		var day_rotation: Vector3 = profile.fill.rotation_degrees
		PROFILE.apply(profile, 1.0)
		_check((-profile.fill.basis.z).dot(Vector3.UP) > 0.5, "actual profile supports the lower lighting hemisphere")
		PROFILE.apply(profile, 0.0)
		_check(profile.fill.rotation_degrees.distance_to(day_rotation) < 0.001, "daylight restores the exterior fill direction")
		_check(is_equal_approx(profile.environment.fog_sky_affect, 0.0), "thin distance fog does not replace the visible sky")
		profile_world.free()
	var report: Dictionary = {"status": "LIGHTING_COMPONENT_RULES_NOT_RENDER_ACCEPTANCE", "checks": checks,
		"failures": failures, "passed": failures == 0, "engine": Engine.get_version_info().string,
		"visual_acceptance": false, "device_measurement": false, "ranges": ranges}
	var output: String = "/tmp/lumo-lighting-transition.json"
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--report="):
			output = argument.trim_prefix("--report=")
	var file := FileAccess.open(output, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(report, "\t"))
	print("REFERENCE_LIGHTING_REGRESSION ", JSON.stringify(report))
	quit(0 if failures == 0 else 1)


func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(label)
