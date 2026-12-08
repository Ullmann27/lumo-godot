extends SceneTree
## Physics-only tests: an actual Godot Camera3D, no network/desktop input.
const FLIGHT := preload("res://scripts/learning/weltraum/space_flight.gd")
var checks := 0
var failures := 0
var model := FLIGHT.new()
var camera := Camera3D.new()

func _initialize() -> void:
	_run.call_deferred()

func _check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("[6DOF] FAIL: " + message)

func _reset(position_value: Vector3, basis_value := Basis.IDENTITY) -> void:
	model.stop_motion()
	model.origin = Vector3.ZERO
	model.mode = FLIGHT.Mode.ORBIT
	model.speed_grade = 1
	camera.transform = Transform3D(basis_value, position_value)
	model.enter_free(camera)

func _integrate(frames: int) -> void:
	for _frame in frames:
		model.step(camera, 0.025, false)

func _run() -> void:
	root.add_child(camera)
	var safe_start := Vector3(80, 40, 100)
	_reset(safe_start)
	model.steer(camera, Vector2(0, -PI / 0.005))
	_check(model.forward().dot(Vector3.BACK) > 0.999, "a 180-degree pitch somersault is not clamped")
	model.steer(camera, Vector2(0, -PI / 0.005))
	_check(model.forward().dot(Vector3.FORWARD) > 0.999, "an entire vertical revolution returns to the original heading")
	model.steer(camera, Vector2(-PI / 0.005, 0))
	_check(model.forward().dot(Vector3.BACK) > 0.999, "yaw turns beyond a right angle")
	model.steer(camera, Vector2(-PI / 0.005, 0))
	_check(model.forward().dot(Vector3.FORWARD) > 0.999, "an entire yaw revolution returns to the original heading")
	model.steer(camera, Vector2.ZERO, PI)
	_check(model.ship_basis.y.dot(Vector3.DOWN) > 0.999, "ship can fly inverted")
	model.steer(camera, Vector2.ZERO, PI)
	_check(model.ship_basis.is_equal_approx(Basis.IDENTITY), "full roll returns to orientation")
	for direction: Vector3 in [Vector3.FORWARD, Vector3.BACK, Vector3.LEFT, Vector3.RIGHT, Vector3.UP, Vector3.DOWN]:
		_reset(safe_start)
		model.translation = direction
		_integrate(30)
		_check((camera.position - safe_start).dot(direction) > 2.0 and (camera.position - safe_start).normalized().dot(direction) > 0.9999, "free translation along local " + str(direction))
	_reset(safe_start)
	model.steer(camera, Vector2.ZERO, PI)
	model.translation = Vector3.UP
	_integrate(25)
	_check(camera.position.y < safe_start.y - 1.0, "translation follows ship frame after a roll")
	_reset(safe_start)
	model.look(camera, Vector2(250, -90))
	var held_view := camera.basis
	_check(model.forward().is_equal_approx(Vector3.FORWARD) and not held_view.is_equal_approx(Basis.IDENTITY), "free look changes only the view")
	model.thrust = true
	_integrate(20)
	_check((camera.position - safe_start).normalized().dot(Vector3.FORWARD) > 0.999 and camera.basis.is_equal_approx(held_view), "movement uses ship direction independent of view")
	model.center_look(camera)
	_check(model.centered_view() and camera.basis.is_equal_approx(model.ship_basis), "center look does not change ship")
	_reset(safe_start)
	model.translation = Vector3(-1, 1, -1)
	_integrate(220)
	_check(is_equal_approx(model.speed, model.speed_limit(false)), "three simultaneous axes cannot exceed selected speed")
	_check(model.velocity.normalized().dot(Vector3(-1, 1, -1).normalized()) > 0.999, "three-dimensional diagonal remains steerable")
	model.braking = true
	_integrate(40)
	_check(is_zero_approx(model.speed), "brake overrides any held motion")
	var held_position := camera.position
	_integrate(20)
	_check(camera.position.is_equal_approx(held_position), "hover holds position after braking")
	model.braking = false
	model.translation = Vector3.ZERO
	_integrate(20)
	_check(camera.position.is_equal_approx(held_position), "releasing brake does not create drift")
	var normal_limit := model.speed_limit(false)
	model.speed_grade = 2
	_check(model.speed_limit(false) > normal_limit and model.speed_limit(true) < model.speed_limit(false), "separate speed and reduced-motion settings")
	_check(model.speed_limit(false, true) > model.speed_limit(false), "galaxy uses a more practical navigation scale")
	_reset(Vector3(0, 0, 209), Basis(Vector3.UP, PI))
	model.thrust = true
	_integrate(220)
	_check(camera.position.z > 240 and model.mode == FLIGHT.Mode.FREE, "crosses the old 210-unit invisible wall")
	var original_ship_coordinate := camera.position
	var earth_relative_before := model.center(2) - camera.position
	var shift := model.rebase(camera)
	_check(not shift.is_zero_approx() and camera.position.length() < 0.01 and (camera.position + model.origin).is_equal_approx(original_ship_coordinate), "floating origin preserves absolute model position")
	_check((model.center(2) - camera.position).is_equal_approx(earth_relative_before), "floating origin preserves relative planet position")
	var velocity_before := model.velocity
	_integrate(2)
	_check(model.velocity.dot(velocity_before) > 0.0, "rebase preserves velocity")
	for id in FLIGHT.SUN_ID + 1:
		_reset(FLIGHT.SUN if id == FLIGHT.SUN_ID else FLIGHT.CENTERS[id])
		var centre := camera.position
		var physical_radius: float = model.radius(id)
		camera.position += Vector3.UP * (physical_radius + 1.0)
		model.velocity = Vector3.DOWN * 650.0
		model.translation = Vector3.DOWN
		model.step(camera, 0.05, false)
		_check(model.contact == id and camera.position.distance_to(centre) >= physical_radius and is_zero_approx(model.speed), "swept collision stops even a fast direct approach: %d" % id)
		model.translation = Vector3.UP
		_integrate(15)
		_check(camera.position.distance_to(centre) > physical_radius + 0.5 and model.contact < 0, "can retreat from collision: %d" % id)
		# Approach diagonally around the equator and pass to the far hemisphere.
		_reset(centre + Vector3.UP * (physical_radius + 5.0))
		model.speed_grade = 0
		model.translation = Vector3.FORWARD
		_integrate(100)
		_check(camera.position.z < centre.z - 5.0 and model.contact < 0, "all bodies allow a manual fly-by with a clear path: %d" % id)
	# Verify every ordered transfer in the actual game model; no one special planet pair.
	var orbit_direction := Vector3(sin(0.28) * cos(0.2), sin(0.2), cos(0.28) * cos(0.2))
	for from_id in FLIGHT.SUN_ID + 1:
		for to_id in FLIGHT.SUN_ID + 1:
			if from_id == to_id:
				continue
			_reset(Vector3.ZERO)
			camera.position = model.center(from_id) + orbit_direction * model.radius(from_id) * 3.95
			model.begin(camera, to_id, orbit_direction * model.radius(to_id) * 3.95, false)
			_integrate(320)
			_check(model.mode == FLIGHT.Mode.ORBIT and camera.position.is_equal_approx(model.arrival), "assisted transfer reaches destination without clipping: %d to %d" % [from_id, to_id])
	camera.queue_free()
	await process_frame
	print("[6DOF] checks=%d failures=%d" % [checks, failures])
	quit(1 if failures else 0)
