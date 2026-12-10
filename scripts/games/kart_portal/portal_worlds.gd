extends Node3D
## Own environment for the four outer Portal worlds (sky, crystal, orbit,
## finale): sky, fog, sun, ambient light and a ground layer, built only from
## project shaders/models. City, jungle and ocean keep the original lighting.
## Portal transitions keep coloured distance haze and a denser arch veil.
## Bound both so the near racing line, kerbs and warning boards stay legible
## while the sky and light change around the arch.
const PLAN = preload("res://scripts/games/kart_portal/portal_event_plan.gd")
const ROAD = preload("res://scripts/games/kart_portal/portal_road.gd")
const FESTIVAL_GATE := "res://assets/kart/home_festival/sonnenhafen_festival_gate.glb"
const LIGHT_CHAIN := "res://assets/kart/scenery/models/leuchte_kette.glb"
const NEON_LAMP := "res://assets/kart/scenery/models/leuchte_neon.glb"
const KIT = preload("res://scripts/games/visual/kart_detail_kit.gd")
## Barrier look per world: body colour, metallic, roughness, light strip colour.
const BARRIERS := [
	{"from": 1800.0, "to": 2400.0, "body": Color("eef4fb"), "metal": 0.1, "rough": 0.35, "strip": Color("7fe6ff")},
	{"from": 2400.0, "to": 3000.0, "body": Color("2a1f4a"), "metal": 0.5, "rough": 0.2, "strip": Color("b07bff")},
	{"from": 3000.0, "to": 3600.0, "body": Color("161b26"), "metal": 0.85, "rough": 0.3, "strip": Color("54e6ff")},
	{"from": 3600.0, "to": 4000.0, "body": Color("caa04a"), "metal": 0.75, "rough": 0.3, "strip": Color("ff4060")},
]
const RAIL_INNER := 7.0
const RAIL_OUTER := 7.45
const RAIL_TOP := 0.85
const RAIL_SKIRT := -1.4
const ASTRO = preload("res://scripts/learning/weltraum/astronomy_appearance.gd")
const CLOUD_SEA = preload("res://assets/shaders/signature/signature_cloud_sea.gdshader")
const NIGHT_SKY = preload("res://assets/shaders/kart_night_sky.gdshader")
const STERNWARTE_SKY = preload("res://assets/shaders/signature/sternwarte_sky.gdshader")
const VEIL_M := 45.0
const TRACK_FOG_SCALE := 0.58
const VEIL_PEAK_DENSITY := 0.0068
const TRACK_SKY_FOG_MAX := 0.28
const VEIL_SKY_FOG_MAX := 0.48
const BOUNDARIES := [600.0, 1200.0, 1800.0, 2400.0, 3000.0, 3600.0]
const OUTER := ["sky", "crystal", "space", "finale"]
## Distance culling: scenery further than this along the road is hidden
## (keeps draw calls low on mobile; the road itself always stays).
const CULL_M := 650.0
const CULL_STEP_M := 40.0

## sun: rotation, colour, energy; ambient colour/energy; fog colour/density.
const LOOKS := {
	"sky": {"sun_rot": Vector3(-48, -30, 0), "sun": Color("fff1d6"), "sun_e": 1.10,
		"amb": Color("cfe3ff"), "amb_e": 0.37, "fog": Color("d9e9ff"), "fog_d": 0.0011, "exposure": 0.96},
	"crystal": {"sun_rot": Vector3(-30, 40, 0), "sun": Color("b9a4ff"), "sun_e": 0.55,
		"amb": Color("6fd3ff"), "amb_e": 0.43, "fog": Color("3b2a78"), "fog_d": 0.0024, "exposure": 0.97},
	"space": {"sun_rot": Vector3(-22, -70, 0), "sun": Color("fffaf0"), "sun_e": 1.35,
		"amb": Color("5a6a90"), "amb_e": 0.22, "fog": Color("05070f"), "fog_d": 0.0, "exposure": 1.0},
	"finale": {"sun_rot": Vector3(-12, 160, 0), "sun": Color("ffb36b"), "sun_e": 1.25,
		"amb": Color("c9a2d8"), "amb_e": 0.30, "fog": Color("8a5a8c"), "fog_d": 0.0005, "exposure": 1.0},
}

