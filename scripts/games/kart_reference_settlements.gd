extends RefCounted
## Road-visible coastal buildings, rooted on the actual emitted coast profile.
## Sites use current section bounds and existing kit/plant instance batches.
const ARCHITECTURE = preload("res://scripts/games/kart_reference_architecture.gd")
const META: StringName = &"reference_coastal_settlements"
const REVISION: String = "20261129-visible-coastal-towns1"
const GROUPS: Array[Dictionary] = [
	{"id": "start", "fractions": [0.22, 0.70], "side": 1.0},
	{"id": "double", "fractions": [0.23, 0.52, 0.76], "side": -1.0},
	{"id": "coast", "fractions": [0.18, 0.43, 0.72], "side": -1.0},
	{"id": "harbor", "fractions": [0.24, 0.46, 0.76], "side": -1.0},
	{"id": "stadium", "fractions": [0.22, 0.48, 0.72], "side": -1.0}
]


static func build(world, data: Dictionary, ground: Callable, supports: Callable) -> void:
	var sites: Array[Dictionary] = []
	var omitted: Array[Dictionary] = []
	for group: Dictionary in GROUPS:
		var section: Dictionary = {}
		for candidate: Dictionary in data.sections:
			if str(candidate.id) == str(group.id):
				section = candidate
				break
		if section.is_empty():
			omitted.append({"section": str(group.id), "reason": "missing actual section"})
			continue
		for fraction: float in group.fractions:
			var wanted: float = lerpf(float(section.start), float(section.end), fraction)
			var selected: Dictionary = {}
			for along: float in [0.0, -10.0, 10.0]:
				var d: float = clampf(wanted + along, float(section.start) + 12.0, float(section.end) - 12.0)
				if _reserved(data, d) or not bool(supports.call(d)):
					continue
				for side: float in [float(group.side), -float(group.side)]:
					var proposed: Dictionary = _candidate(world, data, d, side, ground, supports, sites)
					if not proposed.is_empty():
						selected = proposed
						break
				if not selected.is_empty():
					break
			if selected.is_empty():
				omitted.append({"section": str(group.id), "wanted_distance": wanted,
					"reason": "no road-clear supported footprint"})
				continue
			selected.section = str(group.id)
			selected.variant = sites.size() % 3
			_build_site(world, selected, ground)
			sites.append(selected)
	world.set_meta(META, {"revision": REVISION, "sites": sites, "omitted": omitted,
		"source": ARCHITECTURE.SOURCE, "additional_dynamic_lights": 0,
		"placement": "actual section + World.frame + coast surface",
		"physics_changed": false, "status": "RENDER_REVIEW_PENDING", "visual_acceptance": false})


static func _reserved(data: Dictionary, distance: float) -> bool:
	for key: String in ["water_window", "shark_bay"]:
		var zone: Dictionary = data.get(key, {})
		if not zone.is_empty() and distance > float(zone.get("warning_start", zone.start)) - 12.0 and distance < float(zone.end) + 30.0:
			return true
	for tunnel: Dictionary in data.tunnels:
		if distance > float(tunnel.start) - 30.0 and distance < float(tunnel.end) + 30.0:
			return true
	return false


static func _candidate(world, data: Dictionary, d: float, side: float,
		ground: Callable, supports: Callable, prior: Array[Dictionary]) -> Dictionary:
	if side < 0.0 and d < 125.0:
		return {}
	var half: float = world.road_width_at(d) * 0.5
	var lateral: float = side * (half + 18.0)
	var at: Vector3 = world.position_at(d, lateral)
	for site: Dictionary in prior:
		var delta: Vector3 = at - (site.at as Vector3)
		if Vector2(delta.x, delta.z).length() < 25.0:
			return {}
	var forward: Vector3 = world.forward(d)
	forward.y = 0.0
	var upright: Basis = Basis.looking_at(forward.normalized(), Vector3.UP)
	# The original kit front is +Z. Face that facade towards the road.
	var basis: Basis = upright * Basis(Vector3.UP, -side * PI * 0.5)
	var ground_low: float = INF
	var ground_high: float = -INF
	for along: float in [-8.2, 0.0, 8.2]:
		var sample_distance: float = fposmod(d + along, float(data.length))
		if not bool(supports.call(sample_distance)):
			return {}
		for across: float in [-6.2, 0.0, 6.2]:
			var sample: Vector3 = ground.call(sample_distance, lateral + across)
			ground_low = minf(ground_low, sample.y)
			ground_high = maxf(ground_high, sample.y)
	# Exact foundation corners are checked against every existing road sample,
	# including the neighbouring part of a hairpin.
	var footprint: Array[Vector3] = []
	for x: float in [-7.7, 0.0, 7.7]:
		for z: float in [-6.2, 0.0, 6.2]:
			var corner: Vector3 = at + basis * Vector3(x, 0.0, z)
			if world._near_road(corner, 13.5):
				return {}
			footprint.append(corner)
	if ground_high - ground_low > 9.0 or ground_high > world.position_at(d).y + 13.0:
		return {}
	at.y = ground_high + 0.12
	var depth: float = maxf(0.7, at.y - ground_low + 0.40)
	return {"distance": d, "lateral": lateral, "at": at, "basis": basis,
		"foundation_depth": depth, "foundation_size": Vector3(15.4, depth, 12.4),
		"footprint": footprint, "front": at + basis.z * 5.5,
		"ground_min": ground_low, "ground_max": ground_high}


static func _build_site(world, site: Dictionary, ground: Callable) -> void:
	var at: Vector3 = site.at
	var basis: Basis = site.basis
	var depth: float = float(site.foundation_depth)
	world._prop("box", at - Vector3.UP * depth * 0.5, site.foundation_size,
		Color("a79f88"), basis)
	world._prop("box", at - Vector3.UP * 0.08, Vector3(15.7, 0.16, 12.7),
		Color("c5bd9f"), basis)
	ARCHITECTURE.villa(world, at, basis, int(site.variant))
	# A contained front garden sits on the same terrace slab, never on an
	# unrelated ground-height guess or inside a driving shoulder.
	var phase: float = fposmod(float(site.distance) * 0.071, 1.0)
	for x: float in [-5.4, 5.4]:
		var garden: Vector3 = at + basis.x * x + basis.z * 5.65
		world._prop("box", garden + Vector3.UP * 0.12, Vector3(2.4, 0.24, 0.9),
			Color("716852"), basis)
		world.plant_scenery("busch_bluehend", garden + Vector3.UP * 0.24,
			0.65, phase * TAU, Color(0.52, 0.50, 0.51), phase)
	var palm: Vector3 = ground.call(float(site.distance) + 11.0, float(site.lateral))
	if not world._near_road(palm, 14.0):
		world.plant_scenery("palme", palm, 1.04, phase * TAU,
			Color(0.49, 0.51, 0.46), phase)
