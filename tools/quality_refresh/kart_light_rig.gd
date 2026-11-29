extends SceneTree
## Real renderer component comparison, deliberately not a race or character
## acceptance capture. Historical settings are copied from source 69911ff.
const PROFILE = preload("res://scripts/games/kart_reference_light_profile.gd")
const ROAD = preload("res://assets/shaders/kart_reference_loop.gdshader")
const STONE = preload("res://assets/shaders/kart_reference_stone.gdshader")
const SOURCE_SHA: String = "69911ff332d886dc16a2db44507a83fc419296c7"
var report: Dictionary = {"scope": "RENDERER_COMPONENT_DIAGNOSTIC_ONLY",
	"source_baseline_sha": SOURCE_SHA, "profile_revision": PROFILE.REVISION,
	"visual_acceptance": false, "race_acceptance": false, "device_measurement": false,
	"frames": [], "failures": []}
var output: String = "/tmp/lumo-reference-light-rig-output"
var world: Node3D
var camera: Camera3D
var oriented: Node3D
var current_profile: Dictionary


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--output="):
			output = arg.trim_prefix("--output=")
	call_deferred("_run")


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(output)
	root.size = Vector2i(1280, 720)
	root.scaling_3d_scale = 1.0
	root.msaa_3d = Viewport.MSAA_4X
	if RenderingServer.get_current_rendering_method() != "gl_compatibility":
		report.failures.append("Expected actual OpenGL Compatibility renderer.")
		_finish()
		return
	for spec: Dictionary in [
		{"name": "baseline_daylight_shadows", "candidate": false, "cave": false, "overhead": false},
		{"name": "baseline_daylight_no_shadows", "candidate": false, "cave": false, "overhead": false, "shadows": false},
		{"name": "candidate_daylight_shadows", "candidate": true, "cave": false, "overhead": false},
		{"name": "candidate_daylight_no_shadows", "candidate": true, "cave": false, "overhead": false, "shadows": false},
		{"name": "candidate_daylight_shadow_margin", "candidate": true, "cave": false, "overhead": false, "bias": 0.35, "normal_bias": 1.4},
		{"name": "candidate_daylight_balanced", "candidate": true, "cave": false, "overhead": false, "balanced": true}]:
		_build(spec)
		for frame in range(12):
			await process_frame
			await RenderingServer.frame_post_draw
		_capture(spec)
		root.remove_child(world)
		world.free()
		await process_frame
	_finish()


func _build(spec: Dictionary) -> void:
	world = Node3D.new()
	world.name = "LightRig"
	root.add_child(world)
	current_profile = PROFILE.create(world, bool(spec.cave), false) if spec.candidate else _historical(world, bool(spec.cave))
	if spec.cave and spec.candidate:
		PROFILE.apply(current_profile, 1.0)
	_apply_overrides(spec)
	oriented = Node3D.new()
	oriented.name = "MaterialWitnesses_NotProductionKart"
	world.add_child(oriented)
	if spec.overhead:
		oriented.rotation.z = PI
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var verts: Array[Vector3] = [Vector3(-9, 0, 12), Vector3(9, 0, 12), Vector3(9, 0, -85), Vector3(-9, 0, -85)]
	var uvs: Array[Vector2] = [Vector2(0, 0), Vector2(1, 0), Vector2(1, 97), Vector2(0, 97)]
	for index: int in [0, 2, 1, 0, 3, 2]:
		surface.set_normal(Vector3.UP)
		surface.set_uv(uvs[index])
		surface.add_vertex(verts[index])
	var deck := MeshInstance3D.new()
	deck.mesh = surface.commit()
	var road := ShaderMaterial.new()
	road.shader = ROAD
	road.set_shader_parameter("deck_color", Color("465361"))
	road.set_shader_parameter("chevron_spacing", 22.0)
	deck.material_override = road
	oriented.add_child(deck)
	# Matte standard-material witnesses separate lighting from shader and model.
	_box(oriented, Vector3(-3, 0.72, -4), Vector3(1.3, 1.4, 1.3), Color("b8b8b8"))
	_box(oriented, Vector3(0, 0.55, -3), Vector3(2.1, 0.8, 2.8), Color("164ab4"), 0.34)
	_sphere(oriented, Vector3(0, 1.6, -3), 0.7, Color("e98923"))
	_box(oriented, Vector3(3, 0.72, -4), Vector3(1.3, 1.4, 1.3), Color("d6ba8b"))
	for side: float in [-1.0, 1.0]:
		for i in range(8):
			var p := Vector3(side * 9.7, 1.5, -float(i) * 11.0)
			_box(oriented, p, Vector3(0.4, 3, 0.4), Color("856044"))
			_box(oriented, p + Vector3.UP * 1.7, Vector3(0.4, 0.65, 0.4), Color("ffc66d"), 0.6, true)
	if spec.cave:
		for side: float in [-1.0, 1.0]:
			_stone_box(Vector3(side * 45.0, 0, -32), Vector3(5, 60, 150))
		_stone_box(Vector3(0, 28, -32), Vector3(95, 4, 150))
		_stone_box(Vector3(0, -28, -32), Vector3(95, 4, 150))
		_stone_box(Vector3(0, 0, -105), Vector3(95, 60, 4))
	else:
		_box(world, Vector3(-25, -4, -40), Vector3(25, 7, 55), Color("c1a174"))
		_box(world, Vector3(25, -4, -55), Vector3(25, 7, 70), Color("af9266"))
	camera = Camera3D.new()
	camera.name = "RigCamera"
	camera.fov = 60.0
	camera.near = 0.1
	camera.far = 900.0
	oriented.add_child(camera)
	camera.position = Vector3(0, 3.8, 7)
	camera.look_at(oriented.to_global(Vector3(0, 1.0, -12)), oriented.global_basis.y)
	camera.current = true


