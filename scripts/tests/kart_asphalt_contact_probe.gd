extends SceneTree
## Normal-asphalt contact on a reference course: the ground height kart_island
## gives a grounded kart (road.height + 0.035, no ramp/gap/alternate route)
## against the actually built Asphalt meshes (vertical ray test). Combined with
## the production wheel bottom at vehicle y = 0 this is the wheel gap above
## the visible road. Headless geometry only; no rendered or device acceptance.
const WORLD = preload("res://scripts/games/kart_world.gd")
const VEHICLE = preload("res://scripts/games/kart_vehicle.gd")
const FLEET = preload("res://scripts/games/kart_fleet.gd")
const GROUND_OFFSET: float = 0.035
const WHEEL_BOTTOM: float = 0.0

var track_id: String = "apex_lagune"
## Vehicle-space tyre contact corners (bounding footprint of the whole fleet).
var footprint: Array[Vector3] = []


func _initialize() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--track="):
			track_id = argument.trim_prefix("--track=")
	call_deferred("_run")


func _asphalt(node: Node, out: Array[Dictionary]) -> void:
	for child in node.get_children():
		var mesh_node := child as MeshInstance3D
		if mesh_node != null and str(mesh_node.name) == "Asphalt" and mesh_node.mesh != null:
			out.append({"node": mesh_node, "tri": mesh_node.mesh.generate_triangle_mesh(),
				"inverse": mesh_node.global_transform.affine_inverse(), "to_world": mesh_node.global_transform})
		_asphalt(child, out)


func _visible_y(decks: Array[Dictionary], at: Vector3) -> float:
	var best: float = NAN
	for deck: Dictionary in decks:
		var inverse: Transform3D = deck.inverse
		var origin: Vector3 = inverse * (at + Vector3.UP * 3.0)
		var direction: Vector3 = (inverse.basis * Vector3.DOWN).normalized()
		var hit: Dictionary = (deck.tri as TriangleMesh).intersect_ray(origin, direction)
		if hit.is_empty():
			continue
		var y: float = ((deck.to_world as Transform3D) * Vector3(hit.position)).y
		# Nearest deck below the probe start (stacked decks at crossings).
		if is_nan(best) or absf(y - at.y) < absf(best - at.y):
			best = y
	return best


func _wheel_footprint() -> Array[Vector3]:
	var min_x: float = INF
	var max_x: float = -INF
	var min_z: float = INF
	var max_z: float = -INF
	for id: String in FLEET.ids():
		var vehicle = VEHICLE.new()
		vehicle.configure("fox", Color("ff8a3d"), id)
		vehicle.set_graphics_quality("high")
		root.add_child(vehicle)
		var inverse: Transform3D = vehicle.global_transform.affine_inverse()
		var stack: Array[Node] = [vehicle]
		while not stack.is_empty():
			var node: Node = stack.pop_back()
			stack.append_array(node.get_children())
			var mesh_node := node as MeshInstance3D
			if mesh_node == null or mesh_node.mesh == null or not str(mesh_node.name).contains("Wheel_") \
					or not str(mesh_node.name).ends_with("_Mesh"):
				continue
			var to_vehicle: Transform3D = inverse * mesh_node.global_transform
			var low: Vector3 = Vector3(0, INF, 0)
			for point in mesh_node.mesh.get_faces():
				var local: Vector3 = to_vehicle * point
				if local.y < low.y:
					low = local
			min_x = minf(min_x, low.x)
			max_x = maxf(max_x, low.x)
			min_z = minf(min_z, low.z)
			max_z = maxf(max_z, low.z)
		vehicle.free()
	return [Vector3(min_x, 0, min_z), Vector3(max_x, 0, min_z), Vector3(min_x, 0, max_z), Vector3(max_x, 0, max_z)]


