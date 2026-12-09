extends SceneTree

const APPEARANCE := preload("res://scripts/learning/weltraum/astronomy_appearance.gd")
const EXPEDITION := preload("res://scenes/learning/space_expedition.tscn")
var checks := 0
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("[AstronomyAppearance] FAIL: " + message)


func _run() -> void:
	var scene := EXPEDITION.instantiate()
	root.add_child(scene)
	await process_frame
	var sky_node := scene.viewport.get_node_or_null("AstronomischerSternhimmel") as WorldEnvironment
	_check(sky_node != null, "the running expedition uses the astronomy environment")
	if sky_node == null:
		quit(1)
		return
	var env := sky_node.environment
	_check(env.background_mode == Environment.BG_SKY, "sky covers all directions independently of camera position")
	var map := env.sky.sky_material as ShaderMaterial
	var panorama: Texture2D = map.get_shader_parameter("star_survey") if map != null else null
	_check(panorama != null and panorama == APPEARANCE.STAR_MAP, "Gaia panorama rather than origin-bound mesh stars")
	if panorama == null:
		quit(1)
		return
	_check(panorama.get_width() == 4096 and panorama.get_height() == 2048, "full 4K equirectangular asset imported")
	_check(env.ambient_light_energy == 0.0, "sky does not light the planet nightside")
	_check(not String(sky_node.get_meta("source_credit", "")).is_empty(), "sources travel with the sky")
	var img := panorama.get_image()
	_check(img != null and not img.is_empty(), "imported sky contains actual pixels")
	if img != null:
		var min_value := 1.0
		var max_value := 0.0
		for y in range(36, img.get_height(), 47):
			for x in range(19, img.get_width(), 43):
				var v := img.get_pixel(x, y).v
				min_value = minf(min_value, v)
				max_value = maxf(max_value, v)
		_check(min_value < 0.025, "retains almost-black regions")
		_check(max_value > 0.65, "contains highlights rather than flat darkness")
	_check(scene.bodies.size() == 8, "all eight planet meshes survive")
	for i in scene.bodies.size():
		var body := scene.bodies[i] as MeshInstance3D
		var mesh := body.mesh as SphereMesh
		var material := mesh.material as ShaderMaterial
		var got: Vector3 = material.get_shader_parameter("sun_direction")
		var want: Vector3 = (scene.sun.position - body.position).normalized()
		_check(got.is_equal_approx(want), "%s lit from the actual Sun" % body.name)
		_check(mesh.radial_segments <= 96 and mesh.rings <= 48, "%s respects segment budget" % body.name)
	var earth := scene.bodies[2] as MeshInstance3D
	var moon := scene.viewport.get_node_or_null("Mond") as MeshInstance3D
	_check(moon != null and moon in scene.solar_nodes and earth.get_node_or_null("Mond") == null, "independent 3D Moon rebases with other destinations and is not spun with earth's surface")
	if moon != null:
		_check(is_equal_approx(moon.mesh.radius / earth.mesh.radius, 0.273), "Moon-to-Earth radius ratio")
		_check(moon.mesh.material.get_shader_parameter("surface_map") == APPEARANCE.MOON_MAP, "measured lunar texture used")
		_check((moon.position - earth.position).length() > earth.mesh.radius + moon.mesh.radius, "Moon does not intersect Earth")
	var mars_mesh := (scene.bodies[3] as MeshInstance3D).mesh as SphereMesh
	var jupiter_mesh := (scene.bodies[4] as MeshInstance3D).mesh as SphereMesh
	_check(mars_mesh.material.get_shader_parameter("surface_map") == APPEARANCE.MARS_MAP, "Mars uses NASA Viking mosaic")
	_check(jupiter_mesh.material.get_shader_parameter("surface_map") == APPEARANCE.JUPITER_MAP, "Jupiter uses Hubble OPAL map")
	var jupiter_pixels := APPEARANCE.JUPITER_MAP.get_image()
	_check(jupiter_pixels != null and jupiter_pixels.get_size() == Vector2i(2048, 1024), "Jupiter keeps 2K map detail")
	if jupiter_pixels != null:
		_check(jupiter_pixels.get_pixel(1024, 0).v > 0.15 and jupiter_pixels.get_pixel(1024, 1023).v > 0.15, "unobserved caps have documented illustrative color, not black holes")
	var saturn := scene.bodies[5] as MeshInstance3D
	var rings := saturn.get_node_or_null("Saturnringe") as MeshInstance3D
	_check(rings != null and rings.mesh is PlaneMesh, "Saturn ring is a real thin plane not a thick torus")
	if rings != null:
		_check(is_equal_approx(rad_to_deg(rings.rotation.z), 26.7), "Saturn ring obliquity")
		_check((rings.mesh.material as ShaderMaterial).shader == APPEARANCE.RINGS, "dedicated radial and planet-shadow geometry")
	_check((scene.sun.mesh as SphereMesh).material.shader == APPEARANCE.SOLAR, "Sun uses independent photosphere material")
	var stars := 0
	for child in scene.viewport.get_children():
		if child is MultiMeshInstance3D and child.name != "Hauptguertel":
			stars += child.multimesh.instance_count
	_check(stars == 0, "no local tiled star meshes; full sky remains behind distant flight")
	var belt := scene.viewport.get_node_or_null("Hauptguertel") as MultiMeshInstance3D
	_check(belt != null and belt.multimesh.mesh is ArrayMesh and belt.multimesh.instance_count <= 112, "sparsely batched 3D belt, not replacement sky")
	var vesta := scene.viewport.get_node_or_null("Vesta") as MeshInstance3D
	_check(vesta != null and vesta.mesh is ArrayMesh and vesta.material_override is ShaderMaterial, "Vesta is rendered as its own irregular shape")
	scene.queue_free()
	await process_frame
	print("[AstronomyAppearance] %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
