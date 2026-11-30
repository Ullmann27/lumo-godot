extends RefCounted
## Shared renderer profile for the authored reference courses and the component
## light rig. The rig never substitutes for a real race or reference-image review.
const REVISION: String = "20261129-cave-bounce-daylight-v2"
const CAVE_AMBIENT: Color = Color("c3d0df")
const CAVE_AMBIENT_ENERGY: float = 0.72
const CAVE_SUN_ENERGY: float = 0.40
const CAVE_FILL_ENERGY: float = 0.62
const CAVE_FILL_COLOR: Color = Color("adc7e7")
const CAVE_FILL_ROTATION: Vector3 = Vector3(48.0, 140.0, 0.0)
const CAVE_FOG: Color = Color("304c65")
const CAVE_FOG_DENSITY: float = 0.00052


static func create(parent: Node3D, mine: bool, low_detail: bool) -> Dictionary:
	# One world environment; two existing directional sources. The lower
	# hemisphere fill is a bounded cave bounce rule, never a vehicle headlamp.
	var atmosphere := ProceduralSkyMaterial.new()
	atmosphere.sky_top_color = Color("096fdf")
	atmosphere.sky_horizon_color = Color("83c7fc")
	atmosphere.ground_horizon_color = Color("88b8c9")
	atmosphere.ground_bottom_color = Color("273d4d")
	atmosphere.sky_curve = 0.18
	atmosphere.sky_energy_multiplier = 0.95
	atmosphere.sun_angle_max = 1.5
	var sky := Sky.new()
	sky.sky_material = atmosphere
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("becddd") if mine else Color("c4d5e8")
	env.ambient_light_energy = 0.34
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.90
	env.tonemap_white = 4.0
	env.adjustment_enabled = false
	env.glow_enabled = false
	env.fog_enabled = true
	env.fog_density = 0.00016 if mine else 0.00011
	env.fog_light_color = Color("a7cadf") if mine else Color("b0d6ee")
	env.fog_aerial_perspective = 0.10
	env.fog_sky_affect = 0.0
	var environment := WorldEnvironment.new()
	environment.name = "ReferenceEnvironment"
	environment.environment = env
	parent.add_child(environment)
	var sun := DirectionalLight3D.new()
	sun.name = "ReferenceSun"
	sun.rotation_degrees = Vector3(-48, -34, 0)
	sun.light_color = Color("fff1dc")
	sun.light_energy = 0.90
	sun.shadow_enabled = not low_detail
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 65.0 if low_detail else 115.0
	# Actual 4.6.3 Compatibility comparison isolated fine rings on even a
	# plain standard-material cube to self-shadowing. The larger margin
	# removed that artifact; it must still be checked in the full race scene.
	sun.shadow_bias = 0.35
	sun.shadow_normal_bias = 1.4
	parent.add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.name = "ReferenceSkyFill"
	fill.rotation_degrees = Vector3(-25, 140, 0)
	fill.light_color = Color("a9c5e4")
	fill.light_energy = 0.18
	fill.shadow_enabled = false
	parent.add_child(fill)
	parent.set_meta("reference_lighting_profile", {
		"grade": REVISION, "ambient_source": "color", "tonemapper": "ACES",
		"shadow_distance_m": sun.directional_shadow_max_distance,
		"dynamic_shadow_lights": 1 if sun.shadow_enabled else 0,
		"directional_lights": 2, "cave_bounce_limited_to_transition_weight": true,
		"measured_device_performance": false, "visual_acceptance": false})
	return capture(env, sun, fill)


static func capture(env: Environment, sun: DirectionalLight3D, fill: DirectionalLight3D) -> Dictionary:
	return {"environment": env, "sun": sun, "fill": fill,
		"ambient_color": env.ambient_light_color, "ambient_energy": env.ambient_light_energy,
		"sun_energy": sun.light_energy, "fill_energy": fill.light_energy,
		"fill_rotation": fill.rotation_degrees, "fill_color": fill.light_color,
		"fog_color": env.fog_light_color, "fog_density": env.fog_density,
		"exposure": env.tonemap_exposure}


static func apply(state: Dictionary, weight: float) -> void:
	var env: Environment = state.environment
	var sun: DirectionalLight3D = state.sun
	var fill: DirectionalLight3D = state.fill
	var w: float = clampf(weight, 0.0, 1.0)
	env.ambient_light_color = (state.ambient_color as Color).lerp(CAVE_AMBIENT, w)
	env.ambient_light_energy = lerpf(float(state.ambient_energy), CAVE_AMBIENT_ENERGY, w)
	sun.light_energy = lerpf(float(state.sun_energy), CAVE_SUN_ENERGY, w)
	fill.light_energy = lerpf(float(state.fill_energy), CAVE_FILL_ENERGY, w)
	fill.light_color = (state.fill_color as Color).lerp(CAVE_FILL_COLOR, w)
	# The two endpoints are less than 90 degrees apart. Quaternion interpolation
	# keeps this presentation transition independent of loop vehicle orientation.
	var from_basis := Basis.from_euler((state.fill_rotation as Vector3) * (PI / 180.0))
	var to_basis := Basis.from_euler(CAVE_FILL_ROTATION * (PI / 180.0))
	fill.basis = Basis(from_basis.get_rotation_quaternion().slerp(to_basis.get_rotation_quaternion(), w))
	env.fog_light_color = (state.fog_color as Color).lerp(CAVE_FOG, w)
	env.fog_density = lerpf(float(state.fog_density), CAVE_FOG_DENSITY, w)
	env.tonemap_exposure = lerpf(float(state.exposure), 1.0, w)
