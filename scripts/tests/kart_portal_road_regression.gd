extends SceneTree

const ROAD_PATH := "res://scripts/games/kart_portal/portal_road.gd"
var checked := 0
var failures: PackedStringArray = []
func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, label: String) -> void:
	checked += 1
	if not ok:
		failures.append(label)

func _run() -> void:
	if not ResourceLoader.exists(ROAD_PATH):
		printerr("[PortalRoad] FAIL: physical road module missing")
		quit(1)
		return
	var road = load(ROAD_PATH)
	var curve: Curve3D = road.make_curve()
	var length := curve.get_baked_length()
	_check(absf(length - 4000.0) < 0.5, "4000 metre closed route")
	_check(curve.sample_baked(0.0).distance_to(curve.sample_baked(length)) < 0.01, "continuous seam")
	var start := (curve.sample_baked(1.0, true) - curve.sample_baked(0.0, true)).normalized()
	var finish := (curve.sample_baked(length, true) - curve.sample_baked(length - 1.0, true)).normalized()
	_check(start.dot(finish) > 0.99, "continuous seam heading")
	var circuit: Node3D = road.build(curve)
	root.add_child(circuit)
	_check(circuit.get_child_count() == 40, "40 independent collidable chunks")
	await physics_frame
	await physics_frame
	var space := root.world_3d.direct_space_state
	var min_y := INF
	var max_y := -INF
	for i in range(0, 400):
		var x := float(i) * length / 400.0
		var point := curve.sample_baked(x, true)
		min_y = minf(min_y, point.y)
		max_y = maxf(max_y, point.y)
		var prev := curve.sample_baked(fposmod(x - 1.0, length), true)
		var next := curve.sample_baked(fposmod(x + 1.0, length), true)
		var step := next - prev
		var edge := Vector3(-step.z, 0.0, step.x).normalized()
		_check(absf(step.y) / Vector2(step.x, step.z).length() < 0.22, "bounded safe road grade at %s" % i)
		for lateral in [-5.0, 0.0, 5.0]:
			var p: Vector3 = point + edge * float(lateral)
			if x >= road.BANK_START_M and x <= road.BANK_END_M:
				# Weltraum-Steilkurve (11.12.): the lane lies on the banked frame.
				p = road.placement(curve, x, float(lateral)).origin
			var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 8.0, p - Vector3.UP * 8.0, 1)
			var hit := space.intersect_ray(q)
			_check(not hit.is_empty() and absf(hit.position.y - p.y) < 1.2, "road contact %s / %s" % [i, lateral])
	_check(max_y - min_y > 33.0, "route is genuinely three dimensional")
	# The banked section is really banked, and the rest of the road stays as built.
	var peak := 0.0
	for metre in range(int(road.BANK_START_M), int(road.BANK_END_M) + 1):
		peak = maxf(peak, absf(rad_to_deg(road.bank_roll(curve, float(metre)))))
	_check(peak > 29.0 and peak < 36.0, "Weltraum-Steilkurve banks 29 to 36 degrees (%.1f)" % peak)
	var flat_error := 0.0
	for metre in range(0, int(length), 5):
		if metre >= int(road.BANK_START_M) and metre <= int(road.BANK_END_M):
			continue
		var at := float(metre)
		var ahead := (curve.sample_baked(fposmod(at + 0.5, length), true) -
			curve.sample_baked(fposmod(at - 0.5, length), true)).normalized()
		var flat_side := Vector3(-ahead.z, 0.0, ahead.x).normalized()
		var frame: Transform3D = road.placement(curve, at, 5.0)
		flat_error = maxf(flat_error, frame.origin.distance_to(curve.sample_baked(at, true) + flat_side * 5.0)
			+ (frame.basis.x - flat_side).length())
	_check(flat_error < 0.0001, "road outside the banked section keeps its original frame (%.6f)" % flat_error)
	circuit.queue_free()
	await process_frame
	print("[PortalRoad] %d checks; %d failures; length %.3f m; relief %.1f m" % [checked, failures.size(), length, max_y - min_y])
	for x in failures.slice(0, 15):
		printerr(x)
	quit(0 if failures.is_empty() else 1)
