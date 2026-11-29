extends SceneTree
## Exercises the production rival controller with real Godot vectors and its
## shared predictor. No scene, renderer, device or full-race approval is implied.
const RIVALS = preload("res://scripts/games/kart_reference_rivals.gd")
const RULES = preload("res://scripts/games/kart_reference_rules.gd")
const CRAFT = preload("res://scripts/games/kart_rival_racecraft.gd")
const PRECISION = preload("res://scripts/games/kart_precision_jump.gd")
const LOOP = preload("res://scripts/games/kart_physical_loop.gd")
var checks: int = 0
var failures: Array[String] = []

class TestWorld extends Node3D:
	var length: float = 3000.0
	var loop_layout: Dictionary = {}
	var slope: float = 0.0
	func frame(_distance: float) -> Basis:
		return Basis(Vector3.RIGHT, slope)
	func position_at(distance: float, lateral: float = 0.0) -> Vector3:
		return frame(distance) * Vector3(lateral, 0.0, -distance)
	func road_width_at(_distance: float) -> float:
		return 16.0
	func sample_road(position: Vector3, _hint: float = -1.0) -> Dictionary:
		var p: Vector3 = frame(0.0).inverse() * position
		return {"distance": -p.z, "lateral": p.x,
			"height": position_at(-p.z).y, "basis": frame(-p.z)}
	func reset_transform(distance: float, lateral: float = 0.0) -> Transform3D:
		return Transform3D(frame(distance), position_at(distance, lateral) + Vector3.UP * 0.035)

class TestKart extends Node3D:
	var kart_style: String = "comet"
	var motion_speed: float = 44.0
	func set_motion(speed: float, _steer: float, _boost: bool, _drift: bool) -> void:
		motion_speed = speed

class TestGame extends Node:
	var world: TestWorld
	var opponents: Array[Node3D] = []
	var opponent_distances: Array[float] = [99.0]
	var opponent_lanes: Array[float] = [0.0]
	var opponent_headings: Array[float] = [0.0]
	var opponent_stuns: Array[float] = [0.0]
	var track_length: float = 3000.0
	var difficulty: String = "flott"
	var player := Node3D.new()
	var reference_runtime: Node3D
	var elapsed: float = 0.0
	func _update_rival_item_tactics(_index: int, _relative: Vector3, _delta: float) -> void:
		pass
	func _heading(_distance: float) -> float:
		return 0.0


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures.append(description)
		push_error(description)


func _fixture(slope: float = 0.0) -> TestGame:
	var game := TestGame.new()
	root.add_child(game)
	game.world = TestWorld.new()
	game.world.slope = slope
	game.add_child(game.world)
	game.add_child(game.player)
	var kart := TestKart.new()
	game.add_child(kart)
	game.opponents.append(kart)
	var kicker: Dictionary = {"start": 80.0, "take_off": 100.0, "height": 4.5,
		"angle": deg_to_rad(20.0), "flight_gravity": 18.0, "landing_min": 36.0,
		"landing_max": 67.0, "landing_half_width": 5.4, "precision_jump": true,
		"spatial_jump": true, "max_lift": 10000.0}
	game.world.set_meta(RULES.META, {"precision_jump": kicker})
	return game


func _run() -> void:
	# Different fixed steps and a genuine hitch must preserve the whole
	# trajectory, including the remaining fraction of the take-off tick.
	for step: float in [1.0 / 30.0, 1.0 / 60.0, 1.0 / 120.0, 0.16]:
		for tilt: float in [0.0, 0.08, -0.06]:
			_test_flight(step, tilt, Vector3(0, 0, -36), PRECISION.LANDING_ZONE)
	_test_flight(1.0 / 60.0, 0.0, Vector3(0, 0, -15), PRECISION.LANDING_SHORT)
	_test_flight(1.0 / 30.0, 0.0, Vector3(0, 0, -70), PRECISION.LANDING_LONG)
	_test_flight(1.0 / 120.0, 0.0, Vector3(12, 0, -36), PRECISION.LANDING_SIDE)
	_test_physical_lip()
	_test_authoritative_road_contact()
	_test_planning()
	_test_loop_guard()
	_test_visible_cues()
	print("[ReferenceRivals] ", "PASS" if failures.is_empty() else "FAIL", " checks=", checks,
		" failures=", JSON.stringify(failures))
	quit(0 if failures.is_empty() else 1)


