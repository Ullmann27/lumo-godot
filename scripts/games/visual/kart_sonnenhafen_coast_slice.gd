extends RefCounted
## Vertical slice "Küstenstraße" of Sonnenhafen (about 470-985 m).
##
## The raised coast road used to look out over an empty plain and an empty
## sea. This slice dresses that stretch in three layers:
##   foreground - tall palms and cypresses whose crowns reach the guard rail,
##                sea stacks beside the viaduct, flowering verges on land;
##   midground  - wooded hill slopes, a terraced hill village with a bell
##                tower and windmill, lavender and vine rows, hay bales;
##   sea side   - limestone stacks with greenery and a sailing regatta.
## Everything is scenery: no collider, no route, checkpoint or physics data.
## Trees use the existing LOD MultiMesh scenery library; small pieces use the
## world's batched primitives; LOW builds the same picture with fewer pieces.

const ARCHITECTURE = preload("res://scripts/games/kart_reference_architecture.gd")
const RELIEF = preload("res://scripts/games/visual/kart_sonnenhafen_coast_relief.gd")
const REGATTA = preload("res://scripts/games/visual/kart_coast_regatta.gd")
const SHAPES = preload("res://scripts/games/kart_world_meshes.gd")
const LIMESTONE = preload("res://assets/shaders/kart_coastal_headland.gdshader")

const META := "sonnenhafen_coast_slice"
## Own batch name: the twelve far headlands keep their separate contract.
const STACK_KIND := "coast_stack"
const FROM_M := 470.0
const TO_M := 985.0
## Nothing of this slice may stand closer to the road centre line.
const ROAD_CLEAR_M := 10.2
const SEA_LEVEL := -2.35
const TREE_HEIGHTS := {"palme": 8.9, "nadelbaum": 11.4, "laubbaum": 10.4, "laubbaum_b": 8.6}
const LAVENDER := Color("9a82d6")
const VINE := Color("6fa04e")
const STRAW := Color("e2c877")


static func build(world) -> void:
	if not RELIEF.active(world):
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261210
	var inland: float = _inland_side(world)
	var stats := {
		"from_m": FROM_M, "to_m": TO_M, "inland_side": inland, "rail_trees": 0,
		"hill_trees": 0, "hill_plants": 0, "villas": 0, "field_rows": 0,
		"sea_stacks": 0, "verge_plants": 0, "boats": 0, "min_road_gap_m": INF,
	}
	var reserved: Array[Dictionary] = []
	_hill_village(world, rng, inland, reserved, stats)
	_fields(world, inland, reserved, stats)
	_rail_trees(world, rng, inland, stats)
	_hill_woods(world, rng, inland, reserved, stats)
	_land_verges(world, rng, stats)
	_sea_stacks(world, rng, -inland, stats)
	if not world._only_geometry:
		stats.boats = REGATTA.install(world, -inland, FROM_M, TO_M)
	world.set_meta(META, stats)


## Sign of the lateral offset that points inland on this stretch.
static func _inland_side(world) -> float:
	var left: Vector3 = world.position_at(700.0, -60.0)
	var right: Vector3 = world.position_at(700.0, 60.0)
	return -1.0 if world._ground_height(left.x, left.z) > world._ground_height(right.x, right.z) else 1.0


static func _ground(world, at: Vector3) -> Vector3:
	return Vector3(at.x, world._ground_height(at.x, at.z), at.z)


static func _clear(world, at: Vector3, radius: float, stats: Dictionary) -> bool:
	var gap: float = world._nearest_horizontal(at).x
	if gap < maxf(radius, ROAD_CLEAR_M):
		return false
	stats.min_road_gap_m = minf(float(stats.min_road_gap_m), gap)
	return true


static func _reserved(reserved: Array[Dictionary], at: Vector3, margin: float) -> bool:
	for site: Dictionary in reserved:
		var centre: Vector3 = site.position
		if Vector2(at.x - centre.x, at.z - centre.z).length() < float(site.radius) + margin:
			return true
	return false


static func _leaf_tint(rng: RandomNumberGenerator) -> Color:
	return Color(
		0.5 + rng.randf_range(-0.05, 0.05), 0.51 + rng.randf_range(-0.05, 0.05),
		0.48 + rng.randf_range(-0.05, 0.04)
	)


