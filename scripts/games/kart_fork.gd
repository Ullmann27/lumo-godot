extends RefCounted
## A second edge between two stations of the existing road. Coordinates on
## either edge share the station, never the wheel position or arc length.
const PIER_LIMIT := 27.8
const CLEARANCE := 0.9
const HALF := 4.2
const TAPER := 57.0
const KEY := &"kart_route"

static func pier_limit(factors: Dictionary) -> float:
	# On the wet deck grip and motor scale the same speed limit. Use
	# their geometric mean to avoid applying a shared upgrade twice.
	var response := float(factors.get("speed",1.0))*float(factors.get("grip",1.0))
	return clampf(PIER_LIMIT*sqrt(maxf(response,0.0)),24,33)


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


static func plan_rival(world, rival, local: float, plan: Dictionary, factors: Dictionary) -> void:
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
		plan.speed = pier_limit(factors) if edge.layer == 0 else 29.0
	elif local < edge.start + TAPER + 6.0:
		plan.lane = -edge.side * 2.2


## Convert travelled metres back into the common station used by the gates.
## The last lookup interval need not have unit length.
static func advance(edge: Dictionary, station: float, metres: float) -> float:
	var arc: PackedFloat32Array = edge.arc
	var x := clampf(station-edge.start,0,edge.end-edge.start)
	var i := mini(floori(x),arc.size()-2)
	var fraction: float = (x-i)/minf(1,edge.end-edge.start-i)
	var target := lerpf(arc[i],arc[i+1],fraction)+metres
	if target>=arc[-1]:
		return edge.end+target-arc[-1]
	var j := maxi(1,arc.bsearch(target))
	var progress := inverse_lerp(arc[j-1],arc[j],target)
	return edge.start+j-1+progress*minf(1,edge.end-edge.start-j+1)


## Homing missiles and bouncing balls cannot track through a solid divider.
## Follow the arc of the deck they entered, then release into the merge.
static func advance_item(world, shot: Dictionary, old_lane: float, metres: float) -> void:
	var d := fposmod(shot.progress,world.length)
	var edge := active(world,d)
	if edge.is_empty() or not separate(edge,d):
		shot.progress += metres
		return
	if not on_branch(world,d,old_lane):
		var bound: float = world.road_width_at(d)*0.5-0.4
		shot.lateral = clampf(shot.lateral,-bound,bound)
		shot.progress += metres
		return
	var next := advance(edge,d,metres)
	var offset_x: float = shot.lateral-aim(world,edge,d)
	if absf(offset_x)>HALF-0.4 and shot.kind=="bouncing":
		shot.lateral_velocity = -signf(offset_x)*absf(shot.lateral_velocity)
	shot.lateral = aim(world,edge,next)+clampf(offset_x,0.4-HALF,HALF-0.4)
	shot.progress += next-d