func _test_flight(step: float, slope: float, velocity: Vector3, expected: String) -> void:
	var game: TestGame = _fixture(slope)
	var kart: Node3D = game.opponents[0]
	var kicker: Dictionary = RULES.data(game.world).precision_jump
	_check(not RIVALS.advance_spatial_flight(game, 0, step), "A grounded kart has no flight owner")
	# Start half a tick before the physical lip; a correct launch consumes
	# exactly half of this tick as airborne time.
	var lip: Vector3 = game.world.position_at(100.0)
	kart.position = lip - velocity * step * 0.5 + Vector3.UP * 4.535
	game.opponent_distances[0] = 100.0 - absf(velocity.z) * step * 0.5
	RIVALS.update_before_drive(game, 0, step)
	kart.position += velocity * step
	game.opponent_distances[0] += absf(velocity.z) * step
	_check(RIVALS.prepare_spatial_launch(game, 0, kicker, step), "Physical lip starts spatial flight")
	var state: Dictionary = kart.get_meta(RIVALS.STATE_KEY, {})
	if state.is_empty():
		game.free()
		return
	_check(absf(float(state.elapsed) - step * 0.5) < 0.00001, "Take-off consumes only actual airborne tick fraction")
	var launch: Vector3 = state.origin
	var launch_velocity: Vector3 = PRECISION.spatial_launch_velocity(velocity, game.world.frame(100.0), kicker)
	var expected_now: Vector3 = launch + launch_velocity * (step * 0.5) + Vector3.DOWN * 9.0 * pow(step * 0.5, 2)
	_check(kart.position.distance_to(expected_now) < 0.0001, "First flight point uses the actual displacement velocity")
	var ticks: int = 0
	while bool(state.active) and ticks < 2000:
		RIVALS.advance_spatial_flight(game, 0, step)
		game.elapsed += step
		ticks += 1
	_check(not state.active, "Flight terminates at real landing or explicit miss")
	_check(str(kart.get_meta(&"lumo_flight_result", "")) == expected, "Actual flight classifies " + expected)
	_check(float(kart.get_meta(&"reference_forecast_error_m", INF)) < 0.002,
		"Unchanged input reaches its forecast independently of tick duration")
	if expected == PRECISION.LANDING_ZONE:
		_check(int(kart.get_meta(&"lumo_flight_rescues", 0)) == 0, "Successful flight requires no rescue")
	else:
		_check(int(kart.get_meta(&"lumo_flight_rescues", 0)) == 1, "Miss produces one explicit rescue")
		_check(float(game.opponent_distances[0]) >= 179.0 and game.opponent_stuns[0] > 0.0,
			"Miss resumes beyond the gap with a real time penalty")
	_check(not RIVALS.advance_spatial_flight(game, 0, step), "Completed flight releases its controller")
	game.free()


func _test_authoritative_road_contact() -> void:
	var game: TestGame = _fixture()
	# A bank/ramp reprojection can differ from the last progress accumulator.
	# Actual road contact, not the stale accumulator, owns approach decisions.
	game.opponent_distances[0] = 125.0
	game.opponents[0].position = game.world.position_at(99.0) + Vector3.UP * 4.535
	var contact: Dictionary = game.world.sample_road(game.opponents[0].position, 125.0)
	var plan: Dictionary = RIVALS.update_before_drive(game, 0, 1.0 / 60.0, contact)
	_check(not plan.kicker.is_empty(), "Actual road contact keeps the physical lip armed despite stale progress")
	var before: Dictionary = game.opponents[0].get_meta(RIVALS.BEFORE_KEY)
	_check(absf(float(before.distance) - 99.0) < 0.001 and float(before.progress) == 125.0,
		"Physical contact and cumulative lap credit retain distinct meanings")
	game.free()