func _apply_overrides(spec: Dictionary) -> void:
	var sun: DirectionalLight3D = current_profile.sun
	var fill: DirectionalLight3D = current_profile.fill
	var env: Environment = current_profile.environment
	if spec.has("shadows"):
		sun.shadow_enabled = bool(spec.shadows)
	if spec.has("bias"):
		sun.shadow_bias = float(spec.bias)
	if spec.has("normal_bias"):
		sun.shadow_normal_bias = float(spec.normal_bias)
	if bool(spec.get("balanced", false)):
		env.tonemap_exposure = 0.90
		env.ambient_light_energy = 0.34
		sun.light_energy = 0.90
		fill.light_energy = 0.18
		sun.shadow_bias = 0.16
		sun.shadow_normal_bias = 0.85
		var sky: ProceduralSkyMaterial = env.sky.sky_material
		sky.sky_top_color = Color("096fdf")
		sky.sky_horizon_color = Color("83c7fc")
		sky.sky_energy_multiplier = 0.95


func _historical(parent: Node3D, mine: bool) -> Dictionary:
	var atmosphere := ProceduralSkyMaterial.new()
	atmosphere.sky_top_color = Color("176fbb") if mine else Color("187ed5")
	atmosphere.sky_horizon_color = Color("7eb0ce") if mine else Color("69b7e7")
	atmosphere.ground_horizon_color = Color("718b94") if mine else Color("7eacb8")
	atmosphere.ground_bottom_color = Color("263d4c")
	atmosphere.sky_curve = 0.23
	atmosphere.sky_energy_multiplier = 0.80
	atmosphere.sun_angle_max = 1.5
	var sky := Sky.new()
	sky.sky_material = atmosphere
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("52789a") if mine else Color("b5cadd")
	env.ambient_light_energy = 0.34 if mine else 0.20
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.0 if mine else 0.92
	env.tonemap_white = 4.0
	env.fog_enabled = true
	env.fog_density = 0.00090 if mine else 0.00020
	env.fog_light_color = Color("254860") if mine else Color("68b4d6")
	env.fog_aerial_perspective = 0.14
	env.fog_sky_affect = 0.08
	var environment := WorldEnvironment.new()
	environment.name = "ReferenceEnvironment"
	environment.environment = env
	parent.add_child(environment)
	var sun := DirectionalLight3D.new()
	sun.name = "ReferenceSun"
	sun.rotation_degrees = Vector3(-48, -34, 0)
	sun.light_color = Color("fff0d9")
	sun.light_energy = 0.12 if mine else 0.88
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 115.0
	sun.shadow_bias = 0.12
	sun.shadow_normal_bias = 0.70
	parent.add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.name = "ReferenceSkyFill"
	fill.rotation_degrees = Vector3(-28, 140, 0)
	fill.light_color = Color("83b9dd")
	fill.light_energy = 0.10 if mine else 0.08
	fill.shadow_enabled = false
	parent.add_child(fill)
	return PROFILE.capture(env, sun, fill)


