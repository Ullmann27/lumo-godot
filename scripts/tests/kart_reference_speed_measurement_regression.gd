extends SceneTree
## Calls the production displacement meter with explicit contact histories.
## This is a measurement-rule regression, not a played race or device test.
const RUNTIME = preload("res://scripts/games/kart_reference_runtime.gd")
const RULES = preload("res://scripts/games/kart_reference_rules.gd")
var checks: int = 0
var failures: Array[String] = []

class MeterWorld extends Node3D:
	var length: float = 10000.0
	var ramp_active: bool = false
	var dive_multiplier: float = 1.0
	func frame(_distance: float) -> Basis:
		return Basis.IDENTITY
	func ramp_height(_distance: float) -> float:
		return 3.0 if ramp_active else 0.0
	func ramp_pitch(_distance: float) -> float:
		return 0.3 if ramp_active else 0.0
	func dive_factor(_distance: float) -> float:
		return dive_multiplier

class MeterGame extends RefCounted:
	var player: Node3D
	var kart_factors: Dictionary = {}
	var physical_velocity: Vector3 = Vector3.ZERO
	var speed: float = 0.0
	var elapsed: float = 0.0
	var previous_road_distance: float = 100.0
	var boost_time: float = 0.0
	var hit_timer: float = 0.0
	var steering: float = 0.0
	var airborne: bool = false
	var gameplay_factor: float = 1.0
	var rival_contact_timer: float = 0.0
	var landing_settle: float = 0.0
	var drifting: bool = false
	var brake: float = 0.0
	var control_brake: float = 0.0
	func _gameplay_speed_factor() -> float:
		return gameplay_factor


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, detail: String) -> void:
	checks += 1
	if not condition:
		failures.append(detail)
		printerr("[ReferenceSpeedMeasurement] FAIL ", detail)


func _fixture() -> Dictionary:
	var world := MeterWorld.new()
	root.add_child(world)
	world.set_meta(RULES.META, {"speed_zone": {"start": 2000.0, "full_start": 2050.0,
		"full_end": 2900.0, "end": 3100.0, "runout_start": 2950.0,
		"runout_end": 3100.0, "factor": 5.0}})
	var runtime := RUNTIME.new()
	world.add_child(runtime)
	runtime.world = world
	runtime.course = RULES.data(world)
	var game := MeterGame.new()
	game.player = Node3D.new()
	world.add_child(game.player)
	game.speed = RULES.reference_speed(game.kart_factors)
	runtime._measure(game, 1.0 / 60.0)
	return {"world": world, "runtime": runtime, "game": game}


func _advance(fixture: Dictionary, delta: float, metres_per_second: float,
		vertical_mps: float = 0.0) -> void:
	var game: MeterGame = fixture.game
	game.physical_velocity = Vector3(0.0, vertical_mps, -metres_per_second)
	game.player.position += game.physical_velocity * delta
	game.previous_road_distance += metres_per_second * delta
	game.elapsed += delta
	fixture.runtime._measure(game, delta)


func _run() -> void:
	_check(Engine.get_version_info().string.begins_with("4.6.3"), "Pinned Godot 4.6.3")
	for step: float in [1.0 / 30.0, 1.0 / 60.0, 1.0 / 120.0, 0.1]:
		_test_coasting_transient(step)
		_test_gameplay_modifier(step, 1.01370439433136)
		_test_gameplay_modifier(step, 0.99)
	_test_ramp_exclusion()
	_test_transient_exclusions()
	print("[ReferenceSpeedMeasurement] ", "PASS" if failures.is_empty() else "FAIL",
		" checks=", checks, " failures=", JSON.stringify(failures))
	quit(0 if failures.is_empty() else 1)


func _test_coasting_transient(step: float) -> void:
	var fixture: Dictionary = _fixture()
	var game: MeterGame = fixture.game
	var runtime: Variant = fixture.runtime
	var normal: float = game.speed
	# The drive target has already returned to ordinary speed, but the real
	# contact velocity still contains the exponentially decaying turbo tail.
	for tick in range(ceili(2.0 / step)):
		var coasting: float = normal + 2.0 * exp(-18.0 * float(tick) * step)
		_advance(fixture, step, coasting)
	_check(runtime.measured_normal_mps > normal - 0.02,
		"Steady ordinary travel supplies a measured reference at dt=" + str(step))
	_check(runtime.measured_normal_mps < normal + 0.02,
		"Turbo contact-velocity tail cannot inflate the normal reference at dt=" + str(step))
	_check(runtime._reference_samples >= 10,
		"Normal reference has actual accepted movement samples at dt=" + str(step))
	# Enter the actual configured measurement interval without counting the
	# explicit fixture placement as movement, then drive a real x5 displacement.
	game.previous_road_distance = 2100.0
	runtime.previous_sample_valid = false
	runtime._measure(game, step)
	game.speed = normal * 5.0
	for _tick in range(ceili(0.75 / step)):
		_advance(fixture, step, normal * 5.0)
	_check(absf(runtime.measured_peak_mps - normal * 5.0) < 0.02,
		"Peak uses measured displacement rather than the target at dt=" + str(step))
	_check(runtime.measured_peak_ratio >= 4.97 and runtime.measured_peak_ratio <= 5.03,
		"Settled reference preserves the strict real x5 ratio at dt=" + str(step))
	fixture.world.free()


