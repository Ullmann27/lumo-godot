extends SceneTree

const ROAD := preload("res://scripts/games/kart_portal/portal_road.gd")
const CITY := preload("res://scripts/games/kart_portal/portal_city.gd")
var failures: PackedStringArray = []
var checks := 0

func _initialize() -> void:
	call_deferred("_run")

func _require(test: bool, label: String) -> void:
	checks += 1
	if not test:
		failures.append(label)

func _run() -> void:
	var curve := ROAD.make_curve()
	var high := CITY.build(curve, false)
	var low := CITY.build(curve, true)
	root.add_child(high)
	root.add_child(low)
	var jungle := high.get_node_or_null("Dschungelwelt")
	var low_jungle := low.get_node_or_null("Dschungelwelt")
	if jungle == null or low_jungle == null:
		printerr("[PortalJungle] Dschungelwelt is not attached after the first portal")
		high.queue_free()
		low.queue_free()
		await process_frame
		quit(1)
		return
	for stage in [high, low]:
		for name in ["DschungelBodenLinks", "DschungelBodenRechts"]:
			var ground := stage.get_node_or_null(name) as MeshInstance3D
			_require(ground != null and ground.mesh.get_surface_count() == 1, "continuous roadside soil: " + name)
	_require(jungle.get_child_count() >= 16, "high profile has layered roadside silhouettes")
	_require(low_jungle.get_child_count() >= 8 and low_jungle.get_child_count() < jungle.get_child_count(),
		"low profile retains the biome with fewer instances")
	for stage in [jungle, low_jungle]:
		for child in stage.get_children():
			var d: float = child.get_meta("road_metres")
			var offset: float = child.get_meta("road_lateral")
			_require(d >= 600.0 and d < 1200.0, "asset in jungle span: " + child.name)
			_require(child.get_child_count() == 1 and child.get_child(0).get_child_count() > 0,
				"actual model scene instantiated: " + child.name)
			_require(absf(child.position.distance_to(curve.sample_baked(d, true)) - absf(offset)) < 0.02,
				"asset is aligned to the real course frame")
			if not is_zero_approx(offset):
				_require(absf(offset) - float(child.get_meta("width_m")) * 0.5 >= ROAD.HALF_WIDTH + 1.0,
					"measured model width leaves protected road margin")
	var first := jungle.get_node("Tempelausgang")
	_require(first.get_meta("road_metres") > 600.0 and first.get_meta("road_metres") < 630.0,
		"theme changes immediately after the portal")
	_require(first.get_meta("model_path") != low_jungle.get_node("Tempelausgang").get_meta("model_path"),
		"lower profile uses the true authored LOD")
	high.queue_free()
	low.queue_free()
	await process_frame
	print("[PortalJungle] %d checks, %d failures" % [checks, failures.size()])
	for issue in failures:
		printerr(issue)
	quit(1 if not failures.is_empty() else 0)
