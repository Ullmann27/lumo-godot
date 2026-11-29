extends SceneTree
## Exercises the production rival controller with real Godot vectors and its
## shared predictor. No scene, renderer, device or full-race approval is implied.
const RIVALS = preload("res://scripts/games/kart_reference_rivals.gd")
const RULES = preload("res://scripts/games/kart_reference_rules.gd")
const CRAFT = preload("res://scripts/games/kart_rival_racecraft.gd")
const PRECISION = preload("res://scripts/games/kart_precision_jump.gd")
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
	_test_planning()
	print("[ReferenceRivals] ", "PASS" if failures.is_empty() else "FAIL", " checks=", checks,
		" failures=", JSON.stringify(failures))
	quit(0 if failures.is_empty() else 1)


func _test_flight(step: float, slope: float, velocity: Vector3, expected: String) -> void:
	var game: TestGame = _fixture(slope)
	var kart: Node3D = game.opponents[0]
	var kicker: Dictionary = RULES.data(game.world).precision_jump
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
