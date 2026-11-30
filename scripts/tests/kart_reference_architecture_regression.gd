extends SceneTree
## Actual authored GLB assembly/LOD/atlas contract. No race or visual acceptance.
const ARCH = preload("res://scripts/games/kart_reference_architecture.gd")
var failures: Array[String] = []
func _init() -> void:
	call_deferred("_run")
func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
func _run() -> void:
	var report: Array = []
	for variant in range(3):
		var begin: int = Time.get_ticks_usec()
		var mesh: ArrayMesh = ARCH.villa_mesh(variant)
		_check(mesh != null and mesh.get_surface_count() == 1, "Villa must be one combined draw surface")
		if mesh == null or mesh.get_surface_count() != 1:
			continue
		var a: Array = mesh.surface_get_arrays(0)
		var vertices: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
		var tiles: PackedVector2Array = a[Mesh.ARRAY_TEX_UV2]
		var colors: PackedColorArray = a[Mesh.ARRAY_COLOR]
		var indices: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		_check(vertices.size() == normals.size() and vertices.size() == uv.size() and vertices.size() == tiles.size()
			and vertices.size() == colors.size(), "Imported normals/UV/atlas tile/colour streams must survive the merge")
		_check(indices.size() >= 3000 and indices.size() <= 24000, "Assembled villa has an unexpected triangle budget")
		_check(int(mesh.get_meta("lod_count", 0)) > 0, "The combined building requires real geometric LOD indices")
		var bounds: AABB = mesh.get_aabb()
		_check(bounds.position.y >= -0.51 and bounds.end.y > 11.5 and bounds.end.y < 15.5, "Roof and plinth height outside known kit metres")
		_check(bounds.size.x > 12.8 and bounds.size.x < 15.5 and bounds.size.z > 9.6 and bounds.size.z < 13.0, "Facade width or depth outside original module metres")
		for i in range(vertices.size()):
			_check(vertices[i].is_finite() and normals[i].is_finite(), "Nonfinite imported geometry")
			_check(normals[i].length() > 0.95 and normals[i].length() < 1.05, "Transformed building normal is not unit length")
			_check(tiles[i].x >= 0.0 and tiles[i].x <= 1.0 and tiles[i].y >= 0.0 and tiles[i].y <= 1.0, "Original atlas tile coordinate was lost")
		report.append({"variant": variant, "triangles": indices.size() / 3, "vertices": vertices.size(),
			"lod_count": mesh.get_meta("lod_count"), "bounds_m": {"min": var_to_str(bounds.position), "max": var_to_str(bounds.end)},
			"assembly_ms": float(Time.get_ticks_usec() - begin) / 1000.0})
	print(JSON.stringify({"scope": "actual_kit_geometry_and_atlas_contract", "engine": Engine.get_version_info(),
		"variants": report, "failures": failures, "passed": failures.is_empty(),
		"visual_acceptance": false, "device_performance": false}))
	if failures.is_empty():
		print("REFERENCE_ARCHITECTURE_CONTRACT_OK")
		quit(0)
	else:
		for failure: String in failures:
			push_error(failure)
		quit(1)