func _run() -> void:
	footprint = _wheel_footprint()
	print("[AsphaltContact] footprint ", footprint)
	var world = WORLD.new()
	root.add_child(world)
	world.build(false, track_id, true)
	await process_frame
	var decks: Array[Dictionary] = []
	_asphalt(world, decks)
	var gaps: Array[float] = []
	var corner_gaps: Array[float] = []
	var corner_misses: int = 0
	var corner_worst: Array = []
	var misses: int = 0
	var skipped: int = 0
	var worst: Array = []
	var step: float = 10.0
	var d: float = 0.0
	while d < float(world.length):
		for lateral: float in [-3.5, 0.0, 3.5]:
			if world.in_gap(d) or absf(world.ramp_height(d)) > 0.0001 \
					or absf(world.alternate_route_height(d, lateral)) > 0.0001:
				skipped += 1
				continue
			var guess: Vector3 = world.position_at(d, lateral)
			var road: Dictionary = world.sample_road(guess, d)
			var ground: float = float(road.height) + GROUND_OFFSET
			var at: Vector3 = Vector3(guess.x, ground, guess.z)
			var visible: float = _visible_y(decks, at)
			if is_nan(visible):
				misses += 1
				continue
			var gap: float = ground + WHEEL_BOTTOM - visible
			gaps.append(gap)
			worst.append([gap, d, lateral])
			# As kart_island orients a grounded kart: road normal, track heading.
			var normal: Vector3 = (road.basis as Basis).y
			var forward: Vector3 = -(road.basis as Basis).z
			var right: Vector3 = forward.cross(normal).normalized()
			var kart_basis := Basis(right, normal, -normal.cross(right).normalized()).orthonormalized()
			var lowest_corner: float = INF
			for corner: Vector3 in footprint:
				var point: Vector3 = at + kart_basis * corner
				var under: float = _visible_y(decks, point)
				if is_nan(under):
					corner_misses += 1
					continue
				lowest_corner = minf(lowest_corner, point.y - under)
			if lowest_corner < INF:
				corner_gaps.append(lowest_corner)
				corner_worst.append([snappedf(lowest_corner, 0.0001), d, lateral,
					snappedf(rad_to_deg((road.basis as Basis).x.angle_to(Vector3((road.basis as Basis).x.x, 0, (road.basis as Basis).x.z))), 0.1),
					snappedf(world.road_width_at(d), 0.01)])
		d += step
	gaps.sort()
	corner_gaps.sort()
	var c: int = corner_gaps.size()
	corner_worst.sort_custom(func(a, b) -> bool: return a[0] < b[0])
	worst.sort_custom(func(a, b) -> bool: return absf(a[0]) > absf(b[0]))
	var n: int = gaps.size()
	var report: Dictionary = {"track": track_id, "samples": n, "misses": misses, "skipped_ramp_gap_route": skipped,
		"decks": decks.size(),
		"gap_m": {"min": gaps[0] if n > 0 else null, "p05": gaps[int(n * 0.05)] if n > 0 else null,
			"median": gaps[n / 2] if n > 0 else null, "p95": gaps[int(n * 0.95)] if n > 0 else null,
			"max": gaps[n - 1] if n > 0 else null},
		"worst_5": worst.slice(0, 5),
		"lowest_tyre_corner_gap_m": {"samples": c, "misses": corner_misses,
			"min": corner_gaps[0] if c > 0 else null, "p01": corner_gaps[int(c * 0.01)] if c > 0 else null,
			"p05": corner_gaps[int(c * 0.05)] if c > 0 else null, "median": corner_gaps[c / 2] if c > 0 else null,
			"max": corner_gaps[c - 1] if c > 0 else null,
			"lowest_12_gap_d_lateral_bankdeg_width": corner_worst.slice(0, 12)},
		"scope": "headless geometry: grounded kart height vs built Asphalt mesh; no render or device"}
	print("[AsphaltContact] " + JSON.stringify(report))
	world.queue_free()
	quit(0)
