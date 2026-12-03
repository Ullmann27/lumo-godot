extends SceneTree
## Rival kart prefetch during race setup (kart_island.gd). Run in a fresh
## process: --prefetch=1 starts the loader-thread requests before the real
## Apex course is built, --prefetch=0 keeps the previous synchronous loads.
## Checks that the prefetched paths equal the scenes the rivals really load
## and that no request stays pending. Headless CPU wall time only; no frame
## time, GPU, device or FPS claim.
const WORLD = preload("res://scripts/games/kart_world.gd")
const VEHICLE = preload("res://scripts/games/kart_vehicle.gd")
const FLEET = preload("res://scripts/games/kart_fleet.gd")
const PART_CATALOG = preload("res://scripts/games/kart_part_catalog.gd")
const OPPONENT_ROSTER = preload("res://scripts/games/lumo_opponent_roster.gd")
const PRODUCTION = preload("res://scripts/games/kart_production_vehicle.gd")
const PREFETCH = preload("res://scripts/games/kart_production_prefetch.gd")

var track_id: String = "apex_lagune"
var use_prefetch: bool = true
var selected_driver: String = "fox"
var selected_kart: String = "comet"
var difficulty: String = "gemuetlich"
var failures: Array[String] = []
var checks: int = 0


func _initialize() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--track="):
			track_id = argument.trim_prefix("--track=")
		elif argument.begins_with("--prefetch="):
			use_prefetch = argument.trim_prefix("--prefetch=") == "1"
	call_deferred("_run")


func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		push_error(message)


func _lineup(track_id: String) -> Array[Dictionary]:
	var animals: Array[String] = ["otter", "rabbit", "badger", "cat", "fox"]
	var colors: Array[Color] = [Color("75d7f1"), Color("a696ee"), Color("83dab9"), Color("c8d8ef"), Color("6987db")]
	var reference_rivals: bool = OPPONENT_ROSTER.ready_for_race()
	if reference_rivals:
		var roster := OPPONENT_ROSTER.rotation("kart", int(track_id.hash()))
		var chosen: Array[Dictionary] = []
		for entry: Dictionary in roster:
			if str(entry.id) == selected_driver:
				continue
			chosen.append(entry)
			if chosen.size() == animals.size():
				break
		if chosen.size() == animals.size():
			for index in range(animals.size()):
				animals[index] = str(chosen[index].id)
				colors[index] = Color(str(chosen[index].color))
		else:
			reference_rivals = false
	var pool: Array[String] = []
	for id in FLEET.ids():
		if id != selected_kart:
			pool.append(id)
	var offset: int = absi(hash(track_id)) % pool.size()
	var result: Array[Dictionary] = []
	for index in range(5):
		result.append({"driver": animals[index], "color": colors[index],
			"kart": pool[(offset + index) % pool.size()], "reference": reference_rivals})
	return result


func _build(holder: Node3D, index: int, entry: Dictionary) -> int:
	var started: int = Time.get_ticks_usec()
	var opponent = VEHICLE.new()
	opponent.set_meta("roadside_speed_factor", 1.0)
	opponent.set_meta("reference_rival", entry.reference)
	opponent.set_animated_lumo_enabled(str(entry.driver) == "fox")
	opponent.set_look(PART_CATALOG.rival_parts(index, difficulty))
	opponent.configure(str(entry.driver), entry.color, str(entry.kart))
	opponent.set_reference_rival_enabled(bool(entry.reference))
	opponent.set_graphics_quality("high")
	holder.add_child(opponent)
	return Time.get_ticks_usec() - started


func _run() -> void:
	_check(Engine.get_version_info().string.begins_with("4.6.3"), "Required runtime: Godot 4.6.3")
	var lineup: Array[Dictionary] = _lineup(track_id)
	var expected: Dictionary = {}
	var karts: Array = []
	for entry: Dictionary in lineup:
		karts.append(str(entry.kart))
		for path: String in PREFETCH.scene_paths_for(str(entry.kart)):
			expected[path] = true
	var started: int = Time.get_ticks_usec()
	var requested: int = PREFETCH.prefetch(karts) if use_prefetch else 0
	var world = WORLD.new()
	root.add_child(world)
	world.build(false, track_id)
	var world_usec: int = Time.get_ticks_usec() - started
	var holder := Node3D.new()
	root.add_child(holder)
	var rivals_started: int = Time.get_ticks_usec()
	var taken: int = PREFETCH.finish()
	var rivals_usec: int = Time.get_ticks_usec() - rivals_started
	for index in range(lineup.size()):
		rivals_usec += _build(holder, index, lineup[index])
	var total_usec: int = Time.get_ticks_usec() - started
	var loaded: Array = PRODUCTION._scenes.keys()
	loaded.sort()
	var wanted: Array = expected.keys()
	wanted.sort()
	_check(loaded == wanted, "Prefetch paths equal the scenes the rivals really load")
	_check(PREFETCH._pending.is_empty(), "No loader request stays pending after the rivals are built")
	if use_prefetch:
		_check(requested == wanted.size(), "Every rival scene was requested on the loader thread")
		_check(taken == requested, "Every requested scene reached the kart cache")
	_check(holder.get_child_count() == 5, "Five rivals are built")
	var report: Dictionary = {"engine": Engine.get_version_info().string, "track": track_id,
		"prefetch": use_prefetch, "requested": requested, "scenes": wanted.size(),
		"world_ms": world_usec / 1000.0, "rivals_ms": rivals_usec / 1000.0,
		"total_ms": total_usec / 1000.0, "checks": checks, "failures": failures,
		"passed": failures.is_empty(),
		"scope": "headless CPU wall time of course + rival construction; not frame time, GPU, device or FPS"}
	print("[RivalPrefetch] " + JSON.stringify(report))
	print("[RivalPrefetch] PASS" if failures.is_empty() else "[RivalPrefetch] FAIL")
	holder.free()
	world.queue_free()
	quit(0 if failures.is_empty() else 1)
