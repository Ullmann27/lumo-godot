extends SceneTree
const ENVIRONMENT = preload("res://scripts/games/kart_reference_environment.gd")
func _init() -> void:
	var mesh: ArrayMesh = ENVIRONMENT._headland_mesh()
	var faces: PackedVector3Array = mesh.get_faces()
	var bad: int = 0
	for i in range(0, faces.size(), 3):
		if not faces[i].is_finite() or (faces[i + 1] - faces[i]).cross(faces[i + 2] - faces[i]).length() < 0.000001:
			bad += 1
	print(JSON.stringify({"scope": "actual_reference_environment_source_and_headland_geometry", "faces": faces.size() / 3, "invalid_faces": bad, "visual_acceptance": false, "world_built": false}))
	if bad == 0:
		print("REFERENCE_HEADLAND_GEOMETRY_OK")
	quit(0 if bad == 0 else 1)
