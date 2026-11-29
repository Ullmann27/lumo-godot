extends SceneTree
## Builds actual Sonnenhafen. The original triangle mesh and architecture
## batches are the test authorities, not an analytic or fabricated terrain.
const GROUNDING = preload("res://scripts/games/kart_catalog_pavilion_grounding.gd")
var failures: Array[String] = []
var observations: Array[Dictionary] = []
var output: String = "user://catalog_pavilion_grounding.json"


func _initialize() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--output="):
			output = argument.trim_prefix("--output=")
	call_deferred("_run")


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)


func _has_post(world, top: Vector3, bottom: Vector3) -> bool:
	var expected_origin: Vector3 = (top + bottom) * 0.5
	var expected_scale := Vector3(0.62, top.y - bottom.y, 0.62)
	for group: Dictionary in world.groups.values():
		if str(group.kind) != "cylinder":
			continue
		for transform: Transform3D in group.transforms:
			if transform.origin.distance_to(expected_origin) < 0.001 and transform.basis.get_scale().distance_to(expected_scale) < 0.001:
				return true
	return false


func _inspect(world) -> void:
	var report: Dictionary = world.get_meta("catalog_quality_pass", {})
	_check(str(report.get("grounding_revision", "")) == GROUNDING.REVISION, "Actual pavilion grounding pass is missing.")
	var sites: Array = report.get("sites", [])
	_check(sites.size() == 3, "All three existing pavilion landmarks must retain a valid supported site.")
	var context: Dictionary = GROUNDING.prepare(world)
	_check(not context.has("error"), "Actual emitted terrain cannot be queried.")
	if context.has("error"):
		return
	var support_count: int = 0
	var largest_contact_error: float = 0.0
	var overlaps: Array[Dictionary] = []
	var missing_posts: int = 0
	for site: Dictionary in sites:
		var placement: Dictionary = site.get("grounding", {})
		_check(bool(placement.get("valid", false)), "A pavilion was installed without a valid grounding plan.")
		_check(str(placement.get("geometry_source", "")) == "actual_emitted_mesh", "Pavilion contact did not use emitted terrain.")
		if placement.is_empty():
			continue
		var bounds: AABB = placement.bounds
		for corner: Vector3 in placement.footprint:
			var nearest: Vector2 = world._nearest_horizontal(corner)
			var road_d: float = float(world._road_distances[int(nearest.y)])
			_check(nearest.x >= float(world.road_width_at(road_d)) * 0.5 + 1.0, "Supported pavilion intrudes into an actual road deck.")
		for previous: Dictionary in report.get("existing_architecture_checked", []):
			# Resolve the original batch instance again from the completed world.
			# The source index is stable because this pass only appends instances.
			var key: String = str(previous.group)
			var index: int = int(previous.index)
			var group: Dictionary = world.groups[key]
			var transform: Transform3D = group.transforms[index]
			var current_bounds: AABB = transform * world._shape(str(group.kind)).get_aabb()
			if bounds.intersects(current_bounds):
				overlaps.append({"distance": site.distance, "group": key, "instance": index})
		var supports: Array = placement.supports
		_check(supports.size() == 6, "Each pavilion requires its six actual footing contacts.")
		for support: Dictionary in supports:
			var top: Vector3 = support.top
			var bottom: Vector3 = support.bottom
			var ground: Vector3 = support.ground
			var sampled: Variant = GROUNDING.ground_at(context, top)
			_check(sampled != null, "Installed footing lies outside emitted terrain.")
			if sampled == null:
				continue
			var error: float = ground.distance_to(Vector3(sampled))
			largest_contact_error = maxf(largest_contact_error, error)
			_check(bottom.y < Vector3(sampled).y and top.y > Vector3(sampled).y, "Actual terrain does not meet the pavilion post.")
			if not _has_post(world, top, bottom):
				missing_posts += 1
			support_count += 1
	_check(largest_contact_error < 0.001, "Pavilion ground contact differs from actual mesh.")
	_check(overlaps.is_empty(), "Pavilion footprint overlaps pre-existing architecture.")
	_check(missing_posts == 0, "A reported supporting post was not actually emitted.")
	observations.append({"track": "sonnenhafen", "low_detail": world.low_detail,
		"sites": sites.size(), "actual_posts": support_count - missing_posts,
		"largest_contact_error_m": largest_contact_error, "overlaps": overlaps,
		"existing_architecture_instances_checked": report.get("existing_architecture_checked", []).size(),
		"visual_acceptance": false})


func _run() -> void:
	var world_script: Script = load("res://scripts/games/kart_world.gd")
	if world_script == null:
		push_error("Actual World cannot be loaded.")
		quit(1)
		return
	for low: bool in [false, true]:
		var world = world_script.new()
		root.add_child(world)
		await world.build(low, "sonnenhafen", false, false)
		_inspect(world)
		world.queue_free()
		await process_frame
	var result: Dictionary = {"engine": Engine.get_version_info(),
		"scope": "actual emitted terrain, existing architecture and pavilion support geometry",
		"passed": failures.is_empty(), "failures": failures, "worlds": observations,
		"visual_acceptance": false, "device_measurement": false}
	DirAccess.make_dir_recursive_absolute(output.get_base_dir())
	var file := FileAccess.open(output, FileAccess.WRITE)
	if file == null:
		failures.append("Cannot write report: " + output)
	else:
		file.store_string(JSON.stringify(result, "\t") + "\n")
	if failures.is_empty():
		print("CATALOG_PAVILION_GROUNDING_OK ", JSON.stringify(result))
	else:
		for failure: String in failures:
			push_error(failure)
	quit(0 if failures.is_empty() else 1)
