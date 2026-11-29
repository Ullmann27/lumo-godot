extends SceneTree
## Builds the real World and complete reference scenery using the headless
## renderer. This catches runtime builder errors; it is not a visual acceptance.
const WORLD = preload("res://scripts/games/kart_world.gd")
const COURSES = preload("res://scripts/games/kart_reference_courses.gd")
var failed: bool = false


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var report: Dictionary = {"engine": Engine.get_version_info(), "date_utc": Time.get_datetime_string_from_system(true),
		"renderer": "headless", "visual_acceptance": false, "played_lap": false, "tracks": []}
	for id: String in COURSES.IDS:
		var world := WORLD.new()
		root.add_child(world)
		var began: int = Time.get_ticks_msec()
		await world.build(true, id, false, false)
		var entry: Dictionary = {"id": id, "build_ms": Time.get_ticks_msec() - began,
			"mesh_instances": 0, "colliders": 0, "instance_batches": 0,
			"decorations": world.decoration_count, "length_m": world.length,
			"built": world.get_meta("reference_environment_built", false)}
		_count(world, entry)
		if not bool(entry.built) or int(entry.colliders) < 20 or int(entry.decorations) < 100:
			failed = true
			push_error("Incomplete reference environment: " + id)
		report.tracks.append(entry)
		print("REFERENCE_ENVIRONMENT ", JSON.stringify(entry))
		world.queue_free()
		await process_frame
	# Godot may continue after errors in lazily used preloads. Only the outer
	# strict log scanner can promote this builder result to acceptance.
	report.builder_checks_passed = not failed
	report.accepted = false
	report.status = "PENDING_STRICT_ERROR_SCAN"
	var file := FileAccess.open("res://docs/quality_refresh/evidence/environment_build.json", FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(report, "\t"))
	quit(1 if failed else 0)


func _count(node: Node, entry: Dictionary) -> void:
	if node is MeshInstance3D:
		entry.mesh_instances += 1
	if node is CollisionShape3D:
		entry.colliders += 1
	if node is MultiMeshInstance3D:
		entry.instance_batches += 1
	for child in node.get_children():
		_count(child, entry)
