extends RefCounted
## Deterministic projectile model of the Sonnenhafen precision jump.
##
## It mirrors exactly what kart_island._move_vertically does at the lip:
## - horizontal speed stays the kart speed (no hidden boost or brake in the air),
## - vertical take-off speed = speed * sin(ramp angle) + lift_bonus, capped by
##   max_lift (the precision ramp uses lift_bonus 0 and an uncapped max_lift),
## - launch height = ramp height above the road, gravity = flight_gravity,
## - the landing road rises by landing_slope metres per metre.
## The speed hint uses the same numbers, so advice and flight never disagree.
## Nothing here changes the kart: too slow undershoots, too fast overshoots.
## Lengths in metres, speeds in m/s, gravity in m/s^2.

const STATUS_SLOW: String = "langsam"
const STATUS_GOOD: String = "passend"
const STATUS_FAST: String = "schnell"
const LANDING_SHORT: String = "zu_kurz"
const LANDING_ZONE: String = "ziel"
const LANDING_LONG: String = "zu_weit"
const LANDING_SIDE: String = "seitlich"
const STATUS_SIDE: String = "ausrichten"


static func launch_vertical(speed: float, kicker: Dictionary) -> float:
	var lift: float = speed * sin(float(kicker.angle)) + float(kicker.get("lift_bonus", 0.0))
	return minf(lift, float(kicker.get("max_lift", INF)))


## Time until the kart meets the (sloped) landing road again.
static func flight_time(speed: float, kicker: Dictionary) -> float:
	var gravity: float = float(kicker.flight_gravity)
	var height: float = float(kicker.height)
	if speed <= 0.0 or gravity <= 0.0 or height < 0.0:
		return 0.0
	# height + v0 t - g t^2 / 2 = slope * speed * t
	var b: float = launch_vertical(speed, kicker) - float(kicker.get("landing_slope", 0.0)) * speed
	return (b + sqrt(b * b + 2.0 * gravity * height)) / gravity


static func landing_distance(speed: float, kicker: Dictionary) -> float:
	return maxf(0.0, speed) * flight_time(speed, kicker)


## Height above the take-off road at a horizontal distance, for the arc stars.
static func height_at(speed: float, kicker: Dictionary, along: float) -> float:
	if speed <= 0.0:
		return float(kicker.height)
	var t: float = along / speed
	return (
		float(kicker.height)
		+ launch_vertical(speed, kicker) * t
		- 0.5 * float(kicker.flight_gravity) * t * t
	)


## Inverse by bisection: landing distance grows monotonically with speed.
static func speed_for_distance(distance: float, kicker: Dictionary) -> float:
	if distance <= 0.0:
		return 0.0
	var low: float = 0.0
	var high: float = 40.0
	# A route-specific high-speed section must not silently inherit the former
	# 80 m/s display ceiling. Grow a physical bracket, then solve within it.
	while landing_distance(high, kicker) < distance and high < 4096.0:
		high *= 2.0
	if landing_distance(high, kicker) < distance:
		return INF
	for _i in range(60):
		var middle: float = (low + high) * 0.5
		if landing_distance(middle, kicker) < distance:
			low = middle
		else:
			high = middle
	return (low + high) * 0.5


static func classify_landing(flown: float, kicker: Dictionary) -> String:
	if flown < float(kicker.landing_min):
		return LANDING_SHORT
	if flown > float(kicker.landing_max):
		return LANDING_LONG
	return LANDING_ZONE


static func prediction(speed: float, kicker: Dictionary) -> Dictionary:
	var projected: float = landing_distance(speed, kicker)
	var status: String = STATUS_GOOD
	if projected < float(kicker.landing_min):
		status = STATUS_SLOW
	elif projected > float(kicker.landing_max):
		status = STATUS_FAST
	return {
		"status": status,
		"predicted_distance": projected,
		"min_speed": speed_for_distance(float(kicker.landing_min), kicker),
		"max_speed": speed_for_distance(float(kicker.landing_max), kicker),
	}


## Child-facing hint: text and colour (red = too slow, green = fits, orange = too fast).
static func hint(status: String) -> Dictionary:
	match status:
		STATUS_SIDE:
			return {"text": "Ziel anpeilen!", "color": Color("ffbd54")}
		STATUS_SLOW:
			return {"text": "Gib Gas!", "color": Color("ff4d4d")}
		STATUS_FAST:
			return {"text": "Etwas bremsen!", "color": Color("ffa126")}
	return {"text": "Tempo passt!", "color": Color("45e07a")}