## Original crystal field models (mobile LOD on low profile).
const CRYSTALS := [
	"res://assets/kart/cavern/mineral_kit/crystal_spire_%s.glb",
	"res://assets/kart/cavern/mineral_kit/crystal_rosette_%s.glb",
	"res://assets/kart/cavern/mineral_kit/crystal_fan_%s.glb",
	"res://assets/kart/cavern/sonnenhafen_biolum_cavern_crystals_%s.glb",
]
const FINALE_SET := [
	["res://assets/kart/signature/wolkensturm/star_tower.glb", 3620.0, 26.0, 20.0, 12.0],
	["res://assets/kart/signature/wolkensturm/sky_tower_b.glb", 3680.0, -28.0, 24.0, 14.0],
	["res://assets/kart/signature/wolkensturm/holo_pylon.glb", 3730.0, 11.0, 7.0, 2.2],
	["res://assets/kart/signature/wolkensturm/holo_pylon.glb", 3730.0, -11.0, 7.0, 2.2],
	["res://assets/kart/signature/wolkensturm/holo_pylon.glb", 3830.0, 11.0, 7.0, 2.2],
	["res://assets/kart/signature/wolkensturm/holo_pylon.glb", 3830.0, -11.0, 7.0, 2.2],
	["res://assets/kart/signature/wolkensturm/holo_pylon.glb", 3930.0, 11.0, 7.0, 2.2],
	["res://assets/kart/signature/wolkensturm/holo_pylon.glb", 3930.0, -11.0, 7.0, 2.2],
	["res://assets/kart/signature/wolkensturm/star_tower.glb", 3960.0, -24.0, 22.0, 12.0],
]

var low_profile := false
var lap_length := 4000.0
var _curve: Curve3D
var _env: Environment
var _sun: DirectionalLight3D
var _base := {}
var _skies := {}
var _current_sky := ""
var _lights: Array = []
var _cullables: Array = []
var _last_cull := -1000.0
var hidden_count := 0
var last_world := ""
var last_veil := 0.0


func build(curve: Curve3D, low: bool) -> void:
	name = "PortalWelten"
	_curve = curve
	low_profile = low
	lap_length = curve.get_baked_length()
	_skies["sky"] = _procedural_sky()
	_skies["crystal"] = _shader_sky(NIGHT_SKY, {"zenith": Color(0.04, 0.02, 0.16), "horizon": Color(0.30, 0.16, 0.55),
		"glow": Color(0.30, 0.80, 0.95), "below": Color(0.10, 0.05, 0.22), "star_density": 0.0022})
	_skies["space"] = ASTRO.environment().sky
	_skies["finale"] = _shader_sky(STERNWARTE_SKY, {"zenith": Vector3(0.16, 0.12, 0.42), "horizon": Vector3(1.0, 0.58, 0.40),
		"ground": Vector3(0.30, 0.18, 0.30), "star_amount": 0.012})
	_cloud_sea()
	_crystal_field()
	_finale_set()
	for entry in BARRIERS:
		_barriers(entry)


## Edge barriers with a light strip and a skirt below the road edge, so the
## road reads as a built deck rather than a strip floating in space.
func _barriers(entry: Dictionary) -> void:
	var from := float(entry.from)
	var to := float(entry.to)
	var body := StandardMaterial3D.new()
	body.albedo_color = entry.body
	body.metallic = float(entry.metal)
	body.roughness = float(entry.rough)
	body.cull_mode = BaseMaterial3D.CULL_DISABLED
	var strip := StandardMaterial3D.new()
	strip.albedo_color = entry.strip
	strip.emission_enabled = true
	strip.emission = entry.strip
	strip.emission_energy_multiplier = 1.4 if low_profile else 2.0
	strip.cull_mode = BaseMaterial3D.CULL_DISABLED
	var step := 6.0 if low_profile else 3.0
	var rows := int(ceil((to - from) / step))
	for side in [-1.0, 1.0]:
		var walls := SurfaceTool.new()
		walls.begin(Mesh.PRIMITIVE_TRIANGLES)
		var lights := SurfaceTool.new()
		lights.begin(Mesh.PRIMITIVE_TRIANGLES)
		# Profile faces (lateral, height) pairs: inner face, top, outer face down to the skirt.
		var faces := [[Vector2(RAIL_INNER, -0.02), Vector2(RAIL_INNER, RAIL_TOP)],
			[Vector2(RAIL_INNER, RAIL_TOP), Vector2(RAIL_OUTER, RAIL_TOP)],
			[Vector2(RAIL_OUTER, RAIL_TOP), Vector2(RAIL_OUTER, RAIL_SKIRT)],
			[Vector2(RAIL_OUTER, RAIL_SKIRT), Vector2(ROAD.HALF_WIDTH - 0.3, RAIL_SKIRT)]]
		for row in rows:
			var a := _placement(from + step * row)
			var b := _placement(minf(to, from + step * (row + 1)))
			for face in faces:
				_quad(walls, a, b, side, face[0], face[1])
			_quad(lights, a, b, side, Vector2(RAIL_INNER - 0.01, RAIL_TOP - 0.22), Vector2(RAIL_INNER - 0.01, RAIL_TOP - 0.08))
		var label := "Leitplanke%d%s" % [int(from), "L" if side < 0.0 else "R"]
		for pair in [[walls, body, label], [lights, strip, label + "Licht"]]:
			var node := MeshInstance3D.new()
			node.name = pair[2]
			node.mesh = (pair[0] as SurfaceTool).commit()
			node.material_override = pair[1]
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.set_meta("road_metres", (from + to) * 0.5)
			node.set_meta("cull_radius", (to - from) * 0.5 + CULL_M)
			add_child(node)


