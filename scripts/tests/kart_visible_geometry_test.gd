extends SceneTree
const VISIBLE = preload("res://scripts/games/kart_visible_geometry.gd")

func _initialize() -> void:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	var source := PackedVector3Array([Vector3(0.000013, 0.000017, 0),
		Vector3(0.000041, 0.000019, 0), Vector3(0.000012, 0.000043, 0)])
	arrays[Mesh.ARRAY_VERTEX] = source
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([2, 0, 1])
	var indexed := ArrayMesh.new()
	indexed.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var visible := VISIBLE.triangles(indexed)
	assert(visible == PackedVector3Array([source[2], source[0], source[1]]),
		"Actual render indices and distinct Float32 vertices must be preserved")
	assert(visible != indexed.get_faces(), "Fixture must expose collision-triangle snapping")
	var strip_data := []
	strip_data.resize(Mesh.ARRAY_MAX)
	strip_data[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3.ZERO, Vector3.RIGHT,
		Vector3.UP, Vector3(1, 1, 0)])
	var strip := ArrayMesh.new()
	strip.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLE_STRIP, strip_data)
	var points := VISIBLE.triangles(strip)
	assert(points == PackedVector3Array([Vector3.ZERO, Vector3.RIGHT, Vector3.UP,
		Vector3.UP, Vector3.RIGHT, Vector3(1, 1, 0)]), "Strip winding follows rendered triangles")
	assert(VISIBLE.triangle_count(indexed) == 1 and VISIBLE.triangle_count(strip) == 2)
	var primitive := BoxMesh.new()
	assert(VISIBLE.triangles(primitive).size() == 36 and VISIBLE.triangle_count(primitive) == 12,
		"Actual PrimitiveMesh triangle buffers are supported without unbound Mesh APIs")
	print("[KartVisibleGeometry] PASS 4: unsnapped render vertices, indices, strip winding and primitive meshes")
	quit(0)
