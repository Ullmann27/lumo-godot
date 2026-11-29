extends RefCounted
## Blends the existing reference environment along the real course coordinate.
## This owns no road, vehicle, timer or hazard; one player camera chooses the
## shared grade, while all mechanical cues keep the same meshes and emission.
const STATE_META: StringName = &"reference_lighting_state"
const RESPONSE_RATE: float = 5.0


static func shadow_enabled(low_detail: bool) -> bool:
	return not low_detail


static func transition_ranges(course: Dictionary) -> Dictionary:
	if str(course.get("id", "")) != "tiefenrausch":
		return {}
	var entry: Dictionary = {}
	var exit_tunnel: Dictionary = {}
	for tunnel: Dictionary in course.get("tunnels", []):
		if str(tunnel.get("kind", "")) == "entry":
			entry = tunnel
		elif str(tunnel.get("kind", "")) == "exit":
			exit_tunnel = tunnel
	if entry.is_empty() or exit_tunnel.is_empty():
		return {}
	return {"entry_start": float(entry.start),
		"entry_end": minf(float(entry.start) + 125.0, float(entry.end)),
		"exit_start": maxf(float(exit_tunnel.start), float(exit_tunnel.end) - 100.0),
		"exit_end": float(exit_tunnel.end) + 80.0,
		"length": float(course.length)}


static func target_weight(ranges: Dictionary, distance: float) -> float:
	if ranges.is_empty():
		return 0.0
	var d: float = fposmod(distance, float(ranges.length))
	return smoothstep(float(ranges.entry_start), float(ranges.entry_end), d) * (
		1.0 - smoothstep(float(ranges.exit_start), float(ranges.exit_end), d))


static func advance_weight(previous: float, target: float, delta: float) -> float:
	if delta <= 0.0:
		return previous
	return lerpf(previous, clampf(target, 0.0, 1.0), 1.0 - exp(-RESPONSE_RATE * delta))


static func prepare(world) -> bool:
	var course: Dictionary = world.get_meta(&"reference_course", {})
	var ranges: Dictionary = transition_ranges(course)
	if ranges.is_empty():
		return false
	var environment: WorldEnvironment = world.get_node_or_null("ReferenceEnvironment")
	var sun: DirectionalLight3D = world.get_node_or_null("ReferenceSun")
	var fill: DirectionalLight3D = world.get_node_or_null("ReferenceSkyFill")
	# Geometry-only probes intentionally have no environment. Never create a
	# second WorldEnvironment or disturb an unrelated world's renderer here.
	if environment == null or environment.environment == null or sun == null or fill == null:
		return false
	var env: Environment = environment.environment
	if world.has_meta(STATE_META):
		var previous: Dictionary = world.get_meta(STATE_META)
		if previous.get("environment") == env and previous.get("sun") == sun:
			return true
	world.set_meta(STATE_META, {"ranges": ranges, "weight": 0.0,
		"environment": env, "sun": sun, "fill": fill,
		"ambient_color": env.ambient_light_color, "ambient_energy": env.ambient_light_energy,
		"sun_energy": sun.light_energy, "fill_energy": fill.light_energy,
		"fog_color": env.fog_light_color, "fog_density": env.fog_density,
		"exposure": env.tonemap_exposure, "phase": "daylight"})
	return true


static func update(world, distance: float, delta: float) -> void:
	if not world.has_meta(STATE_META):
		return
	var state: Dictionary = world.get_meta(STATE_META)
	var sun: DirectionalLight3D = state.sun
	var fill: DirectionalLight3D = state.fill
	if not is_instance_valid(sun) or not is_instance_valid(fill):
		return
	var env: Environment = state.environment
	var length: float = float(state.ranges.length)
	var d: float = fposmod(distance, length)
	var target: float = target_weight(state.ranges, d)
	var initial: bool = not state.has("last_distance")
	var route_step: float = 0.0 if initial else absf(fposmod(
		d - float(state.last_distance) + length * 0.5, length) - length * 0.5)
	# A rescue or a deliberately positioned capture has already changed camera
	# location. Grade that destination immediately, instead of dragging the
	# former cave/exterior illumination across the new scene for several frames.
	var weight: float = target if initial or route_step > 30.0 else advance_weight(float(state.weight), target, delta)
	state.last_distance = d
	state.weight = weight
	state.phase = "daylight" if weight < 0.01 else ("cavern" if weight > 0.99 else "transition")
	# Keep enough cool ambient light to read the asphalt even in LOW; lantern
	# meshes and the three shadowless local landmark lamps remain independent.
	env.ambient_light_color = (state.ambient_color as Color).lerp(Color("52789a"), weight)
	env.ambient_light_energy = lerpf(float(state.ambient_energy), 0.34, weight)
	sun.light_energy = lerpf(float(state.sun_energy), 0.12, weight)
	fill.light_energy = lerpf(float(state.fill_energy), 0.10, weight)
	env.fog_light_color = (state.fog_color as Color).lerp(Color("254860"), weight)
	env.fog_density = lerpf(float(state.fog_density), 0.00090, weight)
	env.tonemap_exposure = lerpf(float(state.exposure), 1.0, weight)
