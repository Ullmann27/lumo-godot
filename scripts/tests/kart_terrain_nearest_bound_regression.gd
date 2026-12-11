extends SceneTree
## The bounded terrain lookup still uses the first sample on ties, matches the
## full lookup inside the influence radius, and discards only zero-weight hits.
const WORLD = preload("res://scripts/games/kart_world.gd")
var failures := 0
var checks := 0

func _initialize() -> void:
	call_deferred("_run")

func _require(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		print("[KartTerrainNearestBound] FAIL ", label)

func _run() -> void:
	var world := WORLD.new()
	world._road_samples = PackedVector3Array([Vector3(-10,1,0), Vector3(10,9,0), Vector3(30,3,40)])
	var poses := [Vector3.ZERO, Vector3(11,0,0), Vector3(33,0,0), Vector3(33.01,0,0), Vector3(30,0,60)]
	var expected := [Vector2(10,0), Vector2(1,1), Vector2(23,-1), Vector2(23,-1), Vector2(20,2)]
	for indexed in [false, true]:
		if indexed:
			world._build_road_spatial_index()
		for i in range(poses.size()):
			var hit: Vector2 = world._nearest_horizontal(poses[i], 23.0)
			_require(hit.is_equal_approx(expected[i]), "indexed=%s query=%s actual=%s" % [indexed, i, hit])
			var legacy: Vector2 = world._nearest_horizontal(poses[i])
			if hit.y >= 0.0:
				_require(hit.is_equal_approx(legacy), "inside-radius result exactly follows legacy")
			else:
				_require(legacy.x >= 23.0 and legacy.y >= 0.0, "bounded no-hit does not alter the unrestricted lookup")
	world.free()
	print("[KartTerrainNearestBound] %s checks=%d failures=%d" % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