func _test_gameplay_modifier(step: float, modifier: float) -> void:
	var fixture: Dictionary = _fixture()
	var game: MeterGame = fixture.game
	var runtime: Variant = fixture.runtime
	var normal: float = game.speed
	game.gameplay_factor = modifier
	game.speed = normal * modifier
	for _tick in range(ceili(2.0 / step)):
		_advance(fixture, step, game.speed)
	_check(runtime.measured_normal_mps == 0.0 and runtime._reference_samples == 0,
		"A gameplay modifier without a boost timer cannot supply the ordinary reference: " + str(modifier) + " dt=" + str(step))
	game.gameplay_factor = 1.0
	game.speed = normal
	for _tick in range(ceili(2.0 / step)):
		_advance(fixture, step, normal)
	_check(absf(runtime.measured_normal_mps - normal) < 0.02,
		"Unassisted real movement supplies the reference after the modifier ends: " + str(modifier) + " dt=" + str(step))
	game.previous_road_distance = 2100.0
	runtime.previous_sample_valid = false
	runtime._measure(game, step)
	game.speed = normal * 5.0
	for _tick in range(ceili(0.75 / step)):
		_advance(fixture, step, game.speed)
	_check(runtime.measured_peak_ratio >= 4.97 and runtime.measured_peak_ratio <= 5.03,
		"Modifier exclusion keeps the actual x5 quotient strict: " + str(modifier) + " dt=" + str(step))
	fixture.world.free()


func _test_ramp_exclusion() -> void:
	var fixture: Dictionary = _fixture()
	var world: MeterWorld = fixture.world
	var game: MeterGame = fixture.game
	var runtime: Variant = fixture.runtime
	world.ramp_active = true
	for _tick in range(90):
		_advance(fixture, 1.0 / 60.0, game.speed, game.speed * 0.3)
	_check(runtime.measured_normal_mps == 0.0 and runtime._reference_samples == 0,
		"An authored ramp is not ordinary level road even when its base road frame is flat")
	world.ramp_active = false
	runtime.previous_sample_valid = false
	game.player.position.y = 0.035
	runtime._measure(game, 1.0 / 60.0)
	for _tick in range(120):
		_advance(fixture, 1.0 / 60.0, game.speed)
	_check(absf(runtime.measured_normal_mps - game.speed) < 0.02,
		"Returning to ordinary ground establishes a clean reference")
	fixture.world.free()


func _test_transient_exclusions() -> void:
	for field: String in ["rival_contact_timer", "landing_settle", "drifting", "brake", "control_brake"]:
		var fixture: Dictionary = _fixture()
		var game: MeterGame = fixture.game
		var runtime: Variant = fixture.runtime
		game.set(field, true if field == "drifting" else 0.2)
		for _tick in range(120):
			_advance(fixture, 1.0 / 60.0, game.speed)
		_check(runtime.measured_normal_mps == 0.0 and runtime._reference_samples == 0,
			field + ": transient input or contact cannot establish ordinary speed")
		game.set(field, false if field == "drifting" else 0.0)
		for _tick in range(120):
			_advance(fixture, 1.0 / 60.0, game.speed)
		_check(absf(runtime.measured_normal_mps - game.speed) < 0.02,
			field + ": ordinary settled movement establishes a clean reference")
		fixture.world.free()
	var fixture: Dictionary = _fixture()
	var world: MeterWorld = fixture.world
	var game: MeterGame = fixture.game
	world.dive_multiplier = 1.01
	for _tick in range(120):
		_advance(fixture, 1.0 / 60.0, game.speed)
	_check(fixture.runtime.measured_normal_mps == 0.0,
		"A dive multiplier cannot supply the ordinary reference")
	fixture.world.free()
