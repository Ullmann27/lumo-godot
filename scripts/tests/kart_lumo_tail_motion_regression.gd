extends SceneTree
const MOTION = preload("res://scripts/games/kart_lumo_tail_motion.gd")
var failures: Array[String] = []
var checks := 0


func _check(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures.append(message)
		push_error(message)


func _initialize() -> void:
	var outcomes: Array[Vector2] = []
	for frequency: int in [30, 60, 120]:
		var motion: RefCounted = MOTION.new()
		for tick: int in range(frequency):
			motion.advance(1.0 / float(frequency), 18.0, 1.0, true, true, false, 0.0, 0.0, false)
		outcomes.append(motion.angles)
	_check(outcomes[0].distance_to(outcomes[1]) < 0.000001, "Tail held-input response matches at 30 and 60 Hz")
	_check(outcomes[1].distance_to(outcomes[2]) < 0.000001, "Tail held-input response matches at 60 and 120 Hz")
	var model: RefCounted = MOTION.new()
	var maximum := Vector2.ZERO
	for tick: int in range(900):
		var sample: Vector2 = model.advance(1.0 / 60.0 if tick % 5 else 0.18,
			80.0 if tick % 3 else 0.0, 1.0 if tick % 2 else -1.0,
			true, true, tick % 3 == 0, 1.0, 1.0, false)
		maximum.x = maxf(maximum.x, absf(sample.x))
		maximum.y = maxf(maximum.y, absf(sample.y))
	_check(maximum.x <= MOTION.ANGULAR_LIMIT.x and maximum.y <= MOTION.ANGULAR_LIMIT.y,
		"Steering reversals, hits and frame hitches remain inside clearance angular bounds")
	var before: Vector2 = model.angles
	model.advance(NAN, INF, NAN, true, true, true, INF, NAN, false)
	_check(model.angles.is_equal_approx(before), "Invalid delta cannot corrupt tail pose")
	model.advance(0.016, INF, NAN, true, true, true, INF, NAN, false)
	_check(model.angles.is_finite() and model.angular_velocity.is_finite(), "Invalid motion samples remain finite")
	model.advance(0.016, 18.0, 1.0, true, true, true, 1.0, 1.0, true)
	_check(model.angles == Vector2.ZERO and model.angular_velocity == Vector2.ZERO,
		"Reduced motion removes secondary motion immediately")
	model.advance(0.016, 0.0, 0.0, false, false, false, 0.0, 0.0, false)
	_check(model.angles == Vector2.ZERO, "Reduced-motion recovery cannot replay stale acceleration")
	print("[LumoTailMotion] ", "PASS" if failures.is_empty() else "FAIL", " checks=", checks,
		" max_yaw=", maximum.x, " max_pitch=", maximum.y)
	quit(0 if failures.is_empty() else 1)
