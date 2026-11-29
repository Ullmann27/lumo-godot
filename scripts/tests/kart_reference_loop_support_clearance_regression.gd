extends SceneTree
## Runs the production support builder against the actual physical loop rows.
## Recording the generated beams avoids importing or rendering unrelated scenery.
const LOOP = preload("res://scripts/games/kart_physical_loop.gd")
const ENVIRONMENT = preload("res://scripts/games/kart_reference_environment.gd")

class RecordingWorld:
	extends "res://scripts/games/kart_world.gd"
	var record_supports: bool = false
	var support_beams: Array[Dictionary] = []
	func _beam(a: Vector3, b: Vector3, width: float, color: Color, glow: bool = false) -> void:
		if record_supports:
			support_beams.append({"from": a, "to": b, "width": width})
		else:
			super._beam(a, b, width, color, glow)
	func _prop(kind: String, at: Vector3, size: Vector3, color: Color,
			basis: Basis = Basis.IDENTITY, glow: bool = false) -> void:
		if not record_supports:
			super._prop(kind, at, size, color, basis, glow)

var output: String = "/tmp/lumo-loop-support-clearance.json"
var builder_path: String = ""
const CLEAR_HEIGHT: float = 3.6


func _initialize() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--report="):
			output = argument.trim_prefix("--report=")
		elif argument.begins_with("--builder="):
			builder_path = argument.trim_prefix("--builder=")
	call_deferred("_run")


func _run() -> void:
	var world := RecordingWorld.new()
	root.add_child(world)
	await world.build(false, "tiefenrausch", true, false)
	var rows: Array = LOOP.deck_rows(world, world.loop_layout)
	world.record_supports = true
	var builder: Script = ENVIRONMENT if builder_path.is_empty() else load(builder_path)
	builder._loop_supports(world, world.loop_layout)
	var cells: Array[Dictionary] = _deck_cells(rows)
	var intersections: Array[Dictionary] = _intersections(world.support_beams, cells)
	# The independent box/triangle SAT must detect a deliberately crossing
	# physical beam; an empty report from a broken checker cannot pass.
	var control_at: Vector3 = LOOP.point(world, world.loop_layout, 0.85)
	var control_up: Vector3 = LOOP.frame_at(world, world.loop_layout, 0.85).y
	var control: Array[Dictionary] = [{"from": control_at - control_up * 5.0,
		"to": control_at + control_up * 5.0, "width": 1.4}]
	var positive_control: bool = not _intersections(control, cells).is_empty()
	var construction: Dictionary = world.get_meta("reference_loop_supports", {})
	var report: Dictionary = {"schema": "lumo.kart.loop_support_clearance.v1",
		"engine": Engine.get_version_info(), "deck_rows": rows.size(),
		"production_beams": world.support_beams.size(), "intersections": intersections,
		"positive_control_detected": positive_control, "construction": construction,
		"clear_height_m": CLEAR_HEIGHT, "builder_override": builder_path,
		"passed": intersections.is_empty() and rows.size() > 384 and positive_control
			and world.support_beams.size() >= 48 and construction.get("piers", []).size() == 18,
		"scope": "Actual full production beam boxes versus the actual deck/spine and 3.6m rider/camera corridor; independent triangle-box separating-axis test. No screenshot or device FPS claim"}
	DirAccess.make_dir_recursive_absolute(output.get_base_dir())
	var file := FileAccess.open(output, FileAccess.WRITE)
	if file == null:
		report.passed = false
	else:
		file.store_string(JSON.stringify(report, "\t") + "\n")
		file.close()
	print("REFERENCE_LOOP_SUPPORT_CLEARANCE ", JSON.stringify(report))
	print("REFERENCE_LOOP_SUPPORT_CLEARANCE_OK" if bool(report.passed) else "REFERENCE_LOOP_SUPPORT_CLEARANCE_FAILED")
	world.queue_free()
	await process_frame
	quit(0 if bool(report.passed) else 1)


