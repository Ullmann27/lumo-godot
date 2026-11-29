extends SceneTree
## Actual authored World road frames/contact projection, without a substitute
## route model. Playback timings belong to the separate renderer fixtures.
const WORLD = preload("res://scripts/games/kart_world.gd")
const COURSES = preload("res://scripts/games/kart_reference_courses.gd")
const RULES = preload("res://scripts/games/kart_reference_rules.gd")
var checks: int = 0
var failures: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures.append(label)
		push_error(label)


func _run() -> void:
	var world = WORLD.new()
	root.add_child(world)
	world.build(true, "apex_lagune", true, false)
	var data: Dictionary = RULES.data(world)
	var fork: Dictionary = data.fork
	var begin: float = float(fork.start)
	var end: float = float(fork.end)
	var lanes: Array[float] = [float(fork.fast_lane), float(fork.safe_lane)]
	var lengths: Array[float] = [0.0, 0.0]
	for route: int in range(2):
		var previous: Vector3 = world.position_at(begin, lanes[route])
		for sample: int in range(1, ceili(end - begin) + 1):
			var d: float = minf(end, begin + sample)
			var point: Vector3 = world.position_at(d, lanes[route])
			lengths[route] += point.distance_to(previous)
			previous = point
			var edges: Vector2 = COURSES.fork_island(fork, d)
			_check(world.road_width_at(d) >= 21.99, "both complete routes retain the authored wide deck")
			_check(lanes[route] < edges.x - RULES.CONTACT_RADIUS if route == 0 else lanes[route] > edges.y + RULES.CONTACT_RADIUS,
				"route centre stays clear of the actual island")
	_check(lengths[0] + 17.0 < lengths[1], "inner route has a real path advantage exceeding seventeen metres")
	_check(float(fork.inner_width) >= 5.9 and float(fork.outer_width) > float(fork.inner_width) * 1.7,
		"shorter route requires distinctly more precise lane placement")
	for offset: float in [35.0, 90.0, 145.0, 205.0]:
		var d: float = begin + offset
		var before: float = d - 1.0
		var edges: Vector2 = COURSES.fork_island(fork, d)
		for route: int in range(2):
			var from: Vector3 = world.position_at(before, lanes[route])
			var to: Vector3 = world.position_at(d, lanes[1 - route])
			var result: Dictionary = RULES.constrain_motion(world, from, to, RULES.CONTACT_RADIUS, 2.0, true, before)
			var actual: Dictionary = world.sample_road(result.position, d)
			_check(bool(result.collided), "cross-island movement creates a real contact")
			_check(float(actual.lateral) <= edges.x - 0.75 if route == 0 else float(actual.lateral) >= edges.y + 0.75,
				"contact retains the route actually approached")
	for pad: Dictionary in world.action.pads:
		if float(pad.start) >= begin and float(pad.end) <= end:
			_check(is_equal_approx(float(pad.lateral), float(fork.fast_lane)), "earned boost sits on the driven inner route")
	_check(COURSES.fork_island(fork, begin - 1.0) == Vector2.ZERO, "open common entrance")
	_check(COURSES.fork_island(fork, end + 1.0) == Vector2.ZERO, "open common exit")
	var report: Dictionary = {"checks": checks, "failures": failures,
		"inner_path_m": lengths[0], "outer_path_m": lengths[1],
		"source_world_geometry_only": true, "race_times_measured": false}
	print("[KartHarborRoutes] ", JSON.stringify(report))
	world.queue_free()
	await process_frame
	quit(0 if failures.is_empty() else 1)