func _box(parent: Node3D, at: Vector3, size: Vector3, color: Color,
		roughness: float = 0.85, emission: bool = false) -> void:
	var node := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	node.mesh = mesh
	node.position = at
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	if emission:
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.emission_enabled = true
		material.emission = color
		material.emission_energy_multiplier = 0.6
	node.material_override = material
	parent.add_child(node)


func _sphere(parent: Node3D, at: Vector3, radius: float, color: Color) -> void:
	var node := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 24
	mesh.rings = 12
	node.mesh = mesh
	node.position = at
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.86
	node.material_override = material
	parent.add_child(node)


func _stone_box(at: Vector3, size: Vector3) -> void:
	var node := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	node.mesh = mesh
	node.position = at
	var material := ShaderMaterial.new()
	material.shader = STONE
	material.set_shader_parameter("stone_color", Color("344a5b"))
	node.material_override = material
	world.add_child(node)


func _capture(spec: Dictionary) -> void:
	var image: Image = root.get_texture().get_image()
	if image == null or image.is_empty():
		report.failures.append(str(spec.name) + ": no renderer image")
		return
	var file: String = str(spec.name) + ".png"
	var saved: Error = image.save_png(output.path_join(file))
	if saved != OK:
		report.failures.append(str(spec.name) + ": PNG write failed")
		return
	var env: Environment = current_profile.environment
	var fill: DirectionalLight3D = current_profile.fill
	var sun: DirectionalLight3D = current_profile.sun
	var frame: Dictionary = {"image": file, "spec": spec, "pixels": [image.get_width(), image.get_height()],
		"rendering_method": RenderingServer.get_current_rendering_method(),
		"source_baseline_sha": SOURCE_SHA, "profile_revision": PROFILE.REVISION if spec.candidate else "69911-historical",
		"engine": Engine.get_version_info().string, "driver": RenderingServer.get_current_rendering_driver_name(),
		"ambient_color": env.ambient_light_color.to_html(false), "ambient_energy": env.ambient_light_energy,
		"sun_energy": sun.light_energy, "fill_energy": fill.light_energy,
		"sun_shadow_enabled": sun.shadow_enabled, "sun_shadow_bias": sun.shadow_bias,
		"sun_shadow_normal_bias": sun.shadow_normal_bias,
		"fill_rotation": [fill.rotation_degrees.x, fill.rotation_degrees.y, fill.rotation_degrees.z],
		"tonemapper": env.tonemap_mode, "exposure": env.tonemap_exposure,
		"road_luma": _sample(image, oriented.to_global(Vector3(-3.0, 0.03, -9.0))),
		"orange_luma": _sample(image, oriented.to_global(Vector3(0, 1.6, -3.0))),
		"sky_top": _rgb(image.get_pixel(640, 35)), "sky_near_horizon": _rgb(image.get_pixel(640, 220)),
		"draw_calls": Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		"primitives": Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
		"component_only": true, "visual_acceptance": false, "device_measurement": false}
	var json := FileAccess.open(output.path_join(str(spec.name) + "_frame.json"), FileAccess.WRITE)
	json.store_string(JSON.stringify(frame, "\t"))
	report.frames.append(frame)


func _sample(image: Image, at: Vector3) -> Dictionary:
	var pixel: Vector2 = camera.unproject_position(at)
	var values: Array[float] = []
	for y in range(-3, 4):
		for x in range(-3, 4):
			var p := Vector2i(clampi(roundi(pixel.x) + x, 0, image.get_width() - 1),
				clampi(roundi(pixel.y) + y, 0, image.get_height() - 1))
			var color: Color = image.get_pixelv(p)
			values.append(color.r * 0.2126 + color.g * 0.7152 + color.b * 0.0722)
	values.sort()
	return {"screen": [pixel.x, pixel.y], "srgb_luminance_median": values[values.size() / 2]}


func _rgb(color: Color) -> Array[float]:
	return [color.r, color.g, color.b]


func _finish() -> void:
	if report.frames.size() != 6:
		report.failures.append("Expected six actual renderer frames.")
	report.engine = Engine.get_version_info().string
	report.passed = report.failures.is_empty()
	var json := FileAccess.open(output.path_join("light_rig.json"), FileAccess.WRITE)
	if json != null:
		json.store_string(JSON.stringify(report, "\t"))
	print("LUMO_LIGHT_RIG ", JSON.stringify(report))
	quit(0 if report.passed else 1)
