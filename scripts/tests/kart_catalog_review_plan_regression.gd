extends SceneTree
const PLAN = preload("res://scripts/tests/kart_catalog_review_plan.gd")
class ReviewWorld:
	extends RefCounted
	var track_id: String
	var length: float = 2000.0
	var action: Dictionary = {}
	func _init(id: String):
		track_id = id

var failures: Array[String] = []


func _initialize() -> void:
	var moved := ReviewWorld.new("bergwelt")
	moved.set_meta("thrill_plan", [{"id": "wolkenspalt", "start": 1004.0}])
	moved.set_meta("catalog_quality_pass", {"name": "Built observatory", "theme": "sky",
		"sites": [{"distance": 644.0, "side": -1.0}]})
	var observed: Dictionary = PLAN.plan(moved)
	_check(observed.errors.is_empty(), "resolved world plan succeeds")
	_check(float(_view(observed, "mechanic").distance) == 980.0,
		"relocated jump is sampled at its resolved start, not its design wish")
	_check(float(_view(observed, "landmark").distance) == 602.0,
		"actually built landmark is used")
	var winter := ReviewWorld.new("winter_sprint")
	winter.set_meta("track_pieces", [
		{"type": "hazard_zone", "start": 400.0, "params": {"kind": "ice"}},
		{"type": "hazard_zone", "start": 962.0,
			"params": {"kind": "ice", "authored_surface": true}}])
	winter.set_meta("catalog_quality_pass", {"sites": [{"distance": 1500.0}]})
	var ice: Dictionary = PLAN.plan(winter)
	_check(ice.errors.is_empty(), "authored winter surface resolves")
	_check(float(_view(ice, "mechanic").distance) == 932.0,
		"generic ice cannot replace the authored winter decision")
	var absent := ReviewWorld.new("bergwelt")
	absent.set_meta("catalog_quality_pass", {"sites": []})
	var missing: Dictionary = PLAN.plan(absent)
	_check(not missing.errors.is_empty() and missing.views.is_empty(),
		"missing geometry is reported rather than replaced by design coordinates")
	var wind := ReviewWorld.new("windwerk_3000")
	wind.action = {"trials": [{"kind": "weichen", "start": 600.0, "end": 960.0}]}
	wind.set_meta("catalog_quality_pass", {"sites": [{"distance": 1350.0}]})
	var wind_plan: Dictionary = PLAN.plan(wind)
	_check(wind_plan.errors.is_empty() and float(_view(wind_plan, "mechanic").distance) == 580.0,
		"wind railway uses its production action trial")
	var view: Dictionary = {"distance": 100.0}
	_check(PLAN.crossed(view, 99.0, 100.6, 2000.0, true), "first actual forward crossing")
	_check(not PLAN.crossed(view, 99.0, 100.6, 2000.0, false), "rescue is excluded")
	_check(not PLAN.crossed(view, 2099.0, 2100.6, 2000.0, true), "second lap is excluded")
	_check(not PLAN.crossed(view, 101.0, 99.0, 2000.0, true), "reverse movement is excluded")
	_check(not PLAN.crossed(view, 100.6, 101.0, 2000.0, true), "already passed target is excluded")
	_check(not PLAN.has("apex_lagune"), "existing reference captures are separate")
	print("[CatalogReviewPlan] " + JSON.stringify({"passed": failures.is_empty(),
		"failures": failures, "engine": Engine.get_version_info(),
		"scope": "pure capture selector and crossing contract; no rendered-world or visual acceptance"}))
	quit(0 if failures.is_empty() else 1)


func _view(report: Dictionary, key: String) -> Dictionary:
	for view: Dictionary in report.views:
		if str(view.key) == key:
			return view
	return {}


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
