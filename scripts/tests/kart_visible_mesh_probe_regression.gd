extends SceneTree
const PROBE = preload("res://scripts/tests/helpers/kart_visible_mesh_probe.gd")
var checks := 0
var failures: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures.append(label)


func _arrays(points: PackedVector3Array, indices: PackedInt32Array = PackedInt32Array()) -> Array:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	if not indices.is_empty():
		arrays[Mesh.ARRAY_INDEX] = indices
	return arrays


func _run() -> void:
	var tiny := PackedVector3Array([Vector3(1.00001, 1.00001, 1.00001),
		Vector3(1.00003, 1.00001, 1.00001), Vector3(1.00001, 1.00003, 1.00001),
		Vector3(1.00001, 1.00001, 1.00003)])
	var tetra_indices := PackedInt32Array([0, 2, 1, 0, 1, 3, 0, 3, 2, 1, 2, 3])
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _arrays(tiny, tetra_indices))
	var expected := PackedVector3Array()
	for index: int in tetra_indices:
		expected.append(tiny[index])
	var old_faces := mesh.get_faces()
	_check(old_faces.size() == expected.size(), "Legacy method retains the reported corner count")
	_check(old_faces != expected, "Real Godot get_faces reproduces position quantization")
	_check(old_faces[0] == old_faces[1], "Legacy quantization collapses distinct 20-micrometre vertices")
	var sample := PROBE.sample(mesh)
	_check(sample.ok and sample.faces == expected, "Indexed float32 vertices and winding remain exact")
	_check(sample.surfaces.size() == 1 and sample.surfaces[0].triangle_count == 4,
		"All four original tiny tetrahedron triangles remain present")
	var unindexed := PackedVector3Array([Vector3(0.01001, 0.02003, 0.03007),
		Vector3(0.12009, 0.02003, 0.03007), Vector3(0.01001, 0.13003, 0.03007)])
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _arrays(unindexed))
	expected.append_array(unindexed)
	sample = PROBE.sample(mesh)
	_check(sample.ok and sample.faces == expected, "Mixed indexed/unindexed surfaces preserve every original corner")
	_check(sample.surfaces.size() == 2 and not sample.surfaces[1].indexed,
		"All surfaces and original indexing modes are reported")
	var strip := PackedVector3Array([Vector3(0, 0, 0), Vector3(1, 0, 0),
		Vector3(0, 1, 0), Vector3(1, 1, 0), Vector3(0, 2, 0)])
	var strip_expected := PackedVector3Array([strip[0], strip[1], strip[2],
		strip[1], strip[3], strip[2], strip[2], strip[3], strip[4]])
	var strip_mesh := ArrayMesh.new()
	strip_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLE_STRIP, _arrays(strip))
	_check(PROBE.sample(strip_mesh).faces == strip_expected, "Unindexed strip uses exact Godot alternating winding")
	strip_mesh = ArrayMesh.new()
	strip_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLE_STRIP,
		_arrays(strip, PackedInt32Array([4, 3, 2, 1, 0])))
	var reverse_expected := PackedVector3Array([strip[4], strip[3], strip[2],
		strip[3], strip[1], strip[2], strip[2], strip[1], strip[0]])
	_check(PROBE.sample(strip_mesh).faces == reverse_expected, "Indexed strip retains source index ordering")
	var repeated := PROBE.expand_surface(_arrays(strip, PackedInt32Array([0, 0, 1])), Mesh.PRIMITIVE_TRIANGLES)
	_check(repeated.ok and repeated.faces.size() == 3 and repeated.faces[0] == repeated.faces[1],
		"Degenerate source triangle is retained for the unchanged verifier")
	_check(not PROBE.expand_surface(_arrays(strip, PackedInt32Array([0, 1, 9])), Mesh.PRIMITIVE_TRIANGLES).ok,
		"Out-of-range index fails explicitly")
	_check(not PROBE.expand_surface(_arrays(strip, PackedInt32Array([-1, 1, 2])), Mesh.PRIMITIVE_TRIANGLES).ok,
		"Negative index fails explicitly")
	_check(not PROBE.expand_surface(_arrays(strip, PackedInt32Array([0, 1])), Mesh.PRIMITIVE_TRIANGLES).ok,
		"Incomplete triangle fails explicitly")
	var nonfinite := unindexed.duplicate()
	nonfinite[0] = Vector3(NAN, 0, 0)
	_check(not PROBE.expand_surface(_arrays(nonfinite), Mesh.PRIMITIVE_TRIANGLES).ok,
		"Non-finite actual position fails explicitly")
	_check(PROBE.sample(BoxMesh.new()).ok, "Built-in triangle primitive remains captured")
	_check(not PROBE.sample(PointMesh.new()).ok, "Unsupported visible point geometry cannot be silently filtered")
	print("[VisibleMeshProbe] ", "PASS" if failures.is_empty() else "FAIL", " checks=", checks)
	for failure: String in failures:
		print("[VisibleMeshProbe] ", failure)
	quit(0 if failures.is_empty() else 1)
