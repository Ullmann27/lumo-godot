extends RefCounted
## Twelve short, individually phased contact streaks in one draw per rear tyre.
## The vehicle owns time/visibility; this helper never advances driving state.
const SHADER = preload("res://assets/shaders/kart_tyre_sparks.gdshader")
const STREAKS: int = 12
static var shared_mesh: ArrayMesh


static func _geometry() -> ArrayMesh:
	if shared_mesh != null:
		return shared_mesh
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var corners: Array[Vector2] = [Vector2(-0.5, -0.5), Vector2(0.5, -0.5),
		Vector2(0.5, 0.5), Vector2(-0.5, 0.5)]
	for streak in range(STREAKS):
		for plane in range(2):
			for index: int in [0, 2, 1, 0, 3, 2]:
				var point: Vector2 = corners[index]
				surface.set_normal(Vector3.UP if plane == 0 else Vector3.RIGHT)
				surface.set_uv(point + Vector2.ONE * 0.5)
				surface.set_uv2(Vector2((float(streak) + 0.5) / STREAKS, float(plane)))
				surface.add_vertex(Vector3(point.x, 0.0, point.y) if plane == 0 else Vector3(0.0, point.x, point.y))
	shared_mesh = surface.commit()
	return shared_mesh


static func create(parent: Node3D, at: Vector3, color: Color) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = "RearTyreContactSparks"
	node.mesh = _geometry()
	node.custom_aabb = AABB(Vector3(-0.30, -0.04, -0.10), Vector3(0.60, 0.40, 0.80))
	node.position = at
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := ShaderMaterial.new()
	material.shader = SHADER
	material.set_shader_parameter("spark_tint", color)
	node.material_override = material
	node.visible = false
	parent.add_child(node)
	return node


static func set_tier(node: MeshInstance3D, tier: int) -> void:
	var material: ShaderMaterial = node.material_override
	material.set_shader_parameter("spark_tint", Color("60ceff") if tier < 2 else Color("ffb14d"))
	material.set_shader_parameter("charge", clampf(float(tier), 0.0, 2.0))


static func update(node: MeshInstance3D, seconds: float, speed: float, steer: float,
		reduced_motion: bool) -> void:
	var material: ShaderMaterial = node.material_override
	material.set_shader_parameter("effect_time", seconds)
	material.set_shader_parameter("rearward_speed", clampf(absf(speed) * 0.045, 0.65, 2.25))
	material.set_shader_parameter("lateral_bias", -clampf(steer, -1.0, 1.0) * 0.45)
	material.set_shader_parameter("amount", 0.34 if reduced_motion else 1.0)
