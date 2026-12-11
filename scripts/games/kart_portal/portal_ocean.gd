extends Node3D
## Water volume and schooling visual for the Portal Expedition. Road physics
## remains continuous under it. A race-owned step stops movement while paused.
const AQUARIUM = preload("res://scripts/games/kart_harbor_aquarium.gd")
const WATER_SHADER = preload("res://assets/shaders/kart_aquarium.gdshader")
const SCHOOL_AT_M := [1310.0, 1398.0, 1510.0, 1652.0]
const ROOF_START := 1200.0
const ROOF_END := 1798.0
const RADIUS := 21.0
var _bases: Array[Transform3D] = []
var _fish: MultiMeshInstance3D
var _time := 0.0


func build(placement: Callable, low: bool) -> void:
	name = "Ozeanwelt"
	_water(placement, low)
	for index in SCHOOL_AT_M.size():
		var at: Transform3D = placement.call(SCHOOL_AT_M[index], -10.0 if index % 2 == 0 else 10.0)
		at.origin += at.basis.y * 6.5
		_bases.append(at)
	var count := 16 if low else 36
	_fish = MultiMeshInstance3D.new()
	_fish.name = "Fischschwarm"
	_fish.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var instances := MultiMesh.new()
	instances.transform_format = MultiMesh.TRANSFORM_3D
	instances.mesh = AQUARIUM._fish_mesh()
	instances.instance_count = count
	_fish.multimesh = instances
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = 0.48
	_fish.material_override = material
	add_child(_fish)
	_draw_school()


func advance(delta: float, animate: bool) -> void:
	if not animate or not is_finite(delta) or delta <= 0.0 or not is_instance_valid(_fish):
		return
	_time = fposmod(_time + minf(delta, 0.20), 120.0)
	_draw_school()


func _draw_school() -> void:
	var instances := _fish.multimesh
	for i in instances.instance_count:
		instances.set_instance_transform(i, fish_pose(i))


## Keep the authored pose on the CPU, also observable under a headless
## RenderingServer. This is the same transform uploaded to each GPU instance.
func fish_pose(index: int) -> Transform3D:
	if index < 0 or _bases.is_empty():
		return Transform3D.IDENTITY
	var frame := _bases[index % _bases.size()]
	var swimmer := floori(float(index) / float(_bases.size()))
	var phase := _time * (TAU / 6.0) + float(swimmer) * 0.51
	var drift := Vector3(3.0 * sin(phase), 0.72 * sin(phase * 2.0), -float(swimmer) * 1.15)
	drift.x += 0.40 * float(swimmer % 3)
	var heading := Basis(Vector3.UP, 0.30 * cos(phase))
	return Transform3D(frame.basis * heading, frame * drift)


func _water(placement: Callable, low: bool) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := 32 if low else 54
	var arcs := 9 if low else 16
	var columns := arcs + 1
	for row in range(rows + 1):
		var d := lerpf(ROOF_START, ROOF_END, float(row) / float(rows))
		var at: Transform3D = placement.call(d, 0.0)
		for col in columns:
			var u := float(col) / float(arcs)
			var theta := u * PI
			var offset := Vector3(RADIUS * cos(theta), 2.0 + 13.0 * sin(theta), 0.0)
			surface.set_uv(Vector2(d - ROOF_START, u))
			surface.add_vertex(at * offset)
	for row in rows:
		for col in arcs:
			var start := row * columns + col
			for i in [start, start + columns, start + 1,
					start + 1, start + columns, start + columns + 1]:
				surface.add_index(i)
	surface.generate_normals()
	var roof := MeshInstance3D.new()
	roof.name = "Wasserlicht"
	roof.mesh = surface.commit()
	var material := ShaderMaterial.new()
	material.shader = WATER_SHADER
	roof.material_override = material
	roof.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(roof)