func _quad(tool: SurfaceTool, a: Transform3D, b: Transform3D, side: float, p: Vector2, q: Vector2) -> void:
	var corners := [
		a.origin + a.basis.x * side * p.x + a.basis.y * p.y,
		a.origin + a.basis.x * side * q.x + a.basis.y * q.y,
		b.origin + b.basis.x * side * q.x + b.basis.y * q.y,
		b.origin + b.basis.x * side * p.x + b.basis.y * p.y,
	]
	var normal: Vector3 = ((corners[1] - corners[0]).cross(corners[3] - corners[0])).normalized()
	var order := [0, 1, 2, 0, 2, 3]
	# Face the normal towards the road centre/up consistently on both sides.
	var centre := a.origin + a.basis.y * 0.5
	if normal.dot(centre - corners[0]) < 0.0 and absf(p.y - q.y) > 0.01:
		normal = -normal
		order = [0, 2, 1, 0, 3, 2]
	for index in order:
		tool.set_normal(normal)
		tool.add_vertex(corners[index])


func _procedural_sky() -> Sky:
	var material := ProceduralSkyMaterial.new()
	material.sky_top_color = Color("2f74cf")
	material.sky_horizon_color = Color("d7ebff")
	material.ground_bottom_color = Color("eef4fb")
	material.ground_horizon_color = Color("dfeaf7")
	material.sun_angle_max = 18.0
	var sky := Sky.new()
	sky.sky_material = material
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	return sky


func _shader_sky(shader: Shader, params: Dictionary) -> Sky:
	var material := ShaderMaterial.new()
	material.shader = shader
	for key in params:
		material.set_shader_parameter(key, params[key])
	var sky := Sky.new()
	sky.sky_material = material
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	return sky


func _placement(distance: float, lateral: float = 0.0) -> Transform3D:
	var d := fposmod(distance, lap_length)
	var center := _curve.sample_baked(d, true)
	var tangent := (_curve.sample_baked(fposmod(d + 0.5, lap_length), true) -
		_curve.sample_baked(fposmod(d - 0.5, lap_length), true)).normalized()
	var side := Vector3(-tangent.z, 0.0, tangent.x).normalized()
	var up := side.cross(tangent).normalized()
	return Transform3D(Basis(side, up, -tangent), center + side * lateral)


## Wide ribbon that follows the road at a fixed depth below it.
func _ribbon(label: String, from: float, to: float, depth: float, half_width: float, material: Material, surface_id: int = -1) -> MeshInstance3D:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := 30 if low_profile else 60
	var lowest := INF
	for row in range(rows + 1):
		lowest = minf(lowest, _placement(lerpf(from, to, float(row) / rows)).origin.y)
	for row in range(rows + 1):
		var at := _placement(lerpf(from, to, float(row) / rows))
		var flat := Vector3(at.basis.x.x, 0.0, at.basis.x.z).normalized()
		for side in [-1.0, 1.0]:
			var p: Vector3 = Vector3(at.origin.x, lowest - depth, at.origin.z) + flat * side * half_width
			surface.set_normal(Vector3.UP)
			if surface_id >= 0:
				# Metres, offset far from the shader's centre line and kerbs.
				surface.set_uv(Vector2(p.x + 50000.0, p.z))
				surface.set_uv2(Vector2(1000000.0, float(surface_id)))
			else:
				surface.set_uv(Vector2(p.x, p.z) / 40.0)
			surface.add_vertex(p)
	for row in rows:
		var n := row * 2
		for index in [n, n + 1, n + 2, n + 1, n + 3, n + 2]:
			surface.add_index(index)
	var node := MeshInstance3D.new()
	node.name = label
	node.mesh = surface.commit()
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.set_meta("road_metres", (from + to) * 0.5)
	node.set_meta("cull_radius", (to - from) * 0.5 + CULL_M)
	add_child(node)
	return node


