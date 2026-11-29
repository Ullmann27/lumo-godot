extends SceneTree
## Numerical check of a visible runtime defect: absolute-position damping
## enlarged the chase distance by speed / damping while driving normally.

const FOLLOW = preload("res://scripts/games/kart_chase_follow.gd")
var checks: int = 0
var failures: Array[String] = []


func _init() -> void:
	call_deferred("_run")


func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures.append(label)
		push_error(label)


func _run() -> void:
	var offset := Vector3(0.0, 2.52, 4.8)
	for hz: int in [30, 60, 120]:
		for speed: float in [0.0, 50.0, 250.0]:
			var follow = FOLLOW.new()
			var anchor := Vector3.ZERO
			var camera: Vector3 = follow.position(Vector3.ZERO, offset, anchor, 1, 0.0, 7.4, true)
			for tick: int in range(hz * 3):
				var delta: float = 0.1 if tick == hz else 1.0 / float(hz)
				anchor += Vector3.FORWARD * speed * delta
				camera = follow.position(camera, anchor + offset, anchor, 1, delta, 7.4, false)
				_check((camera - anchor).distance_to(offset) < 0.0002,
					"authored framing survives %dHz, %.0fm/s, tick %d" % [hz, speed, tick])
			var teleported: Vector3 = anchor + Vector3(1000.0, 0.0, 0.0)
			camera = follow.position(camera, teleported + offset, teleported, 1, 1.0 / float(hz), 7.4, false)
			_check(camera.distance_to(teleported + offset) < 0.0001, "rescue does not sweep camera across the world")
			camera = follow.position(camera, offset, Vector3.ZERO, 2, 1.0 / float(hz), 7.4, false)
			_check(camera.distance_to(offset) < 0.0001, "new kart resets anchor identity")
	# Smooth a changed framing offset, rather than the kart's physical motion.
	var final_offsets: Array[Vector3] = []
	for hz: int in [30, 60, 120]:
		var follow = FOLLOW.new()
		var anchor := Vector3.ZERO
		var camera: Vector3 = follow.position(Vector3.ZERO, offset, anchor, 1, 0.0, 7.4, true)
		var desired_offset := Vector3(0.5, 3.0, 6.0)
		for _tick: int in range(hz):
			anchor += Vector3.FORWARD * 50.0 / float(hz)
			camera = follow.position(camera, anchor + desired_offset, anchor, 1, 1.0 / float(hz), 7.4, false)
		final_offsets.append(camera - anchor)
	_check(final_offsets[0].distance_to(final_offsets[1]) < 0.0002, "offset damping agrees at 30/60Hz")
	_check(final_offsets[1].distance_to(final_offsets[2]) < 0.0002, "offset damping agrees at 60/120Hz")
	print("[KartChaseFollow] ", JSON.stringify({"checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)
