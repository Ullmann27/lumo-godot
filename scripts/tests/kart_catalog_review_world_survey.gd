extends SceneTree
## Actual-world placement check for the bounded legacy visual review.
## Builds production scenery at the same high geometry setting as the captures.
## No race, camera pose, image, target-device or visual-quality result is produced.
const WORLD = preload("res://scripts/games/kart_world.gd")
const TRACKS = preload("res://scripts/games/kart_tracks.gd")
const PLAN = preload("res://scripts/tests/kart_catalog_review_plan.gd")
const FINISH = preload("res://scripts/games/kart_catalog_material_finish.gd")
var failures: Array[String] = []
var report_path: String = "user://catalog_review_world_survey.json"


func _initialize() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--output="):
			report_path = argument.trim_prefix("--output=")
	call_deferred("_run")


func _run() -> void:
	var report: Dictionary = {"schema": "lumo.kart.catalog_review_world_survey.v1",
		"engine": Engine.get_version_info(), "rendering_method": RenderingServer.get_current_rendering_method(),
		"date_utc": Time.get_datetime_string_from_system(true), "plan_revision": PLAN.REVISION,
		"geometry_profile": "high", "geometry_only": false, "tracks": [],
		"played_lap": false, "images_captured": false, "visual_acceptance": false,
		"target_device_performance_measured": false}
	var ids: Array[String] = []
	for id: String in TRACKS.IDS:
		if PLAN.has(id):
			ids.append(id)
	if ids.size() != 18 or PLAN.SELECTORS.size() != 18:
		failures.append("The actual catalog and review selector must both cover all eighteen legacy IDs.")
	for id: String in ids:
		var world := WORLD.new()
		root.add_child(world)
		var began: int = Time.get_ticks_msec()
		await world.build(false, id, false, false)
		var plan: Dictionary = PLAN.plan(world)
		var entry: Dictionary = {"track": id, "length_m": world.length,
			"build_ms": Time.get_ticks_msec() - began, "decoration_count": world.decoration_count,
			"low_detail": world.low_detail, "geometry_only": world._only_geometry,
			"landmark_metadata": world.get_meta("catalog_quality_pass", {}),
			"plan": plan, "errors": plan.errors.duplicate()}
		if world.low_detail or world._only_geometry:
			entry.errors.append("Actual high production geometry was not built.")
		if plan.views.size() != 2:
			entry.errors.append("The built world did not resolve exactly two review views.")
		if FINISH.applies(id):
			var material_report: Dictionary = world.get_meta(FINISH.META, {})
			entry["material_finish"] = material_report
			if material_report.is_empty() or material_report.has("error"):
				entry.errors.append("The final production material hook did not complete: " + str(material_report.get("error", "missing report")))
			if int(material_report.get("environment_count", 0)) != 1:
				entry.errors.append("Material correction did not use exactly one existing environment.")
			if id in ["desert_drift", "crystal_canyon"]:
				var forms: Dictionary = material_report.get("scenery_materials", {})
				if int(forms.get("scenery_batches", 0)) < 1 or int(forms.get("warning_batches_changed", -1)) != 0:
					entry.errors.append("Authored landform batches are absent or warning isolation was lost.")

		for view: Dictionary in plan.views:
			var sample: Vector3 = world.position_at(float(view.distance))
			var basis: Basis = world.frame(float(view.distance))
			view["road_position"] = [sample.x, sample.y, sample.z]
			view["road_width_m"] = world.road_width_at(float(view.distance))
			view["road_frame_determinant"] = basis.determinant()
			if not sample.is_finite() or not basis.is_finite() or absf(basis.determinant()) < 0.9:
				entry.errors.append("Invalid actual 3D road frame at " + str(view.key))
		for message: String in entry.errors:
			failures.append(id + ": " + message)
		report.tracks.append(entry)
		print("[CatalogReviewWorld] " + JSON.stringify({"track": id, "views": plan.views.size(),
			"errors": entry.errors, "build_ms": entry.build_ms}))
		world.queue_free()
		await process_frame
		await process_frame
	report["failures"] = failures
	report["builder_contract_passed"] = failures.is_empty()
	# Runtime preload/parser errors may not change Godot's process exit code.
	# Only tools/qa/run_godot_probe.py's strict log scan accepts this probe.
	report["status"] = "PENDING_STRICT_ERROR_SCAN"
	var path: String = ProjectSettings.globalize_path(report_path)
	var make_error: Error = DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	if make_error != OK:
		failures.append("Cannot create survey report directory: " + str(make_error))
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		failures.append("Cannot write survey report: " + path)
	else:
		file.store_string(JSON.stringify(report, "\t") + "\n")
		file.close()
	if failures.is_empty():
		print("CATALOG_REVIEW_WORLD_SURVEY_OK")
	else:
		print("CATALOG_REVIEW_WORLD_SURVEY_FAILED " + JSON.stringify(failures))
	quit(0 if failures.is_empty() else 1)
