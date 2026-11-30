extends SceneTree
## Checks the actual authored mesh; this is not a rendered-world acceptance.
const FINISH = preload("res://scripts/games/kart_catalog_material_finish.gd")
const FORMS = preload("res://scripts/games/kart_catalog_landforms.gd")
const EXPECTED_TRIANGLES: int = 1568


func _init() -> void:
	var mesh: ArrayMesh = FORMS.dune_mesh()
	var errors: Array[String] = []
	if mesh == null:
		print(JSON.stringify({"scope": "actual_dune_geometry", "errors": ["The authored dune mesh is null."], "visual_acceptance": false, "world_built": false}))
		quit(1)
		return
	var surface_count: int = mesh.get_surface_count()
	if surface_count != 1:
		errors.append("The authored dune must have exactly one surface.")
	elif mesh.surface_get_primitive_type(0) != Mesh.PRIMITIVE_TRIANGLES:
		errors.append("The authored dune surface must contain triangles.")
	var faces: PackedVector3Array = mesh.get_faces()
	if faces.is_empty() or faces.size() != EXPECTED_TRIANGLES * 3:
		errors.append("The authored dune must contain exactly %d nonempty triangles." % EXPECTED_TRIANGLES)
	var invalid_corners: int = 0
	var degenerate_faces: int = 0
	for i in range(0, maxi(0, faces.size() - 2), 3):
		var a: Vector3 = faces[i]
		var b: Vector3 = faces[i + 1]
		var c: Vector3 = faces[i + 2]
		for corner: Vector3 in [a, b, c]:
			if not corner.is_finite():
				invalid_corners += 1
		if a.is_finite() and b.is_finite() and c.is_finite():
			if (b - a).cross(c - a).length() < 0.000001:
				degenerate_faces += 1
	if invalid_corners > 0:
		errors.append("Every corner of every authored triangle must be finite.")
	if degenerate_faces > 0:
		errors.append("Authored dune triangles must have nonzero area.")
	var bounds: AABB = mesh.get_aabb()
	if not bounds.position.is_finite() or not bounds.size.is_finite():
		errors.append("The actual mesh bounds must be finite.")
	elif bounds.position.x < -1.001 or bounds.end.x > 1.001 or bounds.position.z < -1.001 or bounds.end.z > 1.001 or bounds.position.y < -0.001 or bounds.end.y > 1.001:
		errors.append("The authored dune exceeds its original normalized bounds.")
	print(JSON.stringify({"scope": "actual_dune_geometry_and_material_source",
		"surfaces": surface_count, "faces": faces.size() / 3,
		"expected_faces": EXPECTED_TRIANGLES, "invalid_corners": invalid_corners,
		"degenerate_faces": degenerate_faces, "errors": errors,
		"profiles": FINISH.PROFILES.keys(), "visual_acceptance": false, "world_built": false}))
	if errors.is_empty():
		print("CATALOG_DUNE_GEOMETRY_OK")
	quit(0 if errors.is_empty() else 1)
