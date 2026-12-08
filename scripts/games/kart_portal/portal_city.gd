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
const OCEAN = preload("res://scripts/games/kart_portal/portal_ocean.gd")
const EVENTS = preload("res://scripts/games/kart_portal/portal_events.gd")
const WORLDS = preload("res://scripts/games/kart_portal/portal_worlds.gd")
const OCEAN_ASSETS := "res://assets/kart/signature/kristallflut/"
const JUNGLE_EXIT := "res://assets/kart/production/tracks/jungle_temple/portal_exit.glb"
const JUNGLE_EXIT_LOD := "res://assets/kart/production/tracks/jungle_temple/portal_exit_lod1.glb"
const JUNGLE_TEMPLE := "res://assets/kart/scenery/landmarks/jungle_temple.glb"
const PALM := "res://assets/kart/scenery/models/palme.glb"
const FERN := "res://assets/kart/scenery/models/farnflur.glb"
const BASALT := "res://assets/kart/signature/vulkanexpress/basalt_columns.glb"
## distance, lateral metres, desired crest height, max horizontal span.
const JUNGLE_SET := [
	["AnkunftPalmeLinks", PALM, 626.0, -13.0, 9.0, 7.0],
	["AnkunftPalmeRechts", PALM, 636.0, 12.0, 8.0, 5.0],
	["Tempelterrasse", JUNGLE_TEMPLE, 670.0, 25.0, 18.0, 28.0],
	["SchluchtSaeulen", BASALT, 731.0, -23.0, 15.0, 24.0],
	["WipfelAnDerKurve", PALM, 779.0, 13.0, 10.0, 8.0],
	["LavaBasalt", BASALT, 938.0, 23.0, 17.0, 24.0],
	["WipfelVorDemFluss", PALM, 1050.0, -14.0, 11.0, 9.0],
	["FarnVorDemFluss", FERN, 1131.0, 10.5, 3.0, 4.0],
	["AnkunftFarn", FERN, 618.0, -10.0, 2.3, 3.5],
	["AnkunftFarnRechts", FERN, 648.0, 12.0, 2.9, 6.0],
	["WipfelBeimTempel", PALM, 659.0, -13.0, 13.0, 8.0],
	["TempelFarn", FERN, 688.0, 12.0, 3.0, 6.0],
	["PalmenpaarSchlucht", PALM, 747.0, 14.0, 11.0, 9.0],
	["BasaltFarn", FERN, 952.0, -12.0, 3.0, 6.0],
	["LavaRandpalme", PALM, 984.0, -14.0, 10.0, 9.0],
	["FlussFarnLinks", FERN, 1103.0, -11.0, 3.0, 5.0],
]
const JUNGLE_LOW_COUNT := 8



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
	_add_jungle(stage, curve, low_profile)
	_add_ocean(stage, curve, low_profile)
	var events := EVENTS.new()
	events.build(curve, low_profile)
	stage.add_child(events)
	var worlds := WORLDS.new()
	worlds.build(curve, low_profile)
	stage.add_child(worlds)
	return stage


static func _add_ocean(stage: Node3D, curve: Curve3D, low_profile: bool) -> void:
	var ocean := OCEAN.new()
	ocean.build(func(d: float, lane: float) -> Transform3D: return _placement(curve, d, lane), low_profile)
	stage.add_child(ocean)
	ocean.set_meta("road_metres", 1500.0)
	ocean.set_meta("cull_radius", 950.0)
	var portal := _attach_model(ocean, curve, "Tauchportal", OCEAN_ASSETS + "tunnel_ring.glb", 1200.0)
	if portal != null:
		var bounds := _visual_bounds(portal, Transform3D.IDENTITY)
		# The authoring manifest for the ring does not define an internal width.
		# Keep it above the road, clear of the actual driving corridor.
		if bounds.has_volume():
			portal.position.y = 5.2 - bounds.position.y
	for row in [
		["Korallenbogen", "coral.glb", 1288.0, -13.0, 6.0, 8.0],
		["Korallengarten", "coral.glb", 1346.0, 14.0, 7.0, 9.0],
		["Meeresruine", "ruin_arch.glb", 1432.0, -16.0, 9.0, 13.0],
		["Wrack", "ship.glb", 1594.0, 26.0, 13.0, 28.0],
		["Wrackriff", "coral.glb", 1624.0, -13.0, 7.0, 8.0],
		["LetzteSaeule", "ruin_column.glb", 1710.0, -16.0, 10.0, 13.0],
	]:
		var model := _attach_model(ocean, curve, row[0], OCEAN_ASSETS + str(row[1]), row[2], row[3])
		if model != null:
			_fit_roadside(model, row[4], row[5], absf(float(row[3])))


