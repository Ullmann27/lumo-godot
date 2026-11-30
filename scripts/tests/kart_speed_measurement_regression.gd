extends SceneTree
const METER = preload("res://scripts/games/kart_speed_measurement.gd")
var checks: int = 0
var failures: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, detail: String) -> void:
	checks += 1
	if not ok:
		failures.append(detail)
		printerr("[KartSpeedMeasurement] FAIL " + detail)


func _run() -> void:
	# Actual distance/time at the same speed must remain invariant when the
	# physics caller subdivides a frame or repeatedly encounters 100ms stalls.
	for hz: float in [30.0, 60.0, 120.0]:
		for mps: float in [47.97, 239.85]:
			var meter = METER.new()
			var elapsed: float = 0.0
			var step: int = 0
			while elapsed < 3.0:
				var dt: float = minf(3.0 - elapsed, 0.1 if step % 17 == 8 else 1.0 / hz)
				meter.sample(mps * dt, dt, true)
				elapsed += dt
				step += 1
			_check(absf(meter.maximum_mps - mps) < 0.000001, "real path/time stays invariant at %.0fHz and %.2fm/s" % [hz, mps])
			_check(meter.completed_windows == 11, "settling leaves eleven complete quarter-second windows")
			_check(absf(meter.maximum_metres / meter.maximum_duration - meter.maximum_mps) < 0.000001, "published numerator/duration reconstruct the result")
	var normal = METER.new()
	var peak = METER.new()
	for tick in range(120):
		normal.sample(47.97 / 60.0, 1.0 / 60.0, true)
		peak.sample(239.85 / 60.0, 1.0 / 60.0, true)
	_check(absf(peak.maximum_mps / normal.maximum_mps - 5.0) < 0.000001, "both sides of the ratio use the same independent measurement")
	var reset = METER.new()
	for tick in range(20):
		reset.sample(48.0 / 60.0, 1.0 / 60.0, true)
	reset.sample(90.0, 0.1, false)
	_check(reset.completed_windows == 0 and reset.maximum_mps == 0.0, "a rescue/boost interrupts, rather than completing, a normal window")
	for tick in range(30):
		reset.sample(48.0 / 60.0, 1.0 / 60.0, true)
	_check(reset.completed_windows == 1 and absf(reset.maximum_mps - 48.0) < 0.000001, "fresh ordinary motion must settle again before measurement")
	var transient = METER.new()
	for tick in range(15):
		var dt: float = 1.0 / 60.0
		transient.sample((48.0 + 15.0 * exp(-18.0 * float(tick) * dt)) * dt, dt, true)
	for tick in range(30):
		transient.sample(48.0 / 60.0, 1.0 / 60.0, true)
	_check(absf(transient.maximum_mps - 48.0) < 0.000001, "drivetrain relaxation during settling is not the ordinary top speed")
	var invalid = METER.new()
	for pair: Vector2 in [Vector2(1.0, 0.0), Vector2(-1.0, 0.1), Vector2(INF, 0.1), Vector2(1.0, INF)]:
		_check(not invalid.sample(pair.x, pair.y, true), "invalid measurements cannot complete a window")
	_check(invalid.maximum_mps == 0.0, "invalid input never becomes a speed")
	var long_step = METER.new()
	_check(long_step.sample(48.0 * 0.9, 0.9, true), "a long real step is apportioned over complete windows")
	_check(long_step.completed_windows == 2 and absf(long_step.maximum_mps - 48.0) < 0.000001, "long-step remainder does not stretch a quarter-second window")
	print("[KartSpeedMeasurement] %d checks, %d failures" % [checks, failures.size()])
	print("[KartSpeedMeasurement] PASS" if failures.is_empty() else "[KartSpeedMeasurement] FAIL")
	quit(0 if failures.is_empty() else 1)
