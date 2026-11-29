extends SceneTree
## Actual production-world coast mesh / nominal racing-camera geometry.
## This does not replace the real first-passage images or a visual review.
const SETTLEMENTS = preload("res://scripts/games/kart_reference_settlements.gd")
var failures: Array[String] = []
var output: String = "user://reference_settlement_visibility.json"


func _initialize() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--output="):
			output = argument.trim_prefix("--output=")
	call_deferred("_run")


func _check(value: bool, message: String) -> void:
	if not value:
		failures.append(message)


func _clear(from: Vector3, to: Vector3, meshes: Array[Dictionary]) -> bool:
	for entry: Dictionary in meshes:
		var inverse: Transform3D = entry.inverse
		var a: Vector3 = inverse * from
		var b: Vector3 = inverse * to
		var bounds: AABB = entry.bounds
		if not bounds.intersects_segment(a, b):
			continue
		var faces: PackedVector3Array = entry.faces
		for index in range(0, faces.size(), 3):
			if Geometry3D.segment_intersects_triangle(a, b, faces[index], faces[index + 1], faces[index + 2]) != null:
				return false
	return true


func _in_view(camera: Vector3, focus: Vector3, up: Vector3, target: Vector3) -> bool:
	var view: Basis = Basis.looking_at((focus - camera).normalized(), up)
	var p: Vector3 = view.inverse() * (target - camera)
	var forward: float = -p.z
	var half_height: float = forward * tan(deg_to_rad(60.0) * 0.5)
	return forward > 0.0 and absf(p.y) < half_height and absf(p.x) < half_height * 16.0 / 9.0


func _run() -> void:
	var world_script: Script = load("res://scripts/games/kart_world.gd")
	_check(world_script != null, "Actual production World failed to load.")
	if world_script == null:
		quit(1)
		return
	var world = world_script.new()
	root.add_child(world)
	await world.build(false, "apex_lagune", false, false)
	var report: Dictionary = world.get_meta(SETTLEMENTS.META, {})
	_check(str(report.get("revision", "")) == SETTLEMENTS.REVISION, "Current settlement builder was not used.")
	var sites: Array = report.get("sites", [])
	_check(sites.size() >= 8, "Fewer than eight road-visible supported house sites were built: " + str(report.get("omitted", [])))
	var architecture: Dictionary = world.get_meta("reference_authored_architecture", {})
	_check(int(architecture.get("instances", 0)) >= sites.size(), "Existing kit instances were not batched after settlement placement.")
	var meshes: Array[Dictionary] = []
	for node: Node in world.find_children("*", "MeshInstance3D", true, false):
		if str(node.name).begins_with("Cliff_") or str(node.name).begins_with("Terrace_") or str(node.name).begins_with("LagoonHeadland_"):
			var mesh: MeshInstance3D = node as MeshInstance3D
			meshes.append({"inverse": mesh.global_transform.affine_inverse(), "bounds": mesh.mesh.get_aabb(), "faces": mesh.mesh.get_faces()})
	_check(meshes.size() > 4, "Actual emitted coastal terrain was not available for ray tests.")
	var sections: Dictionary = {}
	var views: Array[Dictionary] = []
	for site: Dictionary in sites:
		sections[str(site.section)] = int(sections.get(str(site.section), 0)) + 1
		var visible: int = 0
		var approaches: Array[Dictionary] = []
		for lead: float in [58.0, 38.0, 24.0]:
			var d: float = fposmod(float(site.distance) - lead, float(world.length))
			var frame: Basis = world.frame(d)
			var at: Vector3 = world.position_at(d)
			var camera: Vector3 = at + frame.z * 4.8 + frame.y * 2.52
			var focus: Vector3 = world.position_at(d + 18.0) + frame.y * 1.05
			var facade: Vector3 = (site.front as Vector3) + Vector3.UP * 4.2
			var in_frustum: bool = _in_view(camera, focus, frame.y, facade)
			var clear: bool = _clear(camera, facade, meshes)
			if clear and in_frustum:
				visible += 1
			approaches.append({"distance": d, "lead_m": lead, "camera": camera,
				"facade": facade, "inside_nominal_frustum": in_frustum, "terrain_clear": clear})
		_check(visible > 0, "House at %.3fm is hidden from every nominal approach: %s" % [site.distance, str(approaches)])
		views.append({"site_distance": site.distance, "section": site.section, "visible_approaches": visible,
			"approaches": approaches})
	for section: String in ["double", "coast", "harbor"]:
		_check(int(sections.get(section, 0)) > 0, "Missing road-visible village on " + section)
	var result: Dictionary = {"scope": "actual_world_coast_and_nominal_chase_geometry",
		"engine": Engine.get_version_info(), "track": "apex_lagune", "course_length_m": world.length,
		"settlements": report, "architecture": architecture, "views": views,
		"failures": failures, "passed": failures.is_empty(),
		"rendered": false, "driven_lap": false, "visual_acceptance": false, "device_measurement": false}
	var file := FileAccess.open(output, FileAccess.WRITE)
	if file == null:
		_check(false, "Could not save actual settlement survey.")
	else:
		file.store_string(JSON.stringify(result, "\t") + "\n")
		file.close()
	world.queue_free()
	await process_frame
	if failures.is_empty():
		print("REFERENCE_SETTLEMENT_VISIBILITY_OK")
	else:
		print("REFERENCE_SETTLEMENT_VISIBILITY_FAILED ", JSON.stringify(failures))
	quit(0 if failures.is_empty() else 1)