func _test_visible_cues() -> void:
	var game: TestGame = _fixture()
	var kart: Node3D = game.opponents[0]
	var course: Dictionary = RULES.data(game.world)
	course.water_window = {"start": 380.0, "plane": 400.0, "end": 430.0,
		"warning_start": 300.0, "cycle": 7.2, "warn_s": 1.5, "active_s": 1.7,
		"recover_s": 1.0, "lane_centres": [-4.5, 0.0, 4.5]}
	game.opponent_distances[0] = 299.0
	kart.position = game.world.position_at(299.0)
	var plan: Dictionary = RIVALS.update_before_drive(game, 0, 1.0 / 60.0)
	_check(not is_finite(float(plan.lane)), "Water cue cannot influence a rival before its visible warning approach")
	game.opponent_distances[0] = 320.0
	kart.position = game.world.position_at(320.0)
	plan = RIVALS.update_before_drive(game, 0, 1.0 / 60.0)
	_check(is_equal_approx(float(plan.lane), 4.5), "Visible green arrow supplies the safe water lane")
	var blocker := TestKart.new()
	game.add_child(blocker)
	blocker.position = game.world.position_at(330.0, 4.5)
	game.opponents.append(blocker)
	plan = RIVALS.update_before_drive(game, 0, 1.0 / 60.0)
	_check(is_zero_approx(float(plan.lane)) and is_finite(float(plan.speed)), "An occupied green lane causes braking, not a forced side collision")
	blocker.position.y += 12.0
	plan = RIVALS.update_before_drive(game, 0, 1.0 / 60.0)
	_check(is_equal_approx(float(plan.lane), 4.5), "Traffic on another deck cannot block the visible water lane")
	game.opponent_distances[0] = 399.0
	kart.position = game.world.position_at(399.0)
	plan = RIVALS.update_before_drive(game, 0, 1.0 / 60.0)
	_check(is_zero_approx(float(plan.lane)) and is_zero_approx(float(plan.speed)), "Late warning brakes in the actual lane without teleporting sideways")
	course.fork = {"start": 500.0, "end": 740.0, "divider": 0.8, "safe_lane": 5.2, "fast_lane": -5.2}
	game.opponent_distances[0] = 450.0
	kart.position = game.world.position_at(450.0)
	game.difficulty = "gemuetlich"
	plan = RIVALS.update_before_drive(game, 0, 1.0 / 60.0)
	_check(is_equal_approx(float(plan.lane), 5.2), "Beginner chooses the signed broad harbor approach")
	game.opponent_distances[0] = 510.0
	game.opponent_lanes[0] = -5.2
	kart.position = game.world.position_at(510.0, -5.2)
	plan = RIVALS.update_before_drive(game, 0, 1.0 / 60.0)
	_check(is_equal_approx(float(plan.lane), -5.2), "A route already reached is kept on its side of the island")
	course.shark_bay = {"warning_start": 10.0, "take_off": 100.0, "respawn": 180.0,
		"prepare_s": 1.3, "warn_s": 1.7, "active_s": 1.0, "recover_s": 3.2, "cycle": 7.2}
	game.opponent_distances[0] = 70.0
	game.opponent_lanes[0] = 0.0
	kart.position = game.world.position_at(70.0)
	game.elapsed = 0.0
	plan = RIVALS.update_before_drive(game, 0, 1.0 / 60.0)
	var launch_target: float = float(plan.speed)
	_check(not bool(kart.get_meta(RIVALS.SHARK_WAIT_KEY, false)), "A still-safe shark cue does not read hidden future attack timing")
	game.elapsed = 1.6
	plan = RIVALS.update_before_drive(game, 0, 1.0 / 60.0)
	_check(float(plan.speed) < launch_target and bool(kart.get_meta(RIVALS.SHARK_WAIT_KEY, false)), "Visible shark warning brakes before a usable acceleration run-up")
	game.elapsed = 4.2
	plan = RIVALS.update_before_drive(game, 0, 1.0 / 60.0)
	_check(is_equal_approx(float(plan.speed), launch_target), "Visible shark recovery releases the real drivetrain for take-off")
	game.free()