## Authoritative launch vector for spatial precision ramps. The planar velocity
## is the kart's actual movement, not its display speed or its mesh orientation.
## A sideways approach therefore has less useful forward lift and misses the
## target sideways. Existing Sonnenhafen ramps retain their original model.
static func spatial_launch_velocity(planar_velocity: Vector3, ramp_basis: Basis, kicker: Dictionary) -> Vector3:
	var ramp_forward: Vector3 = -ramp_basis.z
	var horizontal_forward := Vector3(ramp_forward.x, 0.0, ramp_forward.z)
	if horizontal_forward.length_squared() < 0.000001:
		return Vector3.ZERO
	horizontal_forward = horizontal_forward.normalized()
	var horizontal := Vector3(planar_velocity.x, 0.0, planar_velocity.z)
	var along: float = maxf(0.0, horizontal.dot(horizontal_forward))
	var grade: float = ramp_forward.y / maxf(0.001, Vector2(ramp_forward.x, ramp_forward.z).length())
	return horizontal + Vector3.UP * (launch_vertical(along, kicker) + along * grade)


## Exact constant-gravity trajectory, also used by the spatial flight controller.
static func spatial_position(origin: Vector3, velocity: Vector3, gravity: float, seconds: float) -> Vector3:
	return origin + velocity * seconds + Vector3.DOWN * (0.5 * gravity * seconds * seconds)


## First descending intersection with the actual landing plane. The rectangle
## describes usable kart-centre clearance, after subtracting the vehicle radius.
## All vectors are in the same race-local coordinate space.
static func spatial_prediction(
	origin: Vector3, velocity: Vector3, gravity: float,
	landing: Transform3D, half_width: float, half_length: float,
	kart_radius: float = 0.85
) -> Dictionary:
	var normal: Vector3 = landing.basis.y.normalized()
	var result: Dictionary = {"reachable": false, "status": STATUS_SLOW,
		"classification": LANDING_SHORT, "time": 0.0, "position": origin,
		"lateral": 0.0, "longitudinal": 0.0, "velocity": velocity}
	if not origin.is_finite() or not velocity.is_finite() or not is_finite(gravity) or gravity <= 0.0:
		return result
	var a: float = -0.5 * gravity * normal.y
	var b: float = normal.dot(velocity)
	var c: float = normal.dot(origin - landing.origin)
	var time: float = -1.0
	if absf(a) < 0.000001:
		if b < -0.000001:
			time = -c / b
	else:
		var discriminant: float = b * b - 4.0 * a * c
		if discriminant >= 0.0:
			var root: float = sqrt(discriminant)
			for candidate: float in [(-b - root) / (2.0 * a), (-b + root) / (2.0 * a)]:
				if candidate > 0.00001 and b + 2.0 * a * candidate < 0.0:
					if time < 0.0 or candidate < time:
						time = candidate
	if time < 0.0 or not is_finite(time):
		return result
	var at: Vector3 = spatial_position(origin, velocity, gravity, time)
	var offset: Vector3 = landing.basis.inverse() * (at - landing.origin)
	var lateral_limit: float = maxf(0.0, half_width - kart_radius)
	var length_limit: float = maxf(0.0, half_length - kart_radius)
	var classification: String = LANDING_ZONE
	var status: String = STATUS_GOOD
	# -Z is forward in the landing frame. This handles tilted portals as well
	# as flat landings; no XZ-only distance or fixed launch-speed clamp is used.
	if -offset.z < -length_limit:
		classification = LANDING_SHORT
		status = STATUS_SLOW
	elif -offset.z > length_limit:
		classification = LANDING_LONG
		status = STATUS_FAST
	elif absf(offset.x) > lateral_limit:
		classification = LANDING_SIDE
		status = STATUS_SIDE
	result.merge({"reachable": classification == LANDING_ZONE, "status": status,
		"classification": classification, "time": time, "position": at,
		"lateral": offset.x, "longitudinal": -offset.z,
		"velocity": velocity + Vector3.DOWN * gravity * time}, true)
	return result
