extends RefCounted
## The visible wet lane uses precisely the same longitudinal interval and
## third-of-road lane boundaries as kart_reference_rules.water_grip().
const WET_SHADER = preload("res://assets/shaders/kart_water_lane_marks.gdshader")


static func build(parent: Node3D, world: Variant, zone: Dictionary, lane: int) -> MeshInstance3D:
	var start: float = float(zone.start)
	var finish: float = float(zone.end)
	var segments: int = maxi(1, ceili((finish - start) / 2.0))
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	for segment in range(segments):
		var a: float = lerpf(start, finish, float(segment) / segments)
		var b: float = lerpf(start, finish, float(segment + 1) / segments)
		var positions: Array[Vector3] = []
		var normals: Array[Vector3] = []
		var uvs: Array[Vector2] = []
		for sample: Vector2 in [Vector2(a, 0.0), Vector2(a, 1.0), Vector2(b, 1.0), Vector2(b, 0.0)]:
			var width: float = float(world.road_width_at(sample.x))
			var side: float = -width * 0.5 + width * (float(lane) + sample.y) / 3.0
			var normal: Vector3 = (world.frame(sample.x) as Basis).y
			positions.append(world.position_at(sample.x, side) + normal * 0.026)
			normals.append(normal)
			uvs.append(Vector2(sample.y, (sample.x - start) / maxf(0.001, finish - start)))
		for corner: int in [0, 3, 2, 0, 2, 1]:
			mesh.set_normal(normals[corner])
			mesh.set_uv(uvs[corner])
			mesh.add_vertex(positions[corner])
	mesh.index()
	var node := MeshInstance3D.new()
	node.name = "WaterWindowWetLane%d" % lane
	node.mesh = mesh.commit()
	var material := ShaderMaterial.new()
	material.shader = WET_SHADER
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visible = false
	parent.add_child(node)
	return node


static func update(node: MeshInstance3D, state: Dictionary, seconds: float) -> void:
	node.visible = bool(state.get("wet", false))
	if node.visible:
		var material: ShaderMaterial = node.material_override
		material.set_shader_parameter("effect_time", seconds)
