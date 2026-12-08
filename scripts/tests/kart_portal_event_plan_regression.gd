extends SceneTree

const PLAN_PATH := "res://scripts/games/kart_portal/portal_event_plan.gd"
var checks := 0
var failures := 0

func _initialize() -> void:
	var plan := load(PLAN_PATH) as Script
	if plan == null:
		printerr("Portal event plan is missing")
		quit(1)
		return
	_expect(plan.LENGTH_METERS == 4000, "4 km")
	_expect(plan.LAP_COUNT == 3, "three laps")
	_expect(plan.WORLD_SPANS.size() == 7, "seven worlds")
	_expect(plan.world_at(0.0) == "city", "start city")
	_expect(plan.world_at(599.99) == "city", "last metre before portal")
	_expect(plan.world_at(600.0) == "dino", "dino gate")
	_expect(plan.world_at(4000.0) == "finale", "finish stays in finale")
	_expect(plan.world_at(-0.1).is_empty() and plan.world_at(4000.1).is_empty(), "invalid distance rejected")
	for seed_value in [0, 1, 1234, -1, 2147483647, -9223372036854775807]:
		var previous: Array = []
		for lap in range(1, 4):
			var events: Array = plan.events_for_lap(lap, seed_value)
			_expect(events.size() >= 40, "at least 40 scheduled stations")
			_expect(events == plan.events_for_lap(lap, seed_value), "deterministic")
			_expect(plan.validate_lap(events).is_empty(), "fair schedule for %d/%d" % [lap, seed_value])
			_expect(events[0].at_m == 0 and events[-1].at_m == 4000, "start and finish")
			_expect(events[0].theme in ["clear", "weather", "twilight"], "explicit atmosphere preset")
			if not previous.is_empty():
				_expect(events[0].theme != previous[0].theme, "lap atmosphere changes")
				_expect(_patterns(events) != _patterns(previous), "lap hazard layout changes")
			previous = events
	var covered_meters := 0
	for span in plan.WORLD_SPANS:
		_expect(span.start_m == covered_meters, "contiguous worlds")
		_expect(span.end_m > span.start_m, "non-empty world")
		covered_meters = span.end_m
	_expect(covered_meters == plan.LENGTH_METERS, "worlds cover the lap")
	var sampled: Array = plan.events_for_lap(3, 5)
	for index in sampled.size():
		var event: Dictionary = sampled[index]
		_expect(event.at_m == index * 100, "distance schedule")
		_expect(event.world == plan.world_at(event.at_m), "station belongs to the correct world")
		_expect(event.routes.has("safe") and (event.blocked_lanes & plan.SAFE_LANE) == 0, "safe path remains open")
	var broken: Array = []
	broken.assign(plan.events_for_lap(1, 0))
	broken[0].lap = []
	broken[3].kind = Vector3.ZERO
	broken[4].routes[0] = "closed"
	broken[5].world = 3
	broken[6] = 6
	broken[7].at_m = {}
	_expect(plan.validate_lap(broken).size() >= 6, "malformed data rejected with findings")
	_expect(_patterns(plan.events_for_lap(2, 1)) != _patterns(plan.events_for_lap(2, 2)), "seed changes event patterns")
	_expect(plan.events_for_lap(0, 1).is_empty() and plan.events_for_lap(4, 1).is_empty(), "invalid lap rejected")
	var faults: Array = plan.events_for_lap(1, 1)
	faults[1].blocked_lanes = plan.SAFE_LANE
	_expect(not plan.validate_lap(faults).is_empty(), "center obstruction rejected")
	var faulty_warning: Array = plan.events_for_lap(2, 2)
	for e in faulty_warning:
		if e.blocked_lanes != 0:
			e.warning_at_m = e.at_m - 1
			break
	_expect(not plan.validate_lap(faulty_warning).is_empty(), "late warning rejected")
	var invalid: Array = plan.events_for_lap(3, 3)
	invalid[3].id = invalid[2].id
	_expect(not plan.validate_lap(invalid).is_empty(), "duplicate IDs rejected")
	var missing: Array = plan.events_for_lap(3, 3)
	missing.remove_at(14)
	_expect(not plan.validate_lap(missing).is_empty(), "missing required station rejected")
	var missing_route: Array = plan.events_for_lap(3, 3)
	missing_route[38].routes = []
	_expect(not plan.validate_lap(missing_route).is_empty(), "missing race decision rejected")
	var mutated: Array = plan.events_for_lap(1, 0)
	mutated[0].id = "test_mutation"
	_expect(plan.events_for_lap(1, 0)[0].id == "city_start", "returned records cannot mutate catalog")
	print("[PortalEventPlan] %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

func _patterns(events: Array) -> Array:
	var result: Array = []
	for event in events:
		result.append([event.blocked_lanes, event.routes])
	return result

func _expect(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL: ", label)
