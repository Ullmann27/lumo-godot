extends SceneTree
const ROAD := preload("res://scripts/games/kart_portal/portal_road.gd")
const CITY := preload("res://scripts/games/kart_portal/portal_city.gd")
var checks := 0
var bad: PackedStringArray = []
func _initialize() -> void:
	call_deferred("_run")

func _require(test: bool, label: String) -> void:
	checks += 1
	if not test:
		bad.append(label)

func _run() -> void:
	var curve := ROAD.make_curve()
	var high := CITY.build(curve, false)
	var low := CITY.build(curve, true)
	root.add_child(high)
	root.add_child(low)
	var deep := high.get_node_or_null("Ozeanwelt")
	var light := low.get_node_or_null("Ozeanwelt")
	if deep == null or light == null:
		printerr("[PortalOcean] ocean is not connected")
		high.queue_free()
		low.queue_free()
		await process_frame
		quit(1)
		return
	for stage in [deep, light]:
		for name in ["Tauchportal", "Korallenbogen", "Wrack"]:
			var anchor: Node = stage.get_node_or_null(name)
			_require(anchor != null and anchor.get_node_or_null("Originalmodell") != null,
				"authored scene mounted: " + name)
			if anchor != null:
				var d: float = anchor.get_meta("road_metres")
				_require(d >= 1200.0 and d < 1800.0, "anchor inside ocean segment")
		var top := stage.get_node_or_null("Wasserlicht") as MeshInstance3D
		_require(top != null and top.mesh.get_surface_count() == 1, "continuous water top exists")
	var fish := deep.get_node("Fischschwarm") as MultiMeshInstance3D
	var mobile := light.get_node("Fischschwarm") as MultiMeshInstance3D
	_require(fish.multimesh.instance_count == 36 and mobile.multimesh.instance_count == 16, "graphics profile actually reduces fish instances")
	var before: Transform3D = deep.fish_pose(0)
	deep.advance(0.25, true)
	_require(deep.fish_pose(0).origin.distance_to(before.origin) > 0.05, "fish swim at real simulation time")
	var paused: Transform3D = deep.fish_pose(0)
	deep.advance(0.25, false)
	_require(deep.fish_pose(0).is_equal_approx(paused), "pause freezes fish animation")
	deep.advance(-1.0, true)
	_require(deep.fish_pose(0).is_equal_approx(paused), "negative time does not rewind fish")
	high.queue_free()
	low.queue_free()
	await process_frame
	print("[PortalOcean] %d checks; %d failures" % [checks, bad.size()])
	for issue in bad:
		printerr(issue)
	quit(1 if not bad.is_empty() else 0)
