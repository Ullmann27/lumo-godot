extends SceneTree
## Exercises the actual ArrayMesh and RenderingServer API used by the kart-only
## heel repair, including imported-style LODs, morph buffers and 8-weight skins.
const SOLE = preload("res://scripts/games/kart_lumo_sole_skin.gd")
var failures: Array[String] = []


func _initialize() -> void:
	for stride: int in [4, 8]:
		_check_copy(stride)
	if failures.is_empty():
		print("[KartSoleSkin] PASS 2")
		quit(0)
	else:
		for failure: String in failures:
			push_error(failure)
		quit(1)


func _check_copy(stride: int) -> void:
	var skeleton := Skeleton3D.new()
	for name: String in ["Shin.L", "Foot.L", "Shin.R", "Foot.R"]:
		skeleton.add_bone(name)
	skeleton.set_bone_parent(1, 0)
	skeleton.set_bone_parent(3, 2)
	skeleton.set_bone_rest(1, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.04, 0.0)))
	skeleton.set_bone_rest(3, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.04, 0.0)))
	var skin := Skin.new()
	for index: int in range(4):
		skin.add_bind(index, skeleton.get_bone_global_rest(index).affine_inverse())
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([
		Vector3(-0.1, 0.0, 0.0), Vector3(-0.1, 0.16, 0.0),
		Vector3(0.1, 0.0, 0.0), Vector3(0.1, 0.16, 0.0)])
	arrays[Mesh.ARRAY_NORMAL] = PackedVector3Array([
		Vector3.FORWARD, Vector3.FORWARD, Vector3.FORWARD, Vector3.FORWARD])
	arrays[Mesh.ARRAY_TANGENT] = PackedFloat32Array([
		1, 0, 0, 1, 1, 0, 0, 1, 1, 0, 0, 1, 1, 0, 0, 1])
	arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array([
		Vector2(0, 0), Vector2(0, 1), Vector2(1, 0), Vector2(1, 1)])
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 2, 1, 3])
	var joints := PackedInt32Array()
	var weights := PackedFloat32Array()
	for vertex: int in range(4):
		joints.append_array(PackedInt32Array([0 if vertex < 2 else 2, 1 if vertex < 2 else 3, 0, 0]))
		weights.append_array(PackedFloat32Array([0.8, 0.2, 0.0, 0.0]))
		if stride == 8:
			joints.append_array(PackedInt32Array([0, 0, 0, 0]))
			weights.append_array(PackedFloat32Array([0, 0, 0, 0]))
	arrays[Mesh.ARRAY_BONES] = joints
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	var morph: Array = []
	morph.resize(Mesh.ARRAY_MAX)
	morph[Mesh.ARRAY_VERTEX] = PackedVector3Array([
		Vector3(0, 0, 0.001), Vector3(0, 0, 0.001),
		Vector3(0, 0, 0.001), Vector3(0, 0, 0.001)])
	morph[Mesh.ARRAY_NORMAL] = arrays[Mesh.ARRAY_NORMAL]
	morph[Mesh.ARRAY_TANGENT] = arrays[Mesh.ARRAY_TANGENT]
	var source := ArrayMesh.new()
	source.add_blend_shape("OriginalFace")
	source.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [morph],
		{0.2: PackedInt32Array([0, 1, 2]), 0.4: PackedInt32Array([2, 1, 3])},
		Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if stride == 8 else 0)
	source.surface_set_material(0, StandardMaterial3D.new())
	source.surface_set_name(0, "OriginalBootSurface")
	var original := RenderingServer.mesh_get_surface(source.get_rid(), 0)
	var result: Dictionary = SOLE._copy_boot_weights(
		source, skin, skeleton, PackedInt32Array([0, 1, 2, 3]))
	if not bool(result.get("valid", false)):
		failures.append("%d weights: %s" % [stride, result.get("reason")])
	else:
		var copy := result.mesh as ArrayMesh
		var actual := RenderingServer.mesh_get_surface(copy.get_rid(), 0)
		if int(result.changed_vertices) != 2:
			failures.append("%d weights: collar or unaffected vertices changed" % stride)
		if RenderingServer.mesh_get_surface(source.get_rid(), 0) != original:
			failures.append("%d weights: original mesh was modified" % stride)
		if actual.get("lods") != original.get("lods") or not actual.has("lods"):
			failures.append("%d weights: original LOD buffers were lost" % stride)
		if copy.surface_get_material(0) != source.surface_get_material(0) \
			or copy.surface_get_name(0) != source.surface_get_name(0) \
			or copy.get_blend_shape_name(0) != source.get_blend_shape_name(0):
			failures.append("%d weights: source material, surface or morph identity changed" % stride)
		var copied_weights: PackedFloat32Array = copy.surface_get_arrays(0)[Mesh.ARRAY_WEIGHTS]
		if copied_weights[0] != 0.0 or copied_weights[2 * stride] != 0.0 \
			or copied_weights[1] < 0.999 or copied_weights[2 * stride + 1] < 0.999:
			failures.append("%d weights: original plantar heel did not follow Foot" % stride)
	skeleton.free()
