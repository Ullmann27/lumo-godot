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
	
	var layouts := {}
	var lap_layouts := [{}, {}, {}]
	for seed_value in 256:
		var whole: Array = []
		for lap in range(1, 4):
			var schedule: Array = plan.events_for_lap(lap, seed_value)
			var key := JSON.stringify(_patterns(schedule))
			lap_layouts[lap - 1][key] = true
			whole.append(key)
			_expect(plan.validate_lap(schedule).is_empty(), "seed sweep preserves lanes and warnings")
		layouts[JSON.stringify(whole)] = true
	print("[PortalEventPlan] 256 seeds: %d layouts, per-lap %s" % [layouts.size(),
		[lap_layouts[0].size(), lap_layouts[1].size(), lap_layouts[2].size()]])
	_expect(layouts.size() >= 128, "wide variation across 256 seeds")
	for per_lap in lap_layouts:
		_expect(per_lap.size() >= 40, "each lap varies safely across seeds")
	_expect(plan.has_method("schedule_descriptor") and plan.has_method("seed_from_descriptor"),
		"versioned lossless schedule descriptor")
	if plan.has_method("schedule_descriptor") and plan.has_method("seed_from_descriptor"):
		var large_seed := -9223372036854775807
		var descriptor: Dictionary = plan.schedule_descriptor(large_seed, false)
		var json: Variant = JSON.parse_string(JSON.stringify(descriptor))
		_expect(plan.seed_from_descriptor(json, false) == large_seed, "64-bit seed survives JSON round trip")
		_expect(plan.events_for_lap(2, large_seed) == plan.events_for_lap(2, plan.seed_from_descriptor(json, false)), "restored descriptor derives same world")
		var fixed: Dictionary = plan.schedule_descriptor(1234, true)
		_expect(fixed == plan.schedule_descriptor(-98, true), "time trial uses the same fixed run")
		_expect(plan.seed_from_descriptor(fixed, true) == 0, "fixed time-trial seed")
		_expect(plan.seed_from_descriptor(fixed, false) == null, "normal race cannot load time-trial descriptor")
		_expect(plan.seed_from_descriptor({"revision":"future","seed":"1","mode":"race"}, false) == null, "unknown revision rejected")
		_expect(plan.seed_from_descriptor({"revision":descriptor.revision,"seed":1.0,"mode":"race"}, false) == null, "ambiguous numeric seed rejected")
		_expect(plan.seed_from_descriptor({"revision":descriptor.revision,"seed":"99999999999999999999","mode":"race"}, false) == null, "overflow rejected")
		_expect(plan.seed_from_descriptor({"revision":descriptor.revision,"seed":"9223372036854775808","mode":"race"}, false) == null, "positive overflow rejected")
		_expect(plan.seed_from_descriptor({"revision":descriptor.revision,"seed":"-9223372036854775809","mode":"race"}, false) == null, "negative overflow rejected")
		_expect(str(plan.seed_from_descriptor({"revision":descriptor.revision,"seed":"-9223372036854775808","mode":"race"}, false)) == "-9223372036854775808", "minimum 64-bit seed survives")
		_expect(plan.seed_from_descriptor({"revision":descriptor.revision,"seed":"0001","mode":"race"}, false) == null, "noncanonical seed rejected")
		_expect(plan.seed_from_descriptor({"revision":[],"seed":"1","mode":"race"}, false) == null, "malformed revision rejected")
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