func _cloud_sea() -> void:
	var material := ShaderMaterial.new()
	material.shader = CLOUD_SEA
	material.set_shader_parameter("drift", Vector2(5.0, 1.5))
	_ribbon("Wolkenmeer", 1760.0, 2440.0, 22.0, 420.0, material)


func _crystal_field() -> void:
	# Dark, slightly metallic floor under the crystal field (lit by the crystals).
	# Original signature road shader, surface 3 (crystal obsidian with glowing veins).
	var floor_material := ShaderMaterial.new()
	floor_material.shader = ROAD.SIGNATURE_ROAD
	floor_material.set_shader_parameter("accent", Color("8a6cff"))
	floor_material.set_shader_parameter("accent_glow", 0.0)
	_ribbon("Kristallboden", 2380.0, 3020.0, 1.2, 170.0, floor_material, 3)
	var suffix := "mobile" if low_profile else "high"
	var count := 14 if low_profile else 28
	for i in count:
		var d := 2410.0 + float(i) * 580.0 / float(count)
		var side := -1.0 if i % 2 == 0 else 1.0
		var lateral := side * (13.0 + fposmod(float(i) * 7.3, 26.0))
		var path: String = CRYSTALS[i % CRYSTALS.size()] % suffix
		var scene := load(path) as PackedScene
		if scene == null:
			continue
		var holder := Node3D.new()
		holder.name = "Kristallfeld%02d" % i
		holder.transform = _placement(d, lateral)
		holder.transform.origin.y -= 1.0
		holder.set_meta("model_path", path)
		holder.set_meta("road_metres", d)
		add_child(holder)
		var model := scene.instantiate() as Node3D
		model.name = "Originalmodell"
		holder.add_child(model)
		_fit(model, 5.0 + fposmod(float(i) * 3.1, 7.0), 9.0)
		model.rotate_y(float(i) * 1.7)
	# Distant crystal groups fill the field; always the mobile LOD at that range.
	var far_count := 10 if low_profile else 26
	for i in far_count:
		var d := 2400.0 + float(i) * 600.0 / float(far_count)
		var side := 1.0 if i % 2 == 0 else -1.0
		var lateral := side * (48.0 + fposmod(float(i) * 23.7, 95.0))
		var path: String = CRYSTALS[(i + 1) % CRYSTALS.size()] % "mobile"
		var scene := load(path) as PackedScene
		if scene == null:
			continue
		var holder := Node3D.new()
		holder.name = "Kristallferne%02d" % i
		holder.transform = _placement(d, lateral)
		holder.transform.origin.y -= 2.0
		holder.set_meta("model_path", path)
		holder.set_meta("road_metres", d)
		add_child(holder)
		var model := scene.instantiate() as Node3D
		model.name = "Originalmodell"
		holder.add_child(model)
		_fit(model, 12.0 + fposmod(float(i) * 5.3, 14.0), 22.0)
		model.rotate_y(float(i) * 2.3)
	if not low_profile:
		# Three coloured accent lights over the field; mobile relies on emission.
		for k in 3:
			var light := OmniLight3D.new()
			light.name = "Kristalllicht%d" % k
			light.light_color = [Color("5ff0ff"), Color("c07bff"), Color("7dffb5")][k]
			light.light_energy = 2.2
			light.omni_range = 38.0
			light.shadow_enabled = false
			light.transform = _placement(2480.0 + 190.0 * k, (-1.0 if k % 2 == 0 else 1.0) * 12.0)
			light.transform.origin.y += 7.0
			add_child(light)
			_lights.append(light)


func _original(path: String, label: String, d: float, lateral: float) -> Node3D:
	var scene := load(path) as PackedScene
	if scene == null:
		push_error("[PortalWorlds] Fehlendes Originalmodell: " + path)
		return null
	var holder := Node3D.new()
	holder.name = label
	holder.transform = _placement(d, lateral)
	holder.set_meta("model_path", path)
	holder.set_meta("road_metres", d)
	add_child(holder)
	var model := scene.instantiate() as Node3D
	model.name = "Originalmodell"
	holder.add_child(model)
	return model


