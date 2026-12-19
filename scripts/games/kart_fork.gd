extends RefCounted
## A second edge between two stations of the existing road. Coordinates on
## either edge share the station, never the wheel position or arc length.
const CLEARANCE := 0.9
const HALF := 4.2
const TAPER := 57.0
const KEY := &"kart_route"

static func create(world, data: Dictionary) -> void:
	var mine: bool = data.id == "tiefenrausch"
	var lip: float = data.precision_jump.take_off
	var edge := {
		"id": "service" if mine else "pier", "side": -1.0 if mine else 1.0,
		"start": 154.0 if mine else lip - 107.0,
		"end": float(data.segment_ends[3]) + 236.0 if mine else lip + 162.0,
		"layer": -1 if mine else 0
	}
	world.set_meta(KEY, edge)
	var arc := PackedFloat32Array([0.0])
	var last := point(world, edge, edge.start)
	for i in range(1, ceili(edge.end - edge.start) + 1):
		var next := point(world, edge, minf(edge.end, edge.start + i))
		arc.append(arc[-1] + next.distance_to(last))
		last = next
	edge.arc = arc
	edge.length = arc[-1]


static func point(world, edge: Dictionary, d: float) -> Vector3:
	return world.position_at(d, aim(world, edge, d)) + Vector3.UP * drop(edge, d)


static func offset(edge: Dictionary, d: float) -> float:
	var margin: float = minf(d - edge.start, edge.end - d)
	var spread := smoothstep(0.0, TAPER, margin)
	var wave := sin((d - edge.start) * 0.041) * 3.2
	return spread * (HALF * 2.0 + smoothstep(TAPER, TAPER + 27.0, margin) * (5.0 + wave))


static func drop(edge: Dictionary, d: float) -> float:
	var margin: float = minf(d - edge.start, edge.end - d)
	return edge.layer * 4.0 * smoothstep(TAPER, TAPER + 60.0, margin)


static func aim(world, edge: Dictionary, d: float) -> float:
	return edge.side * (world.road_width_at(d) * 0.5 - HALF + offset(edge, d))


static func active(world, d: float) -> Dictionary:
	if not is_instance_valid(world) or not world.has_meta(KEY):
		return {}
	var edge: Dictionary = world.get_meta(KEY)
	return edge if d > edge.start and d < edge.end else {}


static func separate(edge: Dictionary, d: float) -> bool:
	return d >= edge.start + TAPER and d <= edge.end - TAPER


static func outside(world, d: float, lane: float) -> bool:
	var edge := active(world, d)
	if edge.is_empty():
		return false
	var x: float = lane * edge.side - world.road_width_at(d) * 0.5
	return x >= -CLEARANCE and x <= offset(edge, d) + 0.1


static func on_branch(world, d: float, lane: float) -> bool:
	var edge := active(world, d)
	return not edge.is_empty() and separate(edge, d) and lane * edge.side > world.road_width_at(d) * 0.5


static func floor_offset(world, d: float, lane: float) -> float:
	return drop(active(world, d), d) if on_branch(world, d, lane) else 0.0


## A splitter remembers the side at entry even if a single step crossed the
## entire separator. It opens at both tapers for reversing and free training.
static func constrain(world, start: Dictionary, road: Dictionary, radius: float) -> Dictionary:
	var d: float = road.distance
	var edge := active(world, d)
	if edge.is_empty():
		return {}
	var sign_x: float = edge.side
	var half: float = world.road_width_at(d) * 0.5
	var x: float = road.lateral * sign_x
	var outer := half + offset(edge, d)
	var low := -INF
	var high := outer - radius
	if separate(edge, d):
		var last: float = start.lateral * sign_x
		if last > world.road_width_at(start.distance) * 0.5:
			low = outer - 2.0 * HALF + radius
		else:
			high = half - radius
	var shift := clampf(x, low, high) - x
	if is_zero_approx(shift):
		return {}
	var side: Vector3 = road.basis.x * sign_x
	return {"shift": side * shift, "normal": side * signf(shift)}


static func plan_rival(world, rival, local: float, plan: Dictionary) -> void:
	if not world.has_meta(KEY):
		return
	var edge: Dictionary = world.get_meta(KEY)
	if local < edge.start - 42.0 or local > edge.end:
		return
	var branch: bool = rival.animal in ["otter", "turtle"]
	if separate(edge, local):
		branch = on_branch(world, local, float(world.sample_road(rival.position, local).lateral))
	if branch:
		plan.look_ahead = 13.0
		plan.lane = aim(world, edge, minf(edge.end, local + 13.0))
		plan.kicker = {}
		plan.speed = 31.0 if edge.layer == 0 else 29.0
	elif local < edge.start + TAPER + 6.0:
		plan.lane = -edge.side * 2.2
