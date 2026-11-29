extends RefCounted
## Ground and clearance owner for the three Sonnenhafen catalogue pavilions.
## Reads the already emitted SculptedIslandTerrain; it never invents another
## terrain function or changes road, terrain, collision or existing buildings.
const REVISION: String = "20261129-pavilion-grounding1"
const TERRAIN_NODE: NodePath = ^"SculptedIslandTerrain"
const HALF := Vector2(7.0, 6.0)
const SUPPORT_POINTS: Array[Vector2] = [
	Vector2(-5.5, -4.5), Vector2(0.0, -4.5), Vector2(5.5, -4.5),
	Vector2(-5.5, 4.5), Vector2(0.0, 4.5), Vector2(5.5, 4.5),
]


static func prepare(world) -> Dictionary:
	var terrain: MeshInstance3D = world.get_node_or_null(TERRAIN_NODE)
	if terrain == null or terrain.mesh == null:
		return {"error": "Existing Sonnenhafen terrain is required for pavilion footings."}
	var faces: PackedVector3Array = terrain.mesh.get_faces()
	var count: int = roundi(sqrt(float(faces.size()) / 6.0))
	if count < 2 or count * count * 6 != faces.size():
		return {"error": "Existing island terrain no longer uses the surveyed regular triangle grid."}
	var obstacles: Array[Dictionary] = []
	# These are completed existing prop batches, before this pass adds a
	# pavilion. Buildings are composed of the same box/roof/tower resources.
	for key: String in world.groups:
		var group: Dictionary = world.groups[key]
		var kind: String = str(group.kind)
		if kind not in ["box", "roof", "glass_tower"] or bool(group.get("glow", false)):
			continue
		var mesh: Mesh = world._shape(kind)
		var local_bounds: AABB = mesh.get_aabb()
		var transforms: Array = group.transforms
		for index in range(transforms.size()):
			var transform: Transform3D = transforms[index]
			var bounds: AABB = transform * local_bounds
			if bounds.size.x < 1.5 or bounds.size.z < 1.5 or bounds.size.y < 0.6:
				continue
			obstacles.append({"group": key, "index": index, "bounds": bounds})
	return {"faces": faces, "count": count, "bounds": terrain.mesh.get_aabb(),
		"transform": terrain.transform, "inverse": terrain.transform.affine_inverse(),
		"existing_architecture": obstacles}


static func ground_at(context: Dictionary, point: Vector3) -> Variant:
	var inverse: Transform3D = context.inverse
	var local: Vector3 = inverse * point
	var bounds: AABB = context.bounds
	var count: int = int(context.count)
	var x: float = (local.x - bounds.position.x) / bounds.size.x * count
	var z: float = (local.z - bounds.position.z) / bounds.size.z * count
	if x < 0.0 or z < 0.0 or x > count or z > count:
		return null
	var cell_x: int = mini(floori(x), count - 1)
	var cell_z: int = mini(floori(z), count - 1)
	var first: int = (cell_z * count + cell_x) * 6
	var faces: PackedVector3Array = context.faces
	var start := Vector3(local.x, bounds.end.y + 5.0, local.z)
	var end := Vector3(local.x, bounds.position.y - 5.0, local.z)
	for offset: int in [0, 3]:
		var hit: Variant = Geometry3D.segment_intersects_triangle(start, end,
			faces[first + offset], faces[first + offset + 1], faces[first + offset + 2])
		if hit != null:
			var transform: Transform3D = context.transform
			return transform * Vector3(hit)
	return null


static func placement(world, context: Dictionary, origin: Vector3, basis: Basis) -> Dictionary:
	var minimum: float = INF
	var maximum: float = -INF
	var footprint: Array[Vector3] = []
	for x: float in [-HALF.x, 0.0, HALF.x]:
		for z: float in [-HALF.y, 0.0, HALF.y]:
			var corner: Vector3 = origin + basis * Vector3(x, 0.0, z)
			var nearest: Vector2 = world._nearest_horizontal(corner)
			var road_index: int = int(nearest.y)
			if road_index < 0 or road_index >= world._road_distances.size():
				return {"valid": false, "reason": "missing_real_road_sample"}
			var road_d: float = float(world._road_distances[road_index])
			if nearest.x < float(world.road_width_at(road_d)) * 0.5 + 1.0:
				return {"valid": false, "reason": "road_footprint_overlap"}
			footprint.append(corner)
			var sample: Variant = ground_at(context, corner)
			if sample == null:
				return {"valid": false, "reason": "outside_emitted_island"}
			minimum = minf(minimum, Vector3(sample).y)
			maximum = maxf(maximum, Vector3(sample).y)
	var at: Vector3 = origin
	at.y = maxf(at.y, maximum + 1.05)
	var underside: float = at.y - 1.0
	if underside - minimum > 14.0 or maximum - minimum > 6.0:
		return {"valid": false, "reason": "excessive_footing_span"}
	var supports: Array[Dictionary] = []
	for local: Vector2 in SUPPORT_POINTS:
		var top: Vector3 = at + basis * Vector3(local.x, -1.0, local.y)
		var sample: Variant = ground_at(context, top)
		if sample == null:
			return {"valid": false, "reason": "missing_actual_footing_contact"}
		var ground: Vector3 = sample
		var bottom: Vector3 = ground - Vector3.UP * 0.32
		supports.append({"top": top, "ground": ground, "bottom": bottom})
	var local_bounds := AABB(Vector3(-HALF.x - 0.35, minimum - at.y - 0.45, -HALF.y - 0.35),
		Vector3(HALF.x * 2.0 + 0.7, at.y + 8.2 - minimum + 0.45, HALF.y * 2.0 + 0.7))
	var whole: AABB = Transform3D(basis, at) * local_bounds
	for obstacle: Dictionary in context.existing_architecture:
		if whole.intersects(obstacle.bounds):
			return {"valid": false, "reason": "existing_architecture",
				"group": obstacle.group, "instance": obstacle.index}
	return {"valid": true, "revision": REVISION, "at": at, "bounds": whole,
		"ground_min": minimum, "ground_max": maximum, "supports": supports, "footprint": footprint,
		"terrain": str(TERRAIN_NODE), "geometry_source": "actual_emitted_mesh"}


static func build_supports(world, placement_data: Dictionary) -> void:
	var supports: Array = placement_data.supports
	var timber := Color("775b44")
	var stone := Color("a99c83")
	for support: Dictionary in supports:
		var top: Vector3 = support.top
		var bottom: Vector3 = support.bottom
		world._prop("cylinder", (top + bottom) * 0.5,
			Vector3(0.62, top.y - bottom.y, 0.62), timber)
		world._prop("box", Vector3(bottom.x, bottom.y + 0.22, bottom.z),
			Vector3(1.15, 0.60, 1.15), stone)
	# Two longitudinal trestles connect the actual footings to the slab.
	# Short posts do not receive degenerate braces.
	for pair: Vector2i in [Vector2i(0, 1), Vector2i(1, 2), Vector2i(3, 4), Vector2i(4, 5)]:
		var a: Dictionary = supports[pair.x]
		var b: Dictionary = supports[pair.y]
		if minf(Vector3(a.top).y - Vector3(a.bottom).y, Vector3(b.top).y - Vector3(b.bottom).y) < 1.6:
			continue
		world._beam(Vector3(a.bottom) + Vector3.UP * 0.75, Vector3(b.top) - Vector3.UP * 0.2, 0.20, timber)
		world._beam(Vector3(b.bottom) + Vector3.UP * 0.75, Vector3(a.top) - Vector3.UP * 0.2, 0.20, timber)
