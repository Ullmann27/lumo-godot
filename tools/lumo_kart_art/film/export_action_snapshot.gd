extends "capture_action_section.gd"
## One original live pose for the permitted CPU film authoring renderer.
var source_commit := ""

func _capture() -> void:
	started_ms = Time.get_ticks_msec()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="): output = arg.trim_prefix("--output=")
		elif arg.begins_with("--section="): section = int(arg.trim_prefix("--section="))
		elif arg.begins_with("--sample-frame="): sample_frame = int(arg.trim_prefix("--sample-frame="))
		elif arg.begins_with("--source-commit="): source_commit = arg.trim_prefix("--source-commit=")
	story = load(get_script().resource_path.get_base_dir().path_join("action_storyboard.gd"))
	if not _check(story != null and section >= 0 and section < story.SECTIONS.size(), "Valid original section required"):
		quit(1)
		return
	if not _check(sample_frame >= 0 and sample_frame < story.SECTION_FRAMES, "One explicit action frame required"):
		quit(1)
		return
	if not _check(source_commit.length() == 40 and source_commit.is_valid_hex_number(false), "Explicit source revision required"):
		quit(1)
		return
	if not _check(output.is_absolute_path() and not DirAccess.dir_exists_absolute(output) and not FileAccess.file_exists(output), "Fresh absolute snapshot output required"):
		quit(1)
		return
	if not _check(DirAccess.make_dir_recursive_absolute(output) == OK, "Create fresh snapshot directory"):
		quit(1)
		return
	await _build_scene()
	var row := {}
	for frame in range(sample_frame + 1):
		row = _pose(frame)
	await process_frame
	rows.append(row)
	var transfer_script: Script = load(get_script().resource_path.get_base_dir().path_join("scene_snapshot.gd"))
	var transfer = transfer_script.new()
	var snapshot: Node3D = transfer.build(world, float(sample_frame) / float(story.FPS), camera.global_transform)
	var view := Camera3D.new()
	view.name = "OpeningCamera"
	view.transform = camera.global_transform
	view.fov = camera.fov
	view.near = camera.near
	view.far = camera.far
	view.keep_aspect = Camera3D.KEEP_HEIGHT
	snapshot.add_child(view)
	root.add_child(snapshot)
	failures.append_array(transfer.failures)
	var path := output.path_join("original-scene.glb")
	if failures.is_empty():
		var document := GLTFDocument.new()
		document.image_format = "PNG"
		var state := GLTFState.new()
		_check(document.append_from_scene(snapshot, state) == OK, "Export actual transformed surfaces")
		if failures.is_empty():
			_check(document.write_to_filesystem(state, path) == OK, "Write original scene GLB")
	var report := {"schema": "lumo.kart-cpu-snapshot/v1", "source_commit_argument": source_commit,
		"source_revision_requires_external_verification": true, "engine": Engine.get_version_info().string,
		"track": str(story.SECTIONS[section].track), "section": section, "frame": sample_frame,
		"state": row, "meshes": transfer.mesh_rows, "materials": transfer.material_rows,
		"sky_color": [world.definition.sky.r, world.definition.sky.g, world.definition.sky.b],
		"mesh_instances": transfer.node_count, "multimesh_instances": transfer.instance_count,
		"actual_skinned_vertices": transfer.skinned_vertices, "unique_geometry_triangles": transfer.triangle_count,
		"nonmesh_visual_nodes_not_transferred": transfer.unsupported_nodes,
		"text_transfers": transfer.text_rows, "shader_time": transfer.shader_time,
		"native_raster_equivalent": false, "complete_film_accepted": false,
		"glb_sha256": FileAccess.get_sha256(path) if FileAccess.file_exists(path) else "",
		"exporter_sha256": FileAccess.get_sha256(get_script().resource_path),
		"transfer_sha256": FileAccess.get_sha256(transfer_script.resource_path),
		"storyboard_sha256": FileAccess.get_sha256(story.resource_path), "failures": failures,
		"elapsed_ms": Time.get_ticks_msec() - started_ms}
	var file := FileAccess.open(output.path_join("snapshot.json"), FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(report, "\t") + "\n")
		file.close()
	else:
		_check(false, "Write snapshot receipt")
	snapshot.queue_free()
	await _finish()
