extends RefCounted
## First Portal Expedition stage. Original in-project models; asset fitting is
## relative to the real PortalRoad curve. No extra scenes are loaded for the
## other worlds and nothing is registered in the production Kart menu yet.
const START := "res://assets/kart/gates/lumo_kart_start_finish_gate_mobile.glb"
const SKYLINE := "res://assets/kart/scenery/landmarks/holo_city.glb"
const PORTAL := "res://assets/kart/production/tracks/holo_city/portal_entry.glb"
const PORTAL_LOD := "res://assets/kart/production/tracks/holo_city/portal_entry_lod1.glb"
const ROAD := preload("res://scripts/games/kart_portal/portal_road.gd")
const PORTAL_METRES := 600.0
const TURBO_METRES := [100.0, 124.0, 148.0]
const TURBO_HALF_WIDTH := 3.2
const TURBO_DEPTH := 5.2
const MAX_SWEEP_M := 85.0
const PORTAL_CLEAR_WIDTH_M := 11.8
const COLORS := [Color("24dfff"), Color("a371ff"), Color("ffc954")]


static func build(curve: Curve3D, low_profile: bool) -> Node3D:
	var stage := Node3D.new()
	stage.name = "LumoCity"
	var start := _attach_model(stage, curve, "Startbogen", START, 0.0)
	if start != null:
		start.scale = Vector3(18.5, 12.0, 9.0)
		start.position.y = 0.703021 * start.scale.y - 0.12
	var skyline := _attach_model(stage, curve, "CityLandmark", SKYLINE, 215.0, 32.0)
	if skyline != null:
		skyline.scale = Vector3.ONE * 3.4
	var gate := _attach_model(stage, curve, "Dschungelportal",
		PORTAL_LOD if low_profile else PORTAL, PORTAL_METRES)
	if gate != null:
		# Width comes from the source manifest, not from its decorative bounding box.
		gate.scale.x = (ROAD.HALF_WIDTH * 2.0 + 1.0) / PORTAL_CLEAR_WIDTH_M
	for index in TURBO_METRES.size():
		var marker := MeshInstance3D.new()
		marker.name = "Turbo%d" % (index + 1)
		var plane := PlaneMesh.new()
		plane.size = Vector2(TURBO_HALF_WIDTH * 2.0, TURBO_DEPTH)
		marker.mesh = plane
		var material := StandardMaterial3D.new()
		material.albedo_color = COLORS[index]
		material.emission_enabled = true
		material.emission = COLORS[index]
		material.emission_energy_multiplier = 0.62 if low_profile else 0.95
		material.roughness = 0.61
		marker.material_override = material
		marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var at := _placement(curve, float(TURBO_METRES[index]))
		at.origin += at.basis.y * 0.09
		marker.transform = at
		stage.add_child(marker)
	return stage


static func _placement(curve: Curve3D, distance: float, lateral: float = 0.0) -> Transform3D:
	var length := curve.get_baked_length()
	var d := fposmod(distance, length)
	var center := curve.sample_baked(d, true)
	var tangent := (curve.sample_baked(fposmod(d + 0.5, length), true) -
		curve.sample_baked(fposmod(d - 0.5, length), true)).normalized()
	var side := Vector3(-tangent.z, 0.0, tangent.x).normalized()
	var up := side.cross(tangent).normalized()
	return Transform3D(Basis(side, up, -tangent), center + side * lateral)


static func _attach_model(stage: Node3D, curve: Curve3D, label: String, path: String,
		distance: float, lateral: float = 0.0) -> Node3D:
	var scene := load(path) as PackedScene
	if scene == null:
		push_error("[PortalCity] Fehlendes Originalmodell: " + path)
		return null
	var visual := scene.instantiate() as Node3D
	if visual == null:
		return null
	var marker := Node3D.new()
	marker.name = label
	marker.set_meta("model_path", path)
	marker.transform = _placement(curve, distance, lateral)
	stage.add_child(marker)
	visual.name = "Originalmodell"
	marker.add_child(visual)
	return visual


## Maps a forward driving tick onto each pad even if one frame skips its
## sampled centre. The caller supplies one claim map per kart and race; a
## recovery/respawn explicitly passes discontinuous=true. Returns pad indices
## in encounter order so the gameplay controller can apply its existing boost.
static func turbo_crossings(before: float, after: float, lateral_before: float,
		lateral_after: float, lap_length: float, claimed: Dictionary,
		discontinuous: bool = false) -> PackedInt32Array:
	var result := PackedInt32Array()
	if discontinuous or not is_finite(lap_length) or lap_length <= 600.0:
		return result
	if not is_finite(before) or not is_finite(after) or not is_finite(lateral_before) or not is_finite(lateral_after):
		return result
	var travel := after - before
	if before < 0.0 or travel <= 0.0 or travel > MAX_SWEEP_M:
		return result
	var first := floori(before / lap_length)
	for lap in range(first, mini(floori(after / lap_length), 2) + 1):
		for index in TURBO_METRES.size():
			var d := float(lap) * lap_length + float(TURBO_METRES[index])
			if d <= before or d > after:
				continue
			var key := lap * TURBO_METRES.size() + index
			if claimed.has(key):
				continue
			var lateral := lerpf(lateral_before, lateral_after, (d - before) / travel)
			if absf(lateral) <= TURBO_HALF_WIDTH:
				claimed[key] = true
				result.append(index)
	return result
