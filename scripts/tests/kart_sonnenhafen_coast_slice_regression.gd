extends SceneTree
## The Sonnenhafen coast slice (about 470-985 m) is dressed in all three depth
## layers, never blocks the road, keeps the harbour core and other tracks
## untouched, and LOW keeps the picture with fewer pieces.
const WORLD = preload("res://scripts/games/kart_world.gd")
const SLICE = preload("res://scripts/games/visual/kart_sonnenhafen_coast_slice.gd")
const RELIEF = preload("res://scripts/games/visual/kart_sonnenhafen_coast_relief.gd")

var checks := 0
var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("[KartCoastSlice] FAIL: " + message)


func _run() -> void:
	var totals: Array[int] = []
	for low in [true, false]:
		var world = WORLD.new()
		root.add_child(world)
		world.build(low, "sonnenhafen", false)
		_check(world.has_meta(SLICE.META), "slice must run inside World.build")
		var stats: Dictionary = world.get_meta(SLICE.META, {})
		print("[KartCoastSlice] low=%s %s" % [low, JSON.stringify(stats)])
		_check(int(stats.get("rail_trees", 0)) >= (8 if low else 18), "foreground trees beside the viaduct")
		_check(int(stats.get("hill_trees", 0)) >= (30 if low else 110), "wooded hills in the midground")
		_check(int(stats.get("villas", 0)) >= (4 if low else 9), "village must place")
		_check(int(stats.get("field_rows", 0)) >= 4, "lavender and vine rows must place")
		_check(int(stats.get("sea_stacks", 0)) >= (3 if low else 6), "sea stacks on the sea side")
		_check(int(stats.get("boats", 0)) >= (2 if low else 4), "regatta must sail on open water")
		_check(float(stats.get("min_road_gap_m", 0.0)) >= SLICE.ROAD_CLEAR_M, "nothing may stand on the road")
		totals.append(int(stats.get("rail_trees", 0)) + int(stats.get("hill_plants", 0))
			+ int(stats.get("verge_plants", 0)))
		# The road itself and the harbour core keep their old ground.
		for metres in [0.0, 120.0, 500.0, 700.0, 900.0, 1400.0]:
			var road: Vector3 = world.position_at(metres, 0.0)
			_check(world._ground_height(road.x, road.z) <= road.y + 0.6,
				"terrain must not rise over the road at %d m" % int(metres))
		_check(is_equal_approx(RELIEF.lift(0.0, 0.0, 200.0), 0.0), "harbour core keeps its height")
		var regatta: Node = world.get_node_or_null("SonnenhafenCoastRegatta")
		_check(regatta != null, "regatta node present")
		if regatta != null:
			for boat: Node3D in regatta.boats:
				_check(world._ground_height(boat.position.x, boat.position.z) < -1.6, "boat on water")
				_check(not world._near_road(boat.position, 24.0), "boat clear of the road")
			var before: Vector3 = regatta.boats[0].position
			regatta._process(4.0)
			_check(before.distance_to(regatta.boats[0].position) > 2.0, "boats actually sail")
			_check(regatta.find_children("*", "CollisionObject3D", true, false).is_empty(), "boats have no collider")
		world.queue_free()
		await process_frame
	_check(totals[1] > totals[0] * 1.5, "HIGH must be visibly denser than LOW")
	for other in ["zauberwald", "bergwelt"]:
		var world = WORLD.new()
		root.add_child(world)
		world.build(true, other, true)
		_check(not world.has_meta(SLICE.META), "%s must stay untouched" % other)
		_check(not RELIEF.active(world), "%s keeps its own terrain" % other)
		world.queue_free()
		await process_frame
	if failures == 0:
		print("[KartCoastSlice] PASS %d checks" % checks)
	else:
		printerr("[KartCoastSlice] FAILED %d of %d checks" % [failures, checks])
	quit(0 if failures == 0 else 1)