## Foreground: tall palms and cypresses beside the viaduct. Their crowns end
## around rail height, so the raised road finally has something close by.
static func _rail_trees(world, rng: RandomNumberGenerator, inland: float, stats: Dictionary) -> void:
	var step: float = 30.0 if world.low_detail else 15.0
	var d: float = FROM_M
	while d <= TO_M:
		var along: float = d + rng.randf_range(-4.0, 4.0)
		var lateral: float = inland * rng.randf_range(11.2, 15.5)
		var road: Vector3 = world.position_at(along, lateral)
		var at: Vector3 = _ground(world, road)
		d += step
		if at.y < 0.15 or not _clear(world, at, 10.8, stats):
			continue
		var species: String = "nadelbaum" if rng.randf() < 0.3 else "palme"
		var reach: float = road.y - at.y + rng.randf_range(1.6, 5.2)
		var scale: float = clampf(reach / float(TREE_HEIGHTS[species]), 0.9, 2.15)
		world.plant_scenery(species, at - Vector3.UP * 0.15, scale, rng.randf() * TAU,
			_leaf_tint(rng), rng.randf())
		stats.rail_trees += 1


## Midground: woods, bushes, meadow patches and boulders on the plain below
## the viaduct and on the hill slopes behind it.
static func _hill_woods(
	world, rng: RandomNumberGenerator, inland: float, reserved: Array[Dictionary],
	stats: Dictionary
) -> void:
	var step_d: float = 19.0 if world.low_detail else 9.5
	var step_l: float = 20.0 if world.low_detail else 10.5
	var d: float = FROM_M - 40.0
	while d <= TO_M + 40.0:
		var lateral: float = 24.0
		while lateral <= 205.0:
			var at: Vector3 = _ground(world, world.position_at(
				d + rng.randf_range(-5.0, 5.0), inland * (lateral + rng.randf_range(-5.5, 5.5))
			))
			var roll: float = rng.randf()
			lateral += step_l
			if at.y < 0.6 or _reserved(reserved, at, 3.0) or not _clear(world, at, 15.0, stats):
				continue
			var hill: bool = at.y > 4.5
			var species: String = ""
			var scale: float = 1.0
			if roll < (0.52 if hill else 0.20):
				var pick: float = rng.randf()
				species = "laubbaum" if pick < 0.42 else ("laubbaum_b" if pick < 0.68 else "nadelbaum")
				scale = rng.randf_range(0.8, 1.35)
				stats.hill_trees += 1
			elif roll < (0.66 if hill else 0.36):
				species = "busch_bluehend" if rng.randf() < 0.55 else "busch"
				scale = rng.randf_range(0.9, 1.7)
			elif roll < (0.86 if hill else 0.82):
				species = "wiese"
				scale = rng.randf_range(0.9, 1.5)
			elif roll < 0.90:
				species = "fels" if hill else "fels_flach"
				scale = rng.randf_range(0.8, 2.1)
			if species.is_empty():
				continue
			var tint: Color = Color(0.5, 0.5, 0.47) if species.begins_with("fels") else _leaf_tint(rng)
			world.plant_scenery(species, at - Vector3.UP * 0.12, scale, rng.randf() * TAU,
				tint, rng.randf())
			stats.hill_plants += 1
		d += step_d