func _test_loop_guard() -> void:
	var game: TestGame = _fixture()
	var kart: Node3D = game.opponents[0]
	var layout: Dictionary = {"mandatory": true, "start": 600.0, "lane": 0.0,
		"fail_distance": 350.0, "fail_lane": 0.0, "min_entry_speed": 70.0,
		"entry_window": 20.0, "lane_tolerance": 8.2, "radius": 100.0, "route_advance": 360.0}
	game.world.loop_layout = layout
	game.opponent_distances[0] = 600.3
	kart.position = game.world.position_at(600.3)
	kart.set_motion(35.0, 0.0, false, false)
	_check(RIVALS.guard_loop_entry(game, 0, 1.0 / 60.0), "Low-speed mandatory loop entry is an explicit failure")
	_check(is_equal_approx(game.opponent_distances[0], 350.0) and kart.position.distance_to(game.world.reset_transform(350.0).origin) < 0.001,
		"Low-speed loop reset uses the authored approach, with no skipped ring")
	_check(not RIVALS.guard_loop_entry(game, 0, 1.0 / 60.0), "Approach reset cannot immediately repeat")
	game.opponent_distances[0] = 600.1
	kart.position = game.world.position_at(600.1, 8.9)
	kart.set_motion(160.0, 0.0, false, false)
	_check(RIVALS.guard_loop_entry(game, 0, 1.0 / 60.0), "A fast off-lane approach cannot bypass the mandatory loop")
	game.opponent_distances[0] = 600.1
	kart.position = game.world.position_at(600.1)
	kart.set_motion(160.0, 0.0, false, false)
	_check(not RIVALS.guard_loop_entry(game, 0, 1.0 / 60.0), "A valid entry is left for the existing loop solver")
	var state: RefCounted = LOOP.new()
	state.enter(layout, 2.0, 600.0)
	kart.set_meta(RIVALS.LOOP_KEY, state)
	_check(not RIVALS.guard_loop_entry(game, 0, 1.0 / 60.0), "Active loop has exactly one movement owner")
	state.advance(game.world, 1.0 / 60.0, 0.0, 0.0, false)
	_check(state.failed and not state.active, "Actual physical-loop solver exposes its insufficient momentum failure")
	_check(RIVALS.guard_loop_entry(game, 0, 1.0 / 60.0), "Completed failure returns to the authored acceleration corridor")
	_check(not kart.has_meta(RIVALS.LOOP_KEY) and int(kart.get_meta(&"reference_loop_failures", 0)) == 3,
		"Failed loop state is retired once, without an automatic success")
	_check(not RIVALS.guard_loop_entry(game, 0, 1.0 / 60.0), "Retired loop failure cannot reset again")
	game.opponent_distances[0] = 650.0
	kart.position = game.world.position_at(650.0)
	kart.set_motion(180.0, 0.0, false, false)
	_check(RIVALS.guard_loop_entry(game, 0, 1.0 / 60.0) and is_equal_approx(game.opponent_distances[0], 350.0),
		"A missed entry cannot drive along the removed mandatory-loop base interval")
	game.opponent_distances[0] = 960.0
	kart.position = game.world.position_at(960.0)
	_check(not RIVALS.guard_loop_entry(game, 0, 1.0 / 60.0), "Real loop exit remains available for normal road driving")
	game.free()


func _test_physical_lip() -> void:
	var game: TestGame = _fixture()
	var kart: Node3D = game.opponents[0]
	var kicker: Dictionary = RULES.data(game.world).precision_jump
	kart.position = Vector3(0.0, 4.535, -98.0)
	game.opponent_distances[0] = 100.2  # Earlier nearest-3D-road projection.
	RIVALS.update_before_drive(game, 0, 0.01)
	kart.position.z -= 0.5
	_check(not RIVALS.prepare_spatial_launch(game, 0, kicker, 0.01),
		"Road projection cannot launch a kart before its actual lip crossing")
	RIVALS.update_before_drive(game, 0, 0.05)
	kart.position.z -= 2.0
	_check(RIVALS.prepare_spatial_launch(game, 0, kicker, 0.05),
		"An early road projection does not lose the later physical crossing")
	game.free()


func _test_planning() -> void:
	var game: TestGame = _fixture()
	var kart: Node3D = game.opponents[0]
	game.opponent_distances[0] = 50.0
	kart.position = game.world.position_at(50.0)
	var plan: Dictionary = RIVALS.update_before_drive(game, 0, 1.0 / 60.0)
	var velocity: Vector3 = -game.world.frame(100.0).z * float(plan.speed)
	var predicted: Dictionary = RULES.jump_prediction(game.world, RULES.data(game.world).precision_jump,
		kart.position, velocity)
	_check(bool(predicted.reachable), "AI throttle target solves the actual 3D landing plane")
	_check(absf(float(predicted.longitudinal)) < 0.001, "AI plans landing zone centre")
	var course: Dictionary = RULES.data(game.world)
	course.speed_zone = {"start": 300.0, "full_start": 350.0,
		"full_end": 700.0, "end": 850.0, "runout_start": 750.0, "runout_end": 850.0, "factor": 5.0}
	game.world.loop_layout = {"mandatory": true, "start": 600.0, "lane": 0.0}
	game.opponent_distances[0] = 500.0
	for difficulty: String in ["gemuetlich", "flott", "pro"]:
		game.difficulty = difficulty
		plan = RIVALS.update_before_drive(game, 0, 1.0 / 60.0)
		var reference: float = RULES.reference_speed(CRAFT.factors(kart.kart_style, 0, difficulty))
		_check(absf(float(plan.speed) / reference - 5.0) < 0.00001,
			"All difficulty levels target the same physical x5 rule")
		_check(bool(plan.mandatory_loop) and is_zero_approx(float(plan.lane)),
			"Mandatory loop alignment includes beginner and even-index rivals")
	game.free()
