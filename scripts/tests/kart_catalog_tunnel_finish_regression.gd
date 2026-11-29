extends SceneTree
## Real production-world gate: existing vault faces keep their authoritative
## positions/winding while two observed walls gain metre-scaled surface detail.
const TUNNELS = preload("res://scripts/games/kart_adventure_tunnels.gd")
const FINISH = preload("res://scripts/games/kart_catalog_tunnel_finish.gd")
var failures: Array[String] = []
var observations: Array[Dictionary] = []
var output: String = "user://catalog_tunnel_finish.json"


func _initialize() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--output="):
			output = argument.trim_prefix("--output=")
	call_deferred("_run")


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)


func _inspect(world) -> void:
	var id: String = str(world.track_id)
	var passage: Node3D = world.get_node_or_null("AdventureTunnel")
	_check(passage != null, id + ": actual AdventureTunnel is missing.")
	if passage == null:
		return
	var vault: MeshInstance3D = passage.get_node_or_null("ContinuousInnerVault")
	_check(vault != null and vault.mesh != null, id + ": actual vault mesh is missing.")
	if vault == null or vault.mesh == null:
		return
	_check(vault.mesh.get_surface_count() == 1, id + ": vault must remain a single drawing surface.")
	var material := vault.material_override as ShaderMaterial
	_check(material != null and material.shader == FINISH.SURFACE, id + ": authored wall material was not applied.")
	if material == null:
		return
	_check(bool(material.get_shader_parameter("masonry")) == (id == "jungle_temple"), id + ": two themes lost their individual material treatment.")
	_check(bool(material.get_shader_parameter("fine_detail")) == not bool(world.low_detail), id + ": low detail must omit subpixel relief.")
	var metrics: Dictionary = passage.get_meta("adventure_tunnel")
	var arrays: Array = vault.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var sections: int = int(metrics.sections)
	var segments: int = int(metrics.ring_segments)
	var expected_vertices: int = sections * (segments + 2) * 6
	_check(vertices.size() == expected_vertices, id + ": existing vault triangle count changed.")
	_check(uv.size() == vertices.size(), id + ": metre coordinates are missing from actual emitted vertices.")
	if uv.size() != vertices.size() or vertices.size() != expected_vertices:
		return
	var start: float = float(metrics.start)
	var finish: float = float(metrics.end)
	var palette: Array = TUNNELS.PALETTES[str(metrics.theme)]
	var cursor: int = 0
	var max_position_error: float = 0.0
	var max_uv_error: float = 0.0
	var max_palette_error: float = 0.0
	var bad_winding: int = 0
	for section in range(sections):
		var d0: float = lerpf(start, finish, float(section) / sections)
		var d1: float = lerpf(start, finish, float(section + 1) / sections)
		var a: PackedVector3Array = TUNNELS.cross_section(world, d0, segments)
		var b: PackedVector3Array = TUNNELS.cross_section(world, d1, segments)
		var arc_a: float = 0.0
		var arc_b: float = 0.0
		for side in range(a.size() - 1):
			var next_a: float = arc_a + a[side].distance_to(a[side + 1])
			var next_b: float = arc_b + b[side].distance_to(b[side + 1])
			var points: Array[Vector3] = [a[side], b[side], b[side + 1], a[side + 1]]
			var coords := PackedVector2Array([Vector2(d0, arc_a), Vector2(d1, arc_b), Vector2(d1, next_b), Vector2(d0, next_a)])
			var tint: Color = Color(palette[0]).lerp(Color(palette[1]), 0.13 + float((side + section / 3) % 3) * 0.065)
			for index: int in [0, 2, 1, 0, 3, 2]:
				max_position_error = maxf(max_position_error, vertices[cursor].distance_to(points[index]))
				max_uv_error = maxf(max_uv_error, uv[cursor].distance_to(coords[index]))
				var actual: Color = colors[cursor]
				max_palette_error = maxf(max_palette_error, maxf(absf(actual.r - tint.r), maxf(absf(actual.g - tint.g), absf(actual.b - tint.b))))
				cursor += 1
			arc_a = next_a
			arc_b = next_b
	for i in range(0, vertices.size(), 3):
		if (vertices[i + 1] - vertices[i]).cross(vertices[i + 2] - vertices[i]).dot(normals[i]) >= 0.0:
			bad_winding += 1
	_check(max_position_error < 0.001, id + ": material finish moved the actual road-derived vault.")
	_check(max_uv_error < 0.001, id + ": wall texture coordinates do not use the real vault metres.")
	_check(max_palette_error < 0.005, id + ": original vertex palette changed.")
	_check(bad_winding == 0, id + ": inward vault faces lost their clockwise front winding.")
	var changed_material_nodes: int = 0
	for node: Node in passage.get_children():
		if node is GeometryInstance3D:
			var node_material: Material = (node as GeometryInstance3D).material_override
			if node_material is ShaderMaterial and (node_material as ShaderMaterial).shader == FINISH.SURFACE:
				changed_material_nodes += 1
		_check(not node is CollisionObject3D, id + ": material treatment added a collision object.")
	_check(changed_material_nodes == 1, id + ": finish changed decoration or warning materials.")
	observations.append({"track": id, "low_detail": world.low_detail,
		"vertices": vertices.size(), "changed_material_nodes": changed_material_nodes,
		"max_position_error_m": max_position_error, "max_uv_error_m": max_uv_error,
		"max_palette_error": max_palette_error, "bad_winding": bad_winding,
		"visual_acceptance": false})


func _run() -> void:
	var world_script: Script = load("res://scripts/games/kart_world.gd")
	if world_script == null:
		push_error("Actual production World could not be loaded.")
		quit(1)
		return
	for id: String in ["jungle_temple", "crystal_canyon"]:
		for low: bool in [false, true]:
			var world = world_script.new()
			root.add_child(world)
			await world.build(low, id, false, false)
			_inspect(world)
			world.queue_free()
			await process_frame
	var report: Dictionary = {"engine": Engine.get_version_info(),
		"scope": "actual production vault geometry and material contract",
		"passed": failures.is_empty(), "failures": failures, "worlds": observations,
		"visual_acceptance": false, "target_device_measured": false}
	DirAccess.make_dir_recursive_absolute(output.get_base_dir())
	var file := FileAccess.open(output, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(report, "\t"))
	else:
		failures.append("Cannot write report: " + output)
	if failures.is_empty():
		print("CATALOG_TUNNEL_FINISH_OK ", JSON.stringify(report))
	else:
		for failure: String in failures:
			push_error(failure)
	quit(0 if failures.is_empty() else 1)