## Banner quad with a cell of the original Kart banner atlas (8:1 cells).
func _banner(parent: Node3D, cell: int, width: float, height_m: float) -> void:
	var rect: Rect2 = KIT.banner_rect(cell)
	var quad := QuadMesh.new()
	quad.size = Vector2(width, width / 8.0)
	var material := StandardMaterial3D.new()
	material.albedo_texture = load(KIT.BANNER_ATLAS)
	material.uv1_scale = Vector3(rect.size.x, rect.size.y, 1.0)
	material.uv1_offset = Vector3(rect.position.x, rect.position.y, 0.0)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.emission_enabled = true
	material.emission_texture = material.albedo_texture
	material.emission = Color.WHITE
	material.emission_energy_multiplier = 0.35
	var node := MeshInstance3D.new()
	node.name = "Banner"
	node.mesh = quad
	node.material_override = material
	node.position = Vector3(0, height_m, 0.9)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)


## Godot particle fireworks above the finale plus confetti at the last gate.
func _fireworks() -> void:
	var colours := [Color("ffd35a"), Color("ff4060"), Color("54e6ff"), Color("b07bff")]
	var shells := 1 if low_profile else 3
	for k in shells:
		var burst := CPUParticles3D.new()
		burst.name = "Feuerwerk%d" % k
		burst.amount = 50 if low_profile else 90
		burst.lifetime = 1.8
		burst.explosiveness = 0.95
		burst.preprocess = 0.5
		burst.direction = Vector3.UP
		burst.spread = 180.0
		burst.initial_velocity_min = 9.0
		burst.initial_velocity_max = 13.0
		burst.gravity = Vector3(0, -4.5, 0)
		burst.damping_min = 1.5
		burst.damping_max = 2.5
		burst.scale_amount_min = 0.35
		burst.scale_amount_max = 0.6
		var ramp := Gradient.new()
		ramp.set_color(0, colours[k % colours.size()])
		ramp.set_color(1, Color(colours[(k + 1) % colours.size()], 0.0))
		burst.color_ramp = ramp
		burst.mesh = _spark_mesh()
		var at := _placement(3700.0 + 110.0 * k, (-1.0 if k % 2 == 0 else 1.0) * 22.0)
		burst.position = at.origin + Vector3.UP * (30.0 + 6.0 * k)
		burst.set_meta("road_metres", 3700.0 + 110.0 * k)
		burst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(burst)
	var confetti := CPUParticles3D.new()
	confetti.name = "Konfetti"
	confetti.amount = 70 if low_profile else 180
	confetti.lifetime = 4.0
	confetti.preprocess = 4.0
	confetti.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	confetti.emission_box_extents = Vector3(9.0, 0.5, 14.0)
	confetti.direction = Vector3.DOWN
	confetti.initial_velocity_min = 0.5
	confetti.initial_velocity_max = 1.5
	confetti.gravity = Vector3(0, -1.6, 0)
	confetti.angular_velocity_min = -180.0
	confetti.angular_velocity_max = 180.0
	confetti.scale_amount_min = 0.12
	confetti.scale_amount_max = 0.22
	var paper := Gradient.new()
	paper.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	paper.offsets = PackedFloat32Array([0.0, 0.25, 0.5, 0.75])
	paper.colors = PackedColorArray(colours)
	confetti.color_initial_ramp = paper
	var quad := QuadMesh.new()
	quad.size = Vector2(1.0, 0.6)
	var paper_material := StandardMaterial3D.new()
	paper_material.vertex_color_use_as_albedo = true
	paper_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	quad.material = paper_material
	confetti.mesh = quad
	confetti.transform = _placement(3890.0, 0.0)
	confetti.position += confetti.transform.basis.y * 10.0
	confetti.set_meta("road_metres", 3890.0)
	confetti.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(confetti)


