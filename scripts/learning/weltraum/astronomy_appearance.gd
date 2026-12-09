extends RefCounted

const STAR_MAP: Texture2D = preload("res://assets/learning/weltraum/gaia_milky_way.webp")
const MOON_MAP: Texture2D = preload("res://assets/learning/weltraum/moon_lroc.webp")
const MARS_MAP: Texture2D = preload("res://assets/learning/weltraum/mars_viking.webp")
const JUPITER_MAP: Texture2D = preload("res://assets/learning/weltraum/jupiter_opal.webp")
const SKYGRADE := preload("res://scripts/learning/weltraum/astronomy_sky.gdshader")
const SURFACE := preload("res://scripts/learning/weltraum/astronomy_surface.gdshader")
const RINGS := preload("res://scripts/learning/weltraum/saturn_annulus.gdshader")
const SOLAR := preload("res://scripts/learning/weltraum/solar_photosphere.gdshader")
const ATTRIBUTION := "Sternhimmel: NASA/GSFC/SVS (Gaia DR2, Hipparcos, Tycho). Mond: NASA/GSFC/LRO/LROC. Mars: NASA/JPL-Caltech/USGS. Jupiter: NASA/ESA/Goddard/OPAL."


static func environment() -> Environment:
	var panorama := ShaderMaterial.new()
	panorama.shader = SKYGRADE
	panorama.set_shader_parameter("star_survey", STAR_MAP)
	panorama.set_shader_parameter("diffuse_gain", 0.18)
	var sky := Sky.new()
	sky.sky_material = panorama
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	sky.process_mode = Sky.PROCESS_MODE_QUALITY
	# The material contains no TIME or position-dependent effects.
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	# The survey is visible art, not a local light source. Every world instead faces the Sun.
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_energy = 0.0
	return env


static func sphere(radius: float, segments: int) -> SphereMesh:
	var result := SphereMesh.new()
	result.radius = radius
	result.height = radius * 2.0
	result.radial_segments = segments
	result.rings = segments >> 1
	return result


static func planet(index: int, radius: float, sun_dir: Vector3) -> SphereMesh:
	var colors: Array[Color] = [
		Color("#918987"), Color("#e6cf9f"), Color("#ffffff"), Color("#b77856"),
		Color("#d2b79d"), Color("#d2ba92"), Color("#adced5"), Color("#8ab9ce"),
	]
	var atmospheres: Array[Color] = [
		Color.TRANSPARENT, Color(0.90, 0.71, 0.40, 0.095), Color.TRANSPARENT, Color(0.89, 0.47, 0.26, 0.070),
		Color(0.80, 0.74, 0.62, 0.045), Color(0.80, 0.70, 0.48, 0.062),
		Color(0.49, 0.74, 0.80, 0.065), Color(0.33, 0.61, 0.80, 0.070),
	]
	var map: Texture2D
	if index == 3:
		map = MARS_MAP
	elif index == 4:
		map = JUPITER_MAP
	var patterns := PackedInt32Array([1, 2, 0, 0, 0, 3, 4, 5])
	var mesh := sphere(radius, 80 if map != null else 64)
	mesh.material = surface(map, colors[index], atmospheres[index], patterns[index], sun_dir)
	return mesh


static func surface(map: Texture2D, color: Color, atmosphere: Color, pattern: int, sun_dir: Vector3) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = SURFACE
	material.set_shader_parameter("measured_map", map != null)
	if map != null:
		material.set_shader_parameter("surface_map", map)
	material.set_shader_parameter("base_color", color)
	material.set_shader_parameter("atmosphere", atmosphere)
	material.set_shader_parameter("atmosphere_pattern", pattern)
	material.set_shader_parameter("sun_direction", sun_dir)
	return material


static func moon(radius: float, sun_dir: Vector3) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = "Mond"
	var moon_mesh := sphere(radius, 64)
	moon_mesh.material = surface(MOON_MAP, Color.WHITE, Color.TRANSPARENT, 0, sun_dir)
	node.mesh = moon_mesh
	return node


static func saturn_rings(radius: float, sun_dir: Vector3) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = "Saturnringe"
	var mesh := PlaneMesh.new()
	mesh.size = Vector2.ONE * radius * 2.32 * 2.0
	var material := ShaderMaterial.new()
	material.shader = RINGS
	material.set_shader_parameter("planet_radius", radius)
	material.set_shader_parameter("solar_direction", sun_dir)
	mesh.material = material
	node.mesh = mesh
	node.rotation.z = deg_to_rad(26.7)
	return node


static func sun(radius: float) -> SphereMesh:
	var mesh := sphere(radius, 64)
	var material := ShaderMaterial.new()
	material.shader = SOLAR
	mesh.material = material
	return mesh


static func vesta(radius: float, sun_dir: Vector3) -> MeshInstance3D:
	# Bounded procedural geometry, not an imported shape reconstruction.
	var node := MeshInstance3D.new()
	node.name = "Vesta"
	node.mesh = _rock(radius, 36)
	node.material_override = surface(null, Color("#81776f"), Color.TRANSPARENT, 1, sun_dir)
	return node


static func asteroid_belt(sun_at: Vector3, vesta_at: Vector3) -> MultiMeshInstance3D:
	# Exaggerated representative silhouettes, not a dense flight hazard.
	# Every rock is real 3D geometry, batched into one draw call.
	var node := MultiMeshInstance3D.new()
	node.name = "Hauptguertel"
	node.position = sun_at
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("#797778")
	material.roughness = 1.0
	var rock := _rock(1.0, 8)
	rock.surface_set_material(0, material)
	var field := MultiMesh.new()
	field.transform_format = MultiMesh.TRANSFORM_3D
	field.mesh = rock
	var objects := asteroid_belt_layout(sun_at, vesta_at)
	field.instance_count = objects.size()
	for index in objects.size():
		field.set_instance_transform(index, objects[index])
	node.multimesh = field
	return node


static func asteroid_belt_layout(sun_at: Vector3, vesta_at: Vector3) -> Array[Transform3D]:
	var objects: Array[Transform3D] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 675430
	for index in 112:
		var azimuth := TAU * float(index) / 112.0 + rng.randf_range(-0.02, 0.02)
		var distance := rng.randf_range(31.5, 37.5)
		var local := Vector3(cos(azimuth) * distance, rng.randf_range(-1.6, 1.6), sin(azimuth) * distance)
		if (sun_at + local).distance_to(vesta_at) < 2.4:
			continue
		var size := rng.randf_range(0.06, 0.24)
		var axes := Basis.from_euler(Vector3(rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU))
		objects.append(Transform3D(axes.scaled(Vector3(size, size * 0.84, size * 0.75)), local))
	return objects


static func _rock(radius: float, segments: int) -> ArrayMesh:
	var source := sphere(radius, segments)
	var data := source.get_mesh_arrays()
	var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	for index in points.size():
		var vertex := points[index]
		var direction := vertex / radius
		var relief := 0.86 + 0.07 * sin(direction.x * 11.0 + direction.z * 3.0) * cos(direction.y * 8.0)
		# Flattening in one direction distinguishes it from the eight planets.
		points[index] = vertex * Vector3(1.0, 0.79, 0.91) * relief
	data[Mesh.ARRAY_VERTEX] = points
	var unlit := ArrayMesh.new()
	unlit.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
	var tool := SurfaceTool.new()
	tool.create_from(unlit, 0)
	tool.generate_normals()
	return tool.commit()
