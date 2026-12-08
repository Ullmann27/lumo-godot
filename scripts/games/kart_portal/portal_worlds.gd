extends Node3D
## Own environment for the four outer Portal worlds (sky, crystal, orbit,
## finale): sky, fog, sun, ambient light and a ground layer, built only from
## project shaders/models. City, jungle and ocean keep the original lighting.
## Portal transitions: a fog veil thickens towards each portal arch, the sky
## swaps inside the arch and the veil clears behind it; light and ambient
## colour blend over the same span, so there is no hard cut.
const PLAN = preload("res://scripts/games/kart_portal/portal_event_plan.gd")
const ASTRO = preload("res://scripts/learning/weltraum/astronomy_appearance.gd")
const CLOUD_SEA = preload("res://assets/shaders/signature/signature_cloud_sea.gdshader")
const NIGHT_SKY = preload("res://assets/shaders/kart_night_sky.gdshader")
const STERNWARTE_SKY = preload("res://assets/shaders/signature/sternwarte_sky.gdshader")
const VEIL_M := 45.0
const BOUNDARIES := [600.0, 1200.0, 1800.0, 2400.0, 3000.0, 3600.0]
const OUTER := ["sky", "crystal", "space", "finale"]
## Distance culling: scenery further than this along the road is hidden
## (keeps draw calls low on mobile; the road itself always stays).
const CULL_M := 650.0
const CULL_STEP_M := 40.0

## sun: rotation, colour, energy; ambient colour/energy; fog colour/density.
const LOOKS := {
	"sky": {"sun_rot": Vector3(-48, -30, 0), "sun": Color("fff1d6"), "sun_e": 1.15,
		"amb": Color("cfe3ff"), "amb_e": 0.42, "fog": Color("d9e9ff"), "fog_d": 0.0011, "exposure": 1.0},
	"crystal": {"sun_rot": Vector3(-30, 40, 0), "sun": Color("b9a4ff"), "sun_e": 0.55,
		"amb": Color("6fd3ff"), "amb_e": 0.50, "fog": Color("3b2a78"), "fog_d": 0.0024, "exposure": 1.05},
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
func _ribbon(label: String, from: float, to: float, depth: float, half_width: float, material: Material) -> MeshInstance3D:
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
	var floor_material := StandardMaterial3D.new()
	floor_material.albedo_color = Color("1a1430")
	floor_material.roughness = 0.35
	floor_material.metallic = 0.25
	_ribbon("Kristallboden", 2380.0, 3020.0, 1.2, 160.0, floor_material)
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


func _finale_set() -> void:
	var floor_material := StandardMaterial3D.new()
	floor_material.albedo_color = Color("2a1838")
	floor_material.roughness = 0.6
	floor_material.emission_enabled = true
	floor_material.emission = Color("3a1440")
	floor_material.emission_energy_multiplier = 0.25
	_ribbon("Finalplaza", 3580.0, 4000.0, 1.0, 120.0, floor_material)
	# Festive avenue: original neon and string lights on both road edges.
	var pairs := 7 if low_profile else 14
	for i in pairs:
		var d := 3615.0 + float(i) * 370.0 / float(pairs)
		for side in [-1.0, 1.0]:
			var path := "res://assets/kart/scenery/models/leuchte_neon.glb" if i % 2 == 0 else "res://assets/kart/scenery/models/leuchte_kette.glb"
			var scene := load(path) as PackedScene
			if scene == null:
				continue
			var holder := Node3D.new()
			holder.name = "Festlicht%02d%s" % [i, "L" if side < 0.0 else "R"]
			holder.transform = _placement(d, side * 8.6)
			holder.set_meta("model_path", path)
			holder.set_meta("road_metres", d)
			add_child(holder)
			var model := scene.instantiate() as Node3D
			model.name = "Originalmodell"
			holder.add_child(model)
			_fit(model, 5.5, 3.0)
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
	var density := lerpf(float(look.fog_d), float(other.fog_d), mix)
	# The veil: dense, sky-covering fog inside the arch hides the sky swap.
	_env.fog_light_color = fog_colour.lerp(Color(0.92, 0.94, 1.0), veil * 0.35)
	_env.fog_density = lerpf(density, 0.045, pow(veil, 1.6))
	_env.fog_sky_affect = lerpf(float(_base.get("fog_sky", 1.0)), 1.0, veil)
	_cull(d, world, veil)
	for light in _lights:
		(light as OmniLight3D).visible = world == "crystal"
	last_world = world
	last_veil = veil