func _deck_cells(rows: Array) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var face_indices: Array[int] = [0, 1, 2, 0, 2, 3, 4, 6, 5, 4, 7, 6,
		0, 3, 7, 0, 7, 4, 1, 5, 6, 1, 6, 2, 0, 4, 5, 0, 5, 1, 3, 2, 6, 3, 6, 7]
	for index in range(rows.size() - 1):
		var a: Dictionary = rows[index]
		var b: Dictionary = rows[index + 1]
		# No builder margin: these are the actual riding edges, the actual
		# 42cm loop spine, and the occupied volume above the driving surface.
		var corners: Array[Vector3] = [a.left - a.up * 0.42, a.right - a.up * 0.42,
			b.right - b.up * 0.42, b.left - b.up * 0.42,
			a.left + a.up * CLEAR_HEIGHT, a.right + a.up * CLEAR_HEIGHT,
			b.right + b.up * CLEAR_HEIGHT, b.left + b.up * CLEAR_HEIGHT]
		var bounds: AABB = AABB(corners[0], Vector3.ZERO)
		for corner: Vector3 in corners:
			bounds = bounds.expand(corner)
		var faces := PackedVector3Array()
		for corner_index: int in face_indices:
			faces.append(corners[corner_index])
		result.append({"row": index, "u_from": a.u, "u_to": b.u,
			"bounds": bounds, "faces": faces})
	return result


func _intersections(beams: Array[Dictionary], cells: Array[Dictionary]) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for beam_index in range(beams.size()):
		var beam: Dictionary = beams[beam_index]
		var delta: Vector3 = beam.to - beam.from
		var up: Vector3 = Vector3.RIGHT if absf(delta.normalized().dot(Vector3.UP)) > 0.99 else Vector3.UP
		var basis: Basis = Basis.looking_at(delta.normalized(), up)
		var center: Vector3 = (beam.from + beam.to) * 0.5
		var inverse: Transform3D = Transform3D(basis, center).affine_inverse()
		var half: Vector3 = Vector3(float(beam.width), float(beam.width), delta.length()) * 0.5
		var bounds: AABB = AABB(center, Vector3.ZERO)
		for x: float in [-1.0, 1.0]:
			for y: float in [-1.0, 1.0]:
				for z: float in [-1.0, 1.0]:
					bounds = bounds.expand(center + basis * (half * Vector3(x, y, z)))
		for cell: Dictionary in cells:
			if not bounds.intersects(cell.bounds):
				continue
			var faces: PackedVector3Array = cell.faces
			for index in range(0, faces.size(), 3):
				if _triangle_box(inverse * faces[index], inverse * faces[index + 1],
						inverse * faces[index + 2], half):
					found.append({"beam_index": beam_index, "beam": beam,
						"deck_row": cell.row, "loop_u_from": cell.u_from, "loop_u_to": cell.u_to})
					break
	return found


func _triangle_box(a: Vector3, b: Vector3, c: Vector3, half: Vector3) -> bool:
	# SAT is independent of the builder's segment-vs-inflated-prism test.
	var edges: Array[Vector3] = [b - a, c - b, a - c]
	var axes: Array[Vector3] = [Vector3.RIGHT, Vector3.UP, Vector3.BACK,
		edges[0].cross(edges[1])]
	for edge: Vector3 in edges:
		axes.append(edge.cross(Vector3.RIGHT))
		axes.append(edge.cross(Vector3.UP))
		axes.append(edge.cross(Vector3.BACK))
	for axis: Vector3 in axes:
		if axis.length_squared() < 0.00000001:
			continue
		var radius: float = half.dot(axis.abs())
		var low: float = minf(a.dot(axis), minf(b.dot(axis), c.dot(axis)))
		var high: float = maxf(a.dot(axis), maxf(b.dot(axis), c.dot(axis)))
		if low > radius + 0.00001 or high < -radius - 0.00001:
			return false
	return true
