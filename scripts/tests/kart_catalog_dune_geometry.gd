extends SceneTree
const FINISH = preload("res://scripts/games/kart_catalog_material_finish.gd")
const FORMS = preload("res://scripts/games/kart_catalog_landforms.gd")
func _init() -> void:
	var mesh: ArrayMesh = FORMS.dune_mesh()
	var faces: PackedVector3Array = mesh.get_faces()
	var bad := 0
	for i in range(0, faces.size(), 3):
		if not faces[i].is_finite() or (faces[i + 1] - faces[i]).cross(faces[i + 2] - faces[i]).length() < 0.000001:
			bad += 1
	var bounds: AABB = mesh.get_aabb()
	if bounds.position.x < -1.001 or bounds.end.x > 1.001 or bounds.position.z < -1.001 or bounds.end.z > 1.001 or bounds.position.y < -0.001 or bounds.end.y > 1.001:
		bad += 1
	print(JSON.stringify({"scope": "actual_dune_geometry_and_material_source", "faces": faces.size() / 3, "invalid_faces_or_bounds": bad, "profiles": FINISH.PROFILES.keys(), "visual_acceptance": false, "world_built": false}))
	if bad == 0:
		print("CATALOG_DUNE_GEOMETRY_OK")
	quit(0 if bad == 0 else 1)
