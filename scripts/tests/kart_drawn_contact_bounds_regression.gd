extends SceneTree
## Drawn tyre contact on Apex-Lagune and Tiefenrausch against the actually
## built Asphalt meshes (vertical ray per tyre). Karts stand where kart_island
## puts a grounded kart (road.height + 0.035, road normal, track heading).
## Three states per sample and kart:
##   raw      drawn kart at the race height (before ef8a1705: floating view)
##   fixed    raw lowered by the constant 0.035 m of ef8a1705
##   settled  LumoRaceKart.settle_on_deck, as kart_island now calls it
## Bounds: on even asphalt the settled tyres touch (within CONTACT, no
## floating), and the settled kart never reaches deeper into the deck than the
## raw kart, at any sample and in the maximum (within DEEPER), and nowhere
## deeper than DEEPER at all. Every 2.5 m, three lanes, the fleet karts with
## the smallest/largest wheelbase and track. Headless geometry; the rendered
## view is kart_wheel_contact_capture.gd. Race physics are not touched.
const WORLD = preload("res://scripts/games/kart_world.gd")
const VEHICLE = preload("res://scripts/games/kart_vehicle.gd")
const FLEET = preload("res://scripts/games/kart_fleet.gd")
const ENV = preload("res://scripts/games/kart_reference_environment.gd")
const RACE_DROP: float = 0.035
const STEP: float = 2.5
const EVEN: float = 0.001
const CONTACT: float = 0.002
## settle_on_deck measures each tyre on its centre line; across the 20 cm
## tyre width a twisting deck leaves up to about 2.6 mm (Apex 925 m).
const DEEPER: float = 0.003

var failures: Array[String] = []
var checks: int = 0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)


func _asphalt(node: Node, out: Array[Dictionary]) -> void:
	for child in node.get_children():
		var mesh_node := child as MeshInstance3D
		if mesh_node != null and str(mesh_node.name) == "Asphalt" and mesh_node.mesh != null:
			out.append({"tri": mesh_node.mesh.generate_triangle_mesh(),
				"inverse": mesh_node.global_transform.affine_inverse(), "to_world": mesh_node.global_transform})
		_asphalt(child, out)


func _deck_y(decks: Array[Dictionary], at: Vector3) -> float:
	var best: float = NAN
	for deck: Dictionary in decks:
		var inverse: Transform3D = deck.inverse
		var origin: Vector3 = inverse * (at + Vector3.UP * 3.0)
		var direction: Vector3 = (inverse.basis * Vector3.DOWN).normalized()
		var hit: Dictionary = (deck.tri as TriangleMesh).intersect_ray(origin, direction)
		if hit.is_empty():
			continue
		var y: float = ((deck.to_world as Transform3D) * Vector3(hit.position)).y
		if is_nan(best) or absf(y - at.y) < absf(best - at.y):
			best = y
	return best


## Lowest vertex of every visible production tyre mesh, vehicle space.
func _tyre_points(vehicle: Node3D) -> PackedVector3Array:
	var points := PackedVector3Array()
	var inverse: Transform3D = vehicle.global_transform.affine_inverse()
	var stack: Array[Node] = [vehicle]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		stack.append_array(node.get_children())
		var mesh_node := node as MeshInstance3D
		if mesh_node == null or mesh_node.mesh == null or not mesh_node.is_visible_in_tree():
			continue
		if not str(mesh_node.name).contains("Wheel_") or not str(mesh_node.name).ends_with("_Mesh"):
			continue
		var to_vehicle: Transform3D = inverse * mesh_node.global_transform
		var low := Vector3(0, INF, 0)
		for point in mesh_node.mesh.get_faces():
			var local: Vector3 = to_vehicle * point
			if local.y < low.y:
				low = local
		points.append(low)
	return points


## Plain asphalt under the whole kart: no gap, ramp or raised lane within
## 1.5 m along and 1.2 m across (their decks are not Asphalt meshes).
func _plain(world, d: float, lateral: float) -> bool:
	for along: float in [-1.5, 0.0, 1.5]:
		var at: float = d + along
		if world.in_gap(at) or absf(world.ramp_height(at)) > 0.0001:
			return false
		for side: float in [-1.2, 0.0, 1.2]:
			if absf(world.alternate_route_height(at, lateral + side)) > 0.0001:
				return false
	return true


func _karts() -> Array[String]:
	var shapes: Dictionary = {}
	for id: String in FLEET.ids():
		var vehicle = VEHICLE.new()
		vehicle.configure("fox", Color("ff8a3d"), id)
		vehicle.set_graphics_quality("high")
		root.add_child(vehicle)
		var corners: PackedVector3Array = vehicle.contact_corners
		_check(corners.size() == 4, id + ": four tyre contact corners")
		var xs: Array[float] = []
		var zs: Array[float] = []
		for corner in corners:
			xs.append(corner.x)
			zs.append(corner.z)
		shapes[id] = Vector2(xs.max() - xs.min(), zs.max() - zs.min()) if corners.size() == 4 else Vector2.ZERO
		vehicle.free()
	var picked: Array[String] = []
	for axis in [0, 1]:
		var ids: Array = shapes.keys()
		ids.sort_custom(func(a, b) -> bool: return shapes[a][axis] < shapes[b][axis])
		for id: String in [ids[0], ids[ids.size() - 1]]:
			if not picked.has(id):
				picked.append(id)
	return picked