static func _add_jungle(stage: Node3D, curve: Curve3D, low_profile: bool) -> void:
	var jungle := Node3D.new()
	jungle.name = "Dschungelwelt"
	stage.add_child(jungle)
	jungle.set_meta("road_metres", 900.0)
	jungle.set_meta("cull_radius", 950.0)
	# Soil extends past the widest roadside asset; decorative only, while
	# the 4 km road remains the sole authoritative contact surface.
	stage.add_child(_jungle_bank(curve, -1.0))
	stage.add_child(_jungle_bank(curve, 1.0))
	var exit_arch := _attach_model(jungle, curve, "Tempelausgang",
		JUNGLE_EXIT_LOD if low_profile else JUNGLE_EXIT, 609.0)
	if exit_arch != null:
		exit_arch.scale.x = (ROAD.HALF_WIDTH * 2.0 + 1.0) / PORTAL_CLEAR_WIDTH_M
		exit_arch.get_parent().set_meta("width_m", 15.0)
	var count := JUNGLE_LOW_COUNT if low_profile else JUNGLE_SET.size()
	for index in count:
		var row: Array = JUNGLE_SET[index]
		var d: float = row[2]
		var side: float = row[3]
		var model := _attach_model(jungle, curve, row[0], row[1], d, side)
		if model != null:
			_fit_roadside(model, float(row[4]), float(row[5]), absf(side))


static func _jungle_bank(curve: Curve3D, side: float) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.name = "DschungelBodenLinks" if side < 0.0 else "DschungelBodenRechts"
	piece.set_meta("road_metres", 900.0)
	piece.set_meta("cull_radius", 950.0)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in range(61):
		var d := 598.0 + float(row) * 10.0
		var placement := _placement(curve, d)
		for edge in [ROAD.HALF_WIDTH - 0.08, 46.0]:
			var drop := 0.03 if float(edge) < 10.0 else 0.34
			surface.set_normal(placement.basis.y)
			surface.set_uv(Vector2(float(edge), d) / 5.0)
			surface.add_vertex(placement.origin + placement.basis.x * (side * float(edge)) -
				placement.basis.y * drop)
	for row in range(60):
		var n := row * 2
		for index in ([n, n + 2, n + 1, n + 1, n + 2, n + 3] if side > 0 else
				[n, n + 1, n + 2, n + 1, n + 3, n + 2]):
			surface.add_index(index)
	piece.mesh = surface.commit()
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("34442c")
	material.roughness = 1.0
	piece.material_override = material
	return piece


static func _fit_roadside(model: Node3D, desired_height: float, max_span: float,
		lateral: float) -> void:
	var bounds := _visual_bounds(model, Transform3D.IDENTITY)
	if not bounds.has_volume():
		push_error("[PortalCity] Leeres Dschungelmodell: " + str(model.get_parent().name))
		return
	var safe_width := 2.0 * (lateral - ROAD.HALF_WIDTH - 1.25)
	var span := minf(max_span, safe_width)
	var factor := minf(desired_height / bounds.size.y,
		span / maxf(bounds.size.x, bounds.size.z))
	var center := bounds.get_center()
	model.scale = Vector3.ONE * factor
	model.position = Vector3(-center.x, -bounds.position.y, -center.z) * factor
	model.get_parent().set_meta("width_m", bounds.size.x * factor)


## Bounds from the imported engine meshes (including their local hierarchy).
static func _visual_bounds(node: Node, transform: Transform3D) -> AABB:
	var here := transform
	if node is Node3D:
		here = transform * (node as Node3D).transform
	var result := AABB()
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		result = here * (node as MeshInstance3D).mesh.get_aabb()
	for child in node.get_children():
		var addition := _visual_bounds(child, here)
		if addition.has_volume():
			result = result.merge(addition) if result.has_volume() else addition
	return result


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
	marker.set_meta("road_metres", distance)
	marker.set_meta("road_lateral", lateral)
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
