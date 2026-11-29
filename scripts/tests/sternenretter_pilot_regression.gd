extends SceneTree
var checks: int = 0
var failures: int = 0
func _initialize() -> void:
	call_deferred("_run")
func _check(value: bool, description: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error(description)
func _run() -> void:
	var previous_triangles: int = 1000000
	for lod: int in range(3):
		var document := GLTFDocument.new()
		var state := GLTFState.new()
		var path: String = "res://assets/kart/prototypes/sternenretter/sternenretter_lod%d.glb" % lod
		_check(document.append_from_file(path, state) == OK, "actual GLB imports")
		var asset: Node3D = document.generate_scene(state)
		_check(asset != null, "LOD has a scene")
		if asset == null:
			continue
		root.add_child(asset)
		var meshes: Array[Node] = asset.find_children("*", "MeshInstance3D", true, false)
		_check(meshes.size() == 5, "body and four independent wheels")
		for anchor: String in ["DriverAnchor", "SteeringAnchor", "CameraTarget", "CollisionCenter"]:
			_check(asset.find_child(anchor, true, false) is Node3D, "exact anchor: " + anchor)
		for wheel: String in ["Wheel_FL", "Wheel_FR", "Wheel_RL", "Wheel_RR"]:
			_check(asset.find_child(wheel, true, false) is MeshInstance3D, "exact wheel: " + wheel)
		var triangles: int = 0
		for node: Node in meshes:
			var instance: MeshInstance3D = node as MeshInstance3D
			_check(instance.mesh != null, "mesh resource exists")
			for surface: int in range(instance.mesh.get_surface_count()):
				var arrays: Array = instance.mesh.surface_get_arrays(surface)
				var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
				triangles += indices.size() / 3
				var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
				_check(not uv.is_empty(), "UVs exported")
				var mat: StandardMaterial3D = instance.mesh.surface_get_material(surface) as StandardMaterial3D
				_check(mat != null and mat.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED, "opaque PBR material")
		_check(triangles > 0 and triangles < previous_triangles, "detail count decreases")
		_check(triangles <= [24000, 12000, 4500][lod], "triangle budget")
		previous_triangles = triangles
		print("[SternenretterPilot] lod=%d triangles=%d meshes=%d" % [lod, triangles, meshes.size()])
		asset.queue_free()
		await process_frame
	print("[SternenretterPilot] checks=%d failures=%d" % [checks, failures])
	quit(0 if failures == 0 else 1)