func _run() -> void:
	_check(WORLD.REFERENCE_DECK_COLUMNS == ENV.DECK_COLUMNS, "contact model uses the drawn deck columns")
	_check(is_equal_approx(WORLD.REFERENCE_DECK_STEP, 2.0), "contact model uses the drawn 2 m deck rows")
	var karts: Array[String] = _karts()
	var reports: Array[Dictionary] = []
	for track: String in ["apex_lagune", "tiefenrausch"]:
		reports.append(await _track(track, karts))
	var report: Dictionary = {"engine": Engine.get_version_info().string, "checks": checks,
		"karts": karts, "tracks": reports, "failures": failures.slice(0, 12),
		"scope": "headless geometry vs built Asphalt meshes; no render, FPS or device"}
	print("[DrawnContactBounds] " + JSON.stringify(report))
	print("[DrawnContactBounds] PASS" if failures.is_empty() else "[DrawnContactBounds] FAIL")
	quit(0 if failures.is_empty() else 1)


func _track(track: String, karts: Array[String]) -> Dictionary:
	var world = WORLD.new()
	root.add_child(world)
	world.build(false, track, true)
	await process_frame
	var decks: Array[Dictionary] = []
	_asphalt(world, decks)
	_check(not decks.is_empty(), track + ": drawn deck found")
	var stats: Dictionary = {"samples": 0, "even": 0, "worst_raw": INF, "worst_fixed": INF, "worst_settled": INF,
		"max_even_float_settled": 0.0, "max_even_float_raw": 0.0, "crest_float_max": 0.0, "lift_max": 0.0}
	var worst: Array = []
	var even_off: Array = []
	var settle_usec: int = 0
	var settle_calls: int = 0
	for id: String in karts:
		var vehicle = VEHICLE.new()
		vehicle.configure("fox", Color("ff8a3d"), id)
		vehicle.set_graphics_quality("high")
		world.add_child(vehicle)
		await process_frame
		var tyres: PackedVector3Array = _tyre_points(vehicle)
		_check(tyres.size() >= 4, track + "/" + id + ": tyre meshes found")
		var d: float = 0.0
		while d < float(world.length):
			for lateral: float in [-3.5, 0.0, 3.5]:
				if not _plain(world, d, lateral):
					continue
				var guess: Vector3 = world.position_at(d, lateral)
				var road: Dictionary = world.sample_road(guess, d)
				var basis: Basis = road.basis
				var at := Vector3(guess.x, float(road.height) + RACE_DROP, guess.z)
				var normal: Vector3 = basis.y
				var right: Vector3 = (-basis.z).cross(normal).normalized()
				vehicle.global_transform = Transform3D(
					Basis(right, normal, -normal.cross(right).normalized()).orthonormalized(), at)
				var started: int = Time.get_ticks_usec()
				vehicle.settle_on_deck(world, float(road.distance), RACE_DROP)
				settle_usec += Time.get_ticks_usec() - started
				settle_calls += 1
				var drop: float = vehicle.road_contact_drop
				var raw: float = INF
				var settled: float = INF
				var missed: bool = false
				for tyre: Vector3 in tyres:
					# The drop moves along the kart's up axis, on a banked road
					# also sideways: each state gets its own deck sample.
					var point: Vector3 = vehicle.global_transform * tyre
					var lowered: Vector3 = vehicle.global_transform * (tyre - Vector3(0, drop, 0))
					var deck: float = _deck_y(decks, point)
					var deck_lowered: float = _deck_y(decks, lowered)
					if is_nan(deck) or is_nan(deck_lowered):
						missed = true
						break
					raw = minf(raw, point.y - deck)
					settled = minf(settled, lowered.y - deck_lowered)
				if missed:
					continue
				var fixed: float = raw - RACE_DROP
				stats.samples += 1
				stats.worst_raw = minf(stats.worst_raw, raw)
				stats.worst_fixed = minf(stats.worst_fixed, fixed)
				stats.worst_settled = minf(stats.worst_settled, settled)
				stats.lift_max = maxf(stats.lift_max, -drop)
				_check(settled >= minf(raw, 0.0) - DEEPER,
					"%s/%s d=%.1f lat=%.1f settled %.4f deeper than raw %.4f" % [track, id, d, lateral, settled, raw])
				if absf(raw - RACE_DROP) <= EVEN:
					stats.even += 1
					stats.max_even_float_settled = maxf(stats.max_even_float_settled, absf(settled))
					stats.max_even_float_raw = maxf(stats.max_even_float_raw, raw)
					_check(absf(settled) <= CONTACT,
						"%s/%s d=%.1f lat=%.1f even asphalt settled %.4f" % [track, id, d, lateral, settled])
					if absf(settled) > CONTACT:
						even_off.append([snappedf(settled, 0.0001), snappedf(drop, 0.0001), d, lateral, id])
				elif raw > RACE_DROP:
					stats.crest_float_max = maxf(stats.crest_float_max, settled)
				worst.append([snappedf(raw, 0.0001), snappedf(fixed, 0.0001), snappedf(settled, 0.0001),
					snappedf(drop, 0.0001), d, lateral, id])
			d += STEP
		vehicle.free()
	worst.sort_custom(func(a, b) -> bool: return a[0] < b[0])
	_check(stats.even > 100, track + ": enough even asphalt samples")
	_check(stats.worst_settled >= minf(stats.worst_raw, 0.0) - DEEPER, track + ": maximum penetration not worse than raw")
	_check(stats.worst_settled >= -DEEPER, track + ": no settled tyre deeper than the contact tolerance")
	_check(stats.max_even_float_settled <= CONTACT, track + ": settled tyres touch even asphalt")
	world.queue_free()
	await process_frame
	return {"track": track, "decks": decks.size(), "stats": stats,
		"settle_usec_mean": float(settle_usec) / maxf(1.0, float(settle_calls)),
		"lowest_8_raw_fixed_settled_drop_d_lateral_kart": worst.slice(0, 8),
		"even_off_settled_drop_d_lateral_kart": even_off.slice(0, 16), "even_off_count": even_off.size()}