func _spark_mesh() -> QuadMesh:
	var quad := QuadMesh.new()
	quad.size = Vector2(1.0, 1.0)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	# Soft round spark instead of a hard square.
	var glow := GradientTexture2D.new()
	glow.fill = GradientTexture2D.FILL_RADIAL
	glow.fill_from = Vector2(0.5, 0.5)
	glow.fill_to = Vector2(0.5, 0.0)
	glow.width = 32
	glow.height = 32
	var falloff := Gradient.new()
	falloff.set_color(0, Color(1, 1, 1, 1))
	falloff.set_color(1, Color(1, 1, 1, 0))
	glow.gradient = falloff
	material.albedo_texture = glow
	quad.material = material
	return quad


func _finale_set() -> void:
	var floor_material := StandardMaterial3D.new()
	floor_material.albedo_color = Color("2a1838")
	floor_material.roughness = 0.6
	floor_material.emission_enabled = true
	floor_material.emission = Color("3a1440")
	floor_material.emission_energy_multiplier = 0.25
	_ribbon("Finalplaza", 3580.0, 4000.0, 1.0, 120.0, floor_material)
	# Festive avenue: original neon lamps on both edges.
	var pairs := 5 if low_profile else 9
	for i in pairs:
		var d := 3620.0 + float(i) * 360.0 / float(pairs)
		for side in [-1.0, 1.0]:
			var lamp := _original(NEON_LAMP, "Festlicht%02d%s" % [i, "L" if side < 0.0 else "R"], d, side * 10.2)
			if lamp != null:
				_fit(lamp, 6.0, 4.0)
	# Three original festival gates over the road, each with a LUMO-Kart banner
	# (original banner atlas) and a string of lights hung across the road.
	for k in 3:
		var d := 3680.0 + 100.0 * float(k)
		var gate := _original(FESTIVAL_GATE, "Festtor%d" % k, d, 0.0)
		if gate != null:
			# 7.8 m authored width -> 18 m: clears the 14 m road and barriers.
			_fit(gate, 13.5, 18.0)
			_banner(gate.get_parent(), 22 if k != 1 else 31, 9.0, 12.4)
	# Original light chains as authored: 14 m garlands along both edges of the
	# finishing straight (only the LOD0 mesh is shown).
	var chain_step := 28.0 if low_profile else 14.0
	var chains := int(350.0 / chain_step)
	for i in chains:
		var d := 3630.0 + chain_step * float(i)
		for side in [-1.0, 1.0]:
			var chain := _original(LIGHT_CHAIN, "Lichterkette%02d%s" % [i, "L" if side < 0.0 else "R"], d, side * 8.3)
			if chain == null:
				continue
			for child in chain.get_children():
				if child is MeshInstance3D and not str(child.name).ends_with("lod0"):
					(child as MeshInstance3D).visible = false
			# Authored along +Z; the road runs along -Z of the placement basis.
			chain.position = Vector3(0, 0, -7.0)
	_fireworks()
	for row in FINALE_SET:
		var scene := load(str(row[0])) as PackedScene
		if scene == null:
			continue
		var holder := Node3D.new()
		holder.name = "Finale_%s_%d" % [str(row[0]).get_file().get_basename(), int(row[1])]
		holder.transform = _placement(float(row[1]), float(row[2]))
		holder.set_meta("model_path", str(row[0]))
		holder.set_meta("road_metres", float(row[1]))
		add_child(holder)
		var model := scene.instantiate() as Node3D
		model.name = "Originalmodell"
		holder.add_child(model)
		_fit(model, float(row[3]), float(row[4]))


static func _bounds(node: Node, transform: Transform3D) -> AABB:
	var here := transform
	if node is Node3D:
		here = transform * (node as Node3D).transform
	var result := AABB()
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		result = here * (node as MeshInstance3D).mesh.get_aabb()
	for child in node.get_children():
		var addition := _bounds(child, here)
		if addition.has_volume():
			result = result.merge(addition) if result.has_volume() else addition
	return result


static func _fit(model: Node3D, height: float, span: float) -> void:
	var bounds := _bounds(model, Transform3D.IDENTITY)
	if not bounds.has_volume():
		return
	var factor := minf(height / bounds.size.y, span / maxf(bounds.size.x, bounds.size.z))
	var center := bounds.get_center()
	model.scale = Vector3.ONE * factor
	model.position = Vector3(-center.x, -bounds.position.y, -center.z) * factor


