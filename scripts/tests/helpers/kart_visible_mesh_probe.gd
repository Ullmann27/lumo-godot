extends RefCounted
## Read actual visible render triangles without Mesh.get_faces() quantization.
## Every source surface and triangle is retained. Invalid input fails explicitly.
const METHOD := "surface_get_arrays-original-indices-float32-v1"


static func _failure(message: String) -> Dictionary:
	return {"ok": false, "error": message, "faces": PackedVector3Array()}


static func expand_surface(arrays: Array, primitive: int) -> Dictionary:
	if arrays.size() != Mesh.ARRAY_MAX or not arrays[Mesh.ARRAY_VERTEX] is PackedVector3Array:
		return _failure("Missing actual PackedVector3Array positions")
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	if vertices.is_empty():
		return _failure("Empty visible surface")
	for point: Vector3 in vertices:
		if not point.is_finite():
			return _failure("Non-finite actual surface position")
	var raw_indices: Variant = arrays[Mesh.ARRAY_INDEX]
	if raw_indices != null and not raw_indices is PackedInt32Array:
		return _failure("Unsupported actual index buffer type")
	var indices := PackedInt32Array()
	if raw_indices is PackedInt32Array:
		indices = raw_indices
	var indexed := not indices.is_empty()
	var count := indices.size() if indexed else vertices.size()
	if primitive == Mesh.PRIMITIVE_TRIANGLES:
		if count % 3 != 0:
			return _failure("Triangle surface does not have complete triples")
	elif primitive == Mesh.PRIMITIVE_TRIANGLE_STRIP:
		if count < 3:
			return _failure("Triangle strip has fewer than three corners")
	else:
		return _failure("Visible surface is not TRIANGLES or TRIANGLE_STRIP")
	for index: int in indices:
		if index < 0 or index >= vertices.size():
			return _failure("Actual surface index is outside its vertex buffer")
	var faces := PackedVector3Array()
	if primitive == Mesh.PRIMITIVE_TRIANGLES:
		if indexed:
			faces.resize(count)
			for index: int in range(count):
				faces[index] = vertices[indices[index]]
		else:
			faces = vertices.duplicate()
	else:
		# Match the original Godot strip winding, including explicit degenerate
		# connector triangles. The unchanged geometry verifier evaluates them.
		faces.resize((count - 2) * 3)
		for index: int in range(2, count):
			var first := index - 2
			var second := index - 1 if index % 2 == 0 else index
			var third := index if index % 2 == 0 else index - 1
			faces[(index - 2) * 3] = vertices[indices[first] if indexed else first]
			faces[(index - 2) * 3 + 1] = vertices[indices[second] if indexed else second]
			faces[(index - 2) * 3 + 2] = vertices[indices[third] if indexed else third]
	return {"ok": true, "faces": faces, "indexed": indexed,
		"source_vertex_count": vertices.size(), "source_index_count": indices.size(),
		"triangle_count": faces.size() / 3, "primitive": primitive}


static func sample(mesh: Mesh) -> Dictionary:
	if mesh == null or mesh.get_surface_count() == 0:
		return _failure("Visible mesh has no surfaces")
	var faces := PackedVector3Array()
	var surfaces: Array[Dictionary] = []
	for surface: int in range(mesh.get_surface_count()):
		var primitive: int
		if mesh is ArrayMesh:
			primitive = (mesh as ArrayMesh).surface_get_primitive_type(surface)
		elif mesh is PrimitiveMesh and not mesh is PointMesh:
			# Godot 4.6.3 PrimitiveMesh uses TRIANGLES except PointMesh.
			primitive = Mesh.PRIMITIVE_TRIANGLES
		else:
			return _failure("Unsupported visible mesh primitive provider: " + mesh.get_class())
		var result := expand_surface(mesh.surface_get_arrays(surface), primitive)
		if not result.ok:
			return _failure("Surface %d: %s" % [surface, result.error])
		faces.append_array(result.faces)
		surfaces.append({"surface": surface, "primitive": primitive,
			"indexed": result.indexed, "source_vertex_count": result.source_vertex_count,
			"source_index_count": result.source_index_count, "triangle_count": result.triangle_count})
	return {"ok": true, "faces": faces, "method": METHOD, "surfaces": surfaces}

