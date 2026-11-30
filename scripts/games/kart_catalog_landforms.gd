extends RefCounted
## Art-only resources for reviewed legacy courses. Only the expansion builder's
## explicitly named scenery batches use these materials; warning crystals,
## hazards, roads, checkpoints and original control states stay separate.
const DUNE_KEY: String = "catalog_scenery_dune"
const CRYSTAL_KEY: String = "catalog_scenery_crystal"
const DUNE_SHADER = preload("res://assets/shaders/kart_catalog_dune.gdshader")
static var _dune: ArrayMesh


static func prepare(world) -> void:
	if str(world.track_id) == "desert_drift":
		world.meshes[DUNE_KEY] = dune_mesh()
	elif str(world.track_id) == "crystal_canyon":
		world.meshes[CRYSTAL_KEY] = world._shape("crystal")


static func finish(world) -> Dictionary:
	var count: int = 0
	var dune_material: ShaderMaterial = null
	var crystal_material: StandardMaterial3D = null
	if str(world.track_id) == "desert_drift":
		dune_material = ShaderMaterial.new()
		dune_material.shader = DUNE_SHADER
		dune_material.set_shader_parameter("detail", 0.0 if bool(world.low_detail) else 1.0)
	elif str(world.track_id) == "crystal_canyon":
		crystal_material = StandardMaterial3D.new()
		crystal_material.vertex_color_use_as_albedo = true
		crystal_material.vertex_color_is_srgb = true
		crystal_material.roughness = 0.25
		crystal_material.metallic = 0.04
		crystal_material.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
		# Real facet lighting is retained. The small self-light keeps the
		# amethyst readable without flattening it into a luminous silhouette.
		crystal_material.emission_enabled = true
		crystal_material.emission = Color("314351")
		crystal_material.emission_energy_multiplier = 0.10
	else:
		return {}
	for child: Node in world.get_children():
		if not child is MultiMeshInstance3D:
			continue
		var node := child as MultiMeshInstance3D
		if dune_material != null and str(node.name).begins_with("Decor_" + DUNE_KEY):
			node.material_override = dune_material
			count += 1
		elif crystal_material != null and str(node.name).begins_with("Decor_" + CRYSTAL_KEY):
			node.material_override = crystal_material
			count += 1
	var report: Dictionary = {"track": str(world.track_id), "scenery_batches": count,
		"warning_batches_changed": 0, "physics_changed": false, "visual_acceptance": false}
	world.set_meta("catalog_landform_materials", report)
	return report


static func dune_height(x: float, z: float) -> float:
	var crest: float = 0.12 + 0.28 * z * z
	var along: float = pow(maxf(0.0, 1.0 - z * z), 1.35)
	var shape: float
	if x <= crest:
		var windward: float = clampf((x + 1.0) / (crest + 1.0), 0.0, 1.0)
		shape = pow(sin(windward * PI * 0.5), 1.65)
	else:
		var lee: float = clampf((x - crest) / (1.0 - crest), 0.0, 1.0)
		shape = pow(1.0 - lee, 1.22)
	var ripple: float = 1.0 + sin(x * 8.1 + z * 9.5) * 0.012 * (1.0 - absf(z))
	return clampf(along * shape * ripple, 0.0, 1.0)


static func dune_mesh() -> ArrayMesh:
	if _dune != null:
		return _dune
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps: int = 28
	for row in range(steps):
		var z0: float = -1.0 + float(row) * 2.0 / float(steps)
		var z1: float = -1.0 + float(row + 1) * 2.0 / float(steps)
		for col in range(steps):
			var x0: float = -1.0 + float(col) * 2.0 / float(steps)
			var x1: float = -1.0 + float(col + 1) * 2.0 / float(steps)
			for flat: Vector2 in [Vector2(x0, z0), Vector2(x1, z0), Vector2(x1, z1),
					Vector2(x0, z0), Vector2(x1, z1), Vector2(x0, z1)]:
				var dx: float = (dune_height(flat.x + 0.002, flat.y) - dune_height(flat.x - 0.002, flat.y)) / 0.004
				var dz: float = (dune_height(flat.x, flat.y + 0.002) - dune_height(flat.x, flat.y - 0.002)) / 0.004
				tool.set_normal(Vector3(-dx, 1.0, -dz).normalized())
				tool.set_uv(flat)
				tool.set_color(Color.WHITE)
				tool.add_vertex(Vector3(flat.x, dune_height(flat.x, flat.y), flat.y))
	tool.index()
	_dune = tool.commit()
	_dune.resource_name = "WindwardDuneWithSlipFace"
	_dune.set_meta("source", "authored_original_geometry")
	return _dune