## A fishing village under and beside the viaduct: authored harbour-kit
## houses in three tight rows, so their tiled roofs pass at rail height, with
## a bell tower and the island's windmill on the slope behind.
static func _hill_village(
	world, rng: RandomNumberGenerator, inland: float, reserved: Array[Dictionary],
	stats: Dictionary
) -> void:
	var rows: Array = [[23.5, 0.0], [41.0, 9.5], [59.5, 3.0]]
	var step: float = 38.0 if world.low_detail else 19.0
	var top := Vector3.ZERO
	for row in range(rows.size()):
		var d: float = 668.0 + float(rows[row][1])
		var index: int = 0
		while d <= 842.0:
			var lateral: float = float(rows[row][0]) + rng.randf_range(-1.6, 1.6)
			var at: Vector3 = _ground(world, world.position_at(d, inland * lateral))
			d += step + rng.randf_range(-1.5, 2.5)
			index += 1
			if at.y < 0.45 or not _clear(world, at, 19.5, stats) or _reserved(reserved, at, 8.6):
				continue
			var road: Vector3 = world.position_at(d - step, 0.0)
			var facing := Vector3(road.x - at.x, 0.0, road.z - at.z).normalized()
			facing = facing.rotated(Vector3.UP, rng.randf_range(-0.22, 0.22))
			var basis := Basis(Vector3.UP.cross(facing).normalized(), Vector3.UP, facing)
			# Level the plot: the house stands on the uphill ground, a stone
			# terrace closes the gap on the downhill side.
			var low: float = at.y
			for corner: Vector3 in [Vector3(6.4, 0, 4.8), Vector3(-6.4, 0, 4.8),
					Vector3(6.4, 0, -4.8), Vector3(-6.4, 0, -4.8)]:
				var probe: Vector3 = at + basis * corner
				var height: float = world._ground_height(probe.x, probe.z)
				low = minf(low, height)
				at.y = maxf(at.y, height)
			if at.y - low > 0.35:
				world._prop("box", Vector3(at.x, (at.y + low) * 0.5 - 0.3, at.z),
					Vector3(14.2, at.y - low + 0.6, 11.0), Color("b9ad96"), basis)
			ARCHITECTURE.villa(world, at, basis, row + index)
			reserved.append({"position": at, "radius": 8.4})
			stats.villas += 1
			if at.y > top.y:
				top = at
	if stats.villas == 0:
		return
	# Bell tower above the highest house.
	var tower_road: Vector3 = world.position_at(760.0, 0.0)
	var uphill := Vector3(top.x - tower_road.x, 0.0, top.z - tower_road.z).normalized()
	var tower: Vector3 = _ground(world, top + uphill * 17.0)
	if _clear(world, tower, 40.0, stats) and not _reserved(reserved, tower, 3.0):
		world._prop("box", tower + Vector3.UP * 7.5, Vector3(4.0, 15.0, 4.0), Color("e9dcc2"))
		world._prop("box", tower + Vector3.UP * 15.3, Vector3(4.7, 0.55, 4.7), Color("b9a685"))
		for corner in range(4):
			var angle: float = PI * 0.25 + float(corner) * PI * 0.5
			world._prop("box", tower + Vector3(cos(angle) * 1.7, 17.0, sin(angle) * 1.7),
				Vector3(0.55, 3.0, 0.55), Color("e9dcc2"))
		world._prop("ball", tower + Vector3.UP * 16.9, Vector3.ONE * 0.7, Color("d9b24a"))
		world._prop("cone", tower + Vector3.UP * 20.2, Vector3(3.7, 3.6, 3.7), Color("a8492f"))
		reserved.append({"position": tower, "radius": 5.0})
	var mill: Vector3 = _ground(world, top + uphill * 52.0 + Vector3.UP.cross(uphill) * 26.0)
	if mill.y > 6.0 and _clear(world, mill, 60.0, stats):
		world._windmill(mill)
		reserved.append({"position": mill, "radius": 8.0})


## Materials that need the finished batches: the kit houses share one atlas
## material, the sea stacks the stratified limestone of the far headlands.
static func finish(world) -> void:
	if not world.has_meta(META):
		return
	var stats: Dictionary = world.get_meta(META)
	if int(stats.get("villas", 0)) > 0:
		ARCHITECTURE.finish(world)
	var limestone := ShaderMaterial.new()
	limestone.shader = LIMESTONE
	for child: Node in world.get_children():
		if child is MultiMeshInstance3D and str(child.name).begins_with("Decor_" + STACK_KIND + "_"):
			child.material_override = limestone


## Lavender and vine rows on the lower slopes, with a few hay bales.
static func _fields(world, inland: float, reserved: Array[Dictionary], stats: Dictionary) -> void:
	var plots: Array = [
		{"d": 612.0, "lateral": 62.0, "rows": 7, "length": 46.0, "color": LAVENDER},
		{"d": 925.0, "lateral": 58.0, "rows": 6, "length": 40.0, "color": VINE},
	]
	for plot: Dictionary in plots:
		var rows: int = int(plot.rows) if not world.low_detail else int(plot.rows) / 2 + 1
		var centre: Vector3 = _ground(world, world.position_at(float(plot.d), inland * float(plot.lateral)))
		if centre.y < 0.8:
			continue
		var planted: int = 0
		for row in range(rows):
			var lateral: float = float(plot.lateral) + float(row) * 3.4
			var along: float = -float(plot.length) * 0.5
			while along <= float(plot.length) * 0.5:
				var at: Vector3 = _ground(world, world.position_at(float(plot.d) + along, inland * lateral))
				along += 2.3 if not world.low_detail else 3.4
				if at.y < 0.6 or world._nearest_horizontal(at).x < 40.0:
					continue
				var shade: Color = (plot.color as Color).lightened(0.10 * sin(along * 1.7 + float(row)))
				world._prop("crown", at + Vector3.UP * 0.42, Vector3(0.95, 0.7, 0.95), shade)
				planted += 1
			stats.field_rows += 1
		if planted > 0:
			reserved.append({"position": centre + Vector3.ZERO, "radius": float(plot.length) * 0.62})
	for bale in range(3 if world.low_detail else 7):
		var at: Vector3 = _ground(world, world.position_at(
			668.0 + float(bale) * 9.0, inland * (52.0 + float(bale % 3) * 7.0)
		))
		if at.y < 0.6 or world._nearest_horizontal(at).x < 40.0 or _reserved(reserved, at, 1.0):
			continue
		world._prop("cylinder", at + Vector3.UP * 0.95, Vector3(0.95, 1.5, 0.95), STRAW,
			Basis(Vector3.RIGHT, PI * 0.5).rotated(Vector3.UP, float(bale) * 0.9))