func _find_environment() -> void:
	var world := get_parent()
	while world != null and not world.has_method("position_at"):
		world = world.get_parent()
	if world == null:
		return
	for child in world.get_children():
		if child is WorldEnvironment and _env == null:
			_env = (child as WorldEnvironment).environment
		elif child is DirectionalLight3D and _sun == null:
			_sun = child
	if _env == null or _sun == null:
		return
	_base = {"sky": _env.sky, "sun_rot": _sun.rotation_degrees, "sun": _sun.light_color,
		"sun_e": _sun.light_energy, "amb": _env.ambient_light_color, "amb_e": _env.ambient_light_energy,
		"fog": _env.fog_light_color, "fog_d": _env.fog_density, "exposure": _env.tonemap_exposure,
		"fog_sky": _env.fog_sky_affect}


func _collect_cullables() -> void:
	var stage := get_parent()
	if stage == null:
		return
	for group in [stage, stage.get_node_or_null("Dschungelwelt"), stage.get_node_or_null("Ozeanwelt"),
			stage.get_node_or_null("PortalEreignisse"), self]:
		if group == null:
			continue
		for child in group.get_children():
			if child is Node3D and child.has_meta("road_metres") and not str(child.name).ends_with("_Warnung"):
				_cullables.append(child)


func _circular(a: float, b: float) -> float:
	var gap := absf(fposmod(a, lap_length) - fposmod(b, lap_length))
	return minf(gap, lap_length - gap)


func _cull(d: float, world: String, veil: float) -> void:
	if _cullables.is_empty():
		_collect_cullables()
	if absf(d - _last_cull) < CULL_STEP_M and veil <= 0.0:
		return
	_last_cull = d
	hidden_count = 0
	for node in _cullables:
		if not is_instance_valid(node):
			continue
		var show := _circular(d, float(node.get_meta("road_metres"))) <= float(node.get_meta("cull_radius", CULL_M))
		if node.has_meta("world_only"):
			show = show and (world == str(node.get_meta("world_only")) or veil > 0.0)
		(node as Node3D).visible = show
		if not show:
			hidden_count += 1


func world_at(lap_metres: float) -> String:
	return PLAN.world_at(clampf(fposmod(lap_metres, lap_length), 0.0, float(PLAN.LENGTH_METERS)))


func _look(world: String) -> Dictionary:
	return LOOKS[world] if LOOKS.has(world) else _base


## Applies the environment for the kart's (or a viewer's) road distance.
func update(distance: float) -> void:
	if _env == null:
		_find_environment()
		if _env == null:
			return
	var d := fposmod(distance, lap_length)
	var world := world_at(d)
	var look := _look(world)
	var veil := 0.0
	var other := look
	for boundary in BOUNDARIES + [0.0, lap_length]:
		var gap := d - float(boundary)
		if absf(gap) < VEIL_M:
			var before := world_at(fposmod(float(boundary) - 1.0, lap_length))
			var after := world_at(float(boundary) + 1.0)
			if before == after or (not OUTER.has(before) and not OUTER.has(after)):
				continue
			veil = 1.0 - absf(gap) / VEIL_M
			other = _look(after if gap < 0.0 else before)
			break
	var mix := veil * 0.5
	var sky: Sky = _skies.get(world, _base.sky)
	if sky != _env.sky:
		_env.sky = sky
	_current_sky = world
	_sun.rotation_degrees = (look.sun_rot as Vector3).lerp(other.sun_rot, mix)
	_sun.light_color = (look.sun as Color).lerp(other.sun, mix)
	_sun.light_energy = lerpf(float(look.sun_e), float(other.sun_e), mix)
	_env.ambient_light_color = (look.amb as Color).lerp(other.amb, mix)
	_env.ambient_light_energy = lerpf(float(look.amb_e), float(other.amb_e), mix)
	_env.tonemap_exposure = lerpf(float(look.exposure), float(other.exposure), mix)
	var fog_colour := (look.fog as Color).lerp(other.fog, mix)
	var density := lerpf(float(look.fog_d), float(other.fog_d), mix) * TRACK_FOG_SCALE
	# The palette follows the adjacent worlds: no white wash over the
	# road. At the arch, keep the stronger effect in the distant scenery.
	_env.fog_light_color = fog_colour
	_env.fog_density = lerpf(density, VEIL_PEAK_DENSITY, pow(veil, 1.6))
	var sky_fog := minf(float(_base.get("fog_sky", 1.0)), TRACK_SKY_FOG_MAX)
	_env.fog_sky_affect = lerpf(sky_fog, VEIL_SKY_FOG_MAX, veil)
	_cull(d, world, veil)
	for light in _lights:
		(light as OmniLight3D).visible = world == "crystal"
	last_world = world
	last_veil = veil
