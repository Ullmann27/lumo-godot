extends RefCounted
## Read rendered triangles without the collision TriangleMesh conversion.
## Godot 4.6.3 Mesh.get_faces() snaps that conversion to 0.0001; its vertices
## are unsuitable for checking closed visible rims or millimetre seat contacts.

static func triangles(mesh: Mesh) -> PackedVector3Array:
	var result := PackedVector3Array()
	if mesh == null:
		return result
	for surface: int in range(mesh.get_surface_count()):
		var arrays := mesh.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		var indexed := not indices.is_empty()
		var count := indices.size() if indexed else vertices.size()
		var primitive := _primitive_type(mesh, surface)
		if primitive == Mesh.PRIMITIVE_TRIANGLES:
			if count % 3 != 0:
				push_error("Visible triangle surface has an incomplete index triplet")
				return PackedVector3Array()
			for offset: int in range(count):
				var index := indices[offset] if indexed else offset
				if index < 0 or index >= vertices.size() or not vertices[index].is_finite():
					push_error("Visible triangle surface has invalid vertex data")
					return PackedVector3Array()
				result.append(vertices[index])
		elif primitive == Mesh.PRIMITIVE_TRIANGLE_STRIP:
			for corner: int in range(2, count):
				var order := PackedInt32Array([corner - 2, corner - 1, corner])
				if corner % 2 != 0:
					order = PackedInt32Array([corner - 1, corner - 2, corner])
				for offset: int in order:
					var index := indices[offset] if indexed else offset
					if index < 0 or index >= vertices.size() or not vertices[index].is_finite():
						push_error("Visible triangle strip has invalid vertex data")
						return PackedVector3Array()
					result.append(vertices[index])
	return result


static func triangle_count(mesh: Mesh) -> int:
	var result := 0
	if mesh == null:
		return result
	for surface: int in range(mesh.get_surface_count()):
		var arrays := mesh.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		var count := indices.size() if not indices.is_empty() else vertices.size()
		var primitive := _primitive_type(mesh, surface)
		if primitive == Mesh.PRIMITIVE_TRIANGLES:
			result += count / 3
		elif primitive == Mesh.PRIMITIVE_TRIANGLE_STRIP:
			result += maxi(0, count - 2)
	return result


static func _primitive_type(mesh: Mesh, surface: int) -> int:
	# These primitive queries are bound on ArrayMesh, not on the Mesh base class.
	if mesh is ArrayMesh:
		return (mesh as ArrayMesh).surface_get_primitive_type(surface)
	if mesh is PrimitiveMesh:
		return Mesh.PRIMITIVE_POINTS if mesh is PointMesh else Mesh.PRIMITIVE_TRIANGLES
	push_error("Visible geometry capture does not support this Mesh subclass: " + mesh.get_class())
	return -1
