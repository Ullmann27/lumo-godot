extends RefCounted
## Open crown above a real boost strip. No collisions, no new scoring zone.
## Local +Y follows banking. Leave the driving line and camera centre clear.
static func segment_pose(layer: int, side: float, i: int) -> Transform3D:
	var angle := deg_to_rad(12.0 + i * 11.0)
	var radius := 3.55 + layer * 0.14
	var at := Vector3(side * cos(angle) * radius, sin(angle) * radius, 1.0 - layer)
	var tilt := Basis(Vector3.BACK, side * angle)
	var shape := Basis.from_scale(Vector3(0.095, 0.53, 0.12))
	return Transform3D(tilt * shape, at)

static func build() -> MultiMeshInstance3D:
	var mesh := BoxMesh.new()
	var light := StandardMaterial3D.new()
	light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	light.vertex_color_use_as_albedo = true
	mesh.material = light
	var arcs := MultiMesh.new()
	arcs.transform_format = MultiMesh.TRANSFORM_3D
	arcs.use_colors = true
	arcs.mesh = mesh
	arcs.instance_count = 36
	var slot := 0
	for layer in range(3):
		for side in [-1.0, 1.0]:
			for i in range(6):
				arcs.set_instance_transform(slot, segment_pose(layer, side, i))
				arcs.set_instance_color(slot, Color("ffd45a") if i == 5 else [Color("4066cd"), Color("11dacb"), Color("aeffff")][layer])
				slot += 1
	var node := MultiMeshInstance3D.new()
	node.name = "TurboCrown"
	node.multimesh = arcs
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node