## Where the road touches land again: dense flowering verges on both sides.
static func _land_verges(world, rng: RandomNumberGenerator, stats: Dictionary) -> void:
	var step: float = 6.0 if world.low_detail else 2.8
	var d: float = 836.0
	while d <= TO_M:
		for side in [-1.0, 1.0]:
			var road: Vector3 = world.position_at(d + rng.randf_range(-1.2, 1.2),
				side * rng.randf_range(10.4, 15.0))
			var at: Vector3 = _ground(world, road)
			var roll: float = rng.randf()
			if at.y < 0.2 or absf(road.y - at.y) > 3.2 or not _clear(world, at, 10.3, stats):
				continue
			if world.in_gap(d) or world.ramp_height(d) > 0.02:
				continue
			if roll < 0.5:
				world.plant_scenery("wiese", at, rng.randf_range(0.9, 1.4), rng.randf() * TAU,
					_leaf_tint(rng), rng.randf())
			elif roll < 0.72:
				world.plant_scenery("busch_bluehend", at, rng.randf_range(0.8, 1.3),
					rng.randf() * TAU, _leaf_tint(rng), rng.randf())
			else:
				var bloom: Color = [Color("f0d56a"), Color("e28bb8"), Color("f6f1e2")][rng.randi() % 3]
				for flower in range(4):
					var spot: Vector3 = _ground(world, at + Vector3(
						rng.randf_range(-1.1, 1.1), 0.0, rng.randf_range(-1.1, 1.1)))
					if world._nearest_horizontal(spot).x >= ROAD_CLEAR_M:
						world._prop("flower", spot + Vector3.UP * 0.1,
							Vector3.ONE * rng.randf_range(0.8, 1.3), bloom)
			stats.verge_plants += 1
		d += step


## Limestone stacks in the sea beside the viaduct, crowned with greenery.
## They use the same stratified limestone as the far headlands.
static func _sea_stacks(world, rng: RandomNumberGenerator, sea: float, stats: Dictionary) -> void:
	var sites: Array = [
		[486.0, 27.0], [548.0, 36.0], [606.0, 30.0], [662.0, 44.0], [728.0, 31.0],
		[788.0, 40.0], [846.0, 29.0], [902.0, 42.0], [952.0, 33.0],
	]
	if world.low_detail:
		sites = [sites[0], sites[2], sites[4], sites[6], sites[8]]
	world.meshes[STACK_KIND] = SHAPES.coastal_headland()
	for site: Array in sites:
		var road: Vector3 = world.position_at(float(site[0]), sea * float(site[1]))
		var at := Vector3(road.x, SEA_LEVEL - 1.2, road.z)
		if world._ground_height(at.x, at.z) > -1.6 or not _clear(world, at, 24.0, stats):
			continue
		var top: float = clampf(road.y - SEA_LEVEL + rng.randf_range(-3.0, 4.5), 9.0, 24.0)
		var ahead: Vector3 = world.position_at(float(site[0]) + 4.0, sea * float(site[1])) - road
		var yaw: float = atan2(-ahead.z, ahead.x) + rng.randf_range(-0.5, 0.5)
		var basis := Basis(Vector3.UP, yaw)
		var size := Vector3(rng.randf_range(5.2, 7.0), top / 0.82, rng.randf_range(6.5, 9.0))
		world._prop(STACK_KIND, at, size, Color.WHITE, basis)
		# Greenery on the two outcrops (columns 7 and 11 of the headland mesh).
		for outcrop: Vector3 in [Vector3(-0.08, 0.80, 0.02), Vector3(0.55, 0.66, 0.05)]:
			var crown: Vector3 = at + basis * (outcrop * size)
			world.plant_scenery("busch", crown - Vector3.UP * 0.5, rng.randf_range(1.3, 2.0),
				rng.randf() * TAU, _leaf_tint(rng), rng.randf())
			if rng.randf() < 0.6:
				world.plant_scenery("palme", crown - Vector3.UP * 0.9,
					rng.randf_range(0.5, 0.75), rng.randf() * TAU, _leaf_tint(rng), rng.randf())
		stats.sea_stacks += 1
