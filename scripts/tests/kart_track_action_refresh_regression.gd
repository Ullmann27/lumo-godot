extends SceneTree
## Candidate gate: build actual track geometry and reject a refresh with no
## real action elements, overlap, missing ramp or missing turbo data.
const WORLD = preload("res://scripts/games/kart_world.gd")
const HIGHLIGHTS = preload("res://scripts/games/kart_track_highlights.gd")
var failures: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, label: String) -> void:
	if not ok:
		failures.append(label)
		push_error("[TrackActionRefresh] " + label)


func _run() -> void:
	for id: String in ["holo_city", "crystal_canyon"]:
		var world = WORLD.new()
		root.add_child(world)
		world.build(true, id, true)
		var entries: Array = HIGHLIGHTS.of(world)
		var refresh: Array = entries.filter(func(e): return bool(e.get("refresh", false)))
		_check(refresh.size() == 2, id + ": both requested action elements fit")
		var action: Dictionary = world.action
		for e in refresh:
			var start: float = float(e.start)
			var end: float = float(e.end)
			_check(start >= HIGHLIGHTS.SAFE_START_M + 20.0 and end + 30.0 <= world.length - 45.0, id + ": approach and runout protected")
			_check(HIGHLIGHTS._straight(world, start - 20.0, end + 30.0), id + ": straight approach and landing")
			var key: String = "pads" if e.kind == "turbobahn" else "kickers"
			var real: Array = action.get(key, []).filter(func(item): return str(item.get("highlight", "")) == str(e.id))
			_check(real.size() == (3 if key == "pads" else 1), id + ": physical action data exists for " + str(e.id))
		if refresh.size() == 2:
			var a: Dictionary = refresh[0]
			var b: Dictionary = refresh[1]
			_check(float(a.end) + 50.0 <= float(b.start) or float(b.end) + 50.0 <= float(a.start), id + ": new safety envelopes do not overlap")
		world.queue_free()
		await process_frame
	print("[TrackActionRefresh] ", "PASS" if failures.is_empty() else "FAIL", " failures=", failures.size())
	quit(0 if failures.is_empty() else 1)
