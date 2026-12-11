extends RefCounted
## Model units, not astronomical scale. The planet facts keep real distances.
const SMALL_BODIES := preload("res://scripts/learning/weltraum/space_small_bodies.gd")
const SUN := Vector3(-12, 1, -34)
const CENTERS := [Vector3(-9, 0, -29), Vector3(-16, 0.4, -23), Vector3(0, 0, 0),
	Vector3(9, -1, -12), Vector3(22, 1, -51), Vector3(-43, 2.4, -70),
	Vector3(53, -2, -110), Vector3(-61, 0, -138)]
const RADII := [0.65, 1.1, 1.5, 0.85, 4.6, 3.5, 2.3, 2.2]
const SUN_RADIUS := 3.5
const SUN_ID := 8
const MOON_ID := SMALL_BODIES.MOON_ID
const VESTA_ID := SMALL_BODIES.VESTA_ID
const BODY_COUNT := VESTA_ID + 1
const REBASE_DISTANCE := 320.0
const MODEL_SPEEDS := [4.5, 27.0, 92.0]
const CALM_MODEL_SPEEDS := [3.0, 10.0, 34.0]
const ATLAS_SPEEDS := [8.0, 48.0, 144.0]
const CALM_ATLAS_SPEEDS := [5.0, 18.0, 54.0]
enum Mode { ORBIT, FREE, APPROACH }
var mode := Mode.ORBIT
var target := 2
var speed: float:
	get: return velocity.length()
	set(value): velocity = velocity.normalized() * maxf(0.0, value)
var thrust := false
var braking := false
var translation := Vector3.ZERO
var velocity := Vector3.ZERO
var speed_grade := 1
var ship_basis := Basis.IDENTITY
var view_basis := Basis.IDENTITY
var origin := Vector3.ZERO
# Heading telemetry/compatibility; the controller itself never integrates Euler angles.
var yaw: float:
	get: return ship_basis.get_euler().y
	set(value):
		var angles := ship_basis.get_euler()
		angles.y = value
		ship_basis = Basis.from_euler(angles)
var pitch: float:
	get: return ship_basis.get_euler().x
	set(value):
		var angles := ship_basis.get_euler()
		angles.x = value
		ship_basis = Basis.from_euler(angles)
var start := Vector3.ZERO
var start_basis := Basis.IDENTITY
var arrival := Vector3.ZERO
var apex := Vector3.ZERO
var elapsed := 0.0
var duration := 0.0
var contact := -1

func center(id: int) -> Vector3:
	if id >= MOON_ID:
		return SMALL_BODIES.CENTERS[id - MOON_ID] - origin
	return (SUN if id == SUN_ID else CENTERS[id]) - origin

func radius(id: int) -> float:
	if id == MOON_ID:
		return RADII[2] * SMALL_BODIES.EARTH_RADIUS_RATIO
	if id == VESTA_ID:
		return SMALL_BODIES.VESTA_RADIUS
	return SUN_RADIUS if id == SUN_ID else RADII[id]

func speed_limit(reduced: bool, deep_space: bool = false) -> float:
	var choices: Array = (CALM_ATLAS_SPEEDS if reduced else ATLAS_SPEEDS) if deep_space else (CALM_MODEL_SPEEDS if reduced else MODEL_SPEEDS)
	return choices[clampi(speed_grade, 0, 2)]

func stop_motion() -> void:
	thrust = false
	braking = false
	translation = Vector3.ZERO
	velocity = Vector3.ZERO
	contact = -1

func begin(camera: Camera3D, id: int, orbit_offset: Vector3, reduced: bool) -> void:
	target = id
	stop_motion()
	start = camera.position
	start_basis = camera.basis
	arrival = center(id) + orbit_offset
	# Only an explicitly requested assisted route does this work. Steer
	# around the other bodies instead of dropping the child into a collision.
	var lift := minf(16.0, start.distance_to(arrival) * 0.32)
	var middle := (start + arrival) * 0.5
	apex = middle + Vector3.UP * lift
	elapsed = 0.0
	duration = clampf(start.distance_to(arrival) / 22.0, 0.9, 7.5)
	mode = Mode.APPROACH
	if reduced:
		# This is an explicitly selected assisted view, not a free-flight move.
		camera.position = _clearance(arrival)
		_face_target(camera, 1.0)
		mode = Mode.ORBIT
	elif not _route_clear(apex):
		var found := false
		for factor: float in [1.0, 1.7, 2.8]:
			for axis: Vector3 in [Vector3.UP, Vector3.DOWN, Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]:
				var alternate := middle + axis * maxf(lift, 4.0) * factor
				if _route_clear(alternate):
					apex = alternate
					found = true
					break
			if found:
				break
		contact = -1
		if not found:
			enter_free(camera)

func _route_clear(candidate: Vector3) -> bool:
	var previous := start
	for sample in range(1, 49):
		var next := _guided_position(candidate, float(sample) / 48.0)
		_sweep(previous, next)
		if contact >= 0:
			return false
		previous = next
	return true

func _guided_position(candidate: Vector3, factor: float) -> Vector3:
	return start.bezier_interpolate(start.lerp(candidate, 0.8), arrival.lerp(candidate, 0.8), arrival, factor)

func enter_free(camera: Camera3D) -> void:
	if mode == Mode.FREE:
		return
	ship_basis = camera.basis.orthonormalized()
	view_basis = Basis.IDENTITY
	mode = Mode.FREE

func steer(camera: Camera3D, delta: Vector2, roll_radians: float = 0.0) -> void:
	enter_free(camera)
	# Body-local axes permit loops, inversion, and barrel rolls at the poles.
	var step_basis := Basis(Vector3.UP, -delta.x * 0.005) * Basis(Vector3.RIGHT, -delta.y * 0.005) * Basis(Vector3.FORWARD, roll_radians)
	ship_basis = (ship_basis * step_basis).orthonormalized()
	_apply_look(camera)

func look(camera: Camera3D, delta: Vector2) -> void:
	if mode != Mode.FREE:
		return
	view_basis = (view_basis * Basis(Vector3.UP, -delta.x * 0.005) * Basis(Vector3.RIGHT, -delta.y * 0.005)).orthonormalized()
	_apply_look(camera)

func center_look(camera: Camera3D) -> void:
	view_basis = Basis.IDENTITY
	_apply_look(camera)

func heading_basis() -> Basis:
	return ship_basis

func forward() -> Vector3:
	return -ship_basis.z

func centered_view() -> bool:
	return view_basis.z.dot(Vector3.BACK) > 0.998 and view_basis.y.dot(Vector3.UP) > 0.998

func bearing_to(local_origin: Vector3, destination: Vector3) -> Vector2:
	# Positive yaw means right; positive elevation means up, in ship coordinates.
	# Camera look offsets are deliberately not part of this transform.
	var local := ship_basis.transposed() * (destination - local_origin)
	if local.is_zero_approx():
		return Vector2.ZERO
	var horizontal := Vector2(local.x, local.z).length()
	var angle := atan2(local.x, -local.z) if horizontal > 0.00001 else 0.0
	return Vector2(angle, atan2(local.y, horizontal))

func _apply_look(camera: Camera3D) -> void:
	camera.basis = (ship_basis * view_basis).orthonormalized()

func _face_target(camera: Camera3D, factor: float) -> void:
	var direction := (center(target) - camera.position).normalized()
	if direction.is_zero_approx():
		return
	var reference_up := Vector3.BACK if absf(direction.dot(Vector3.UP)) > 0.99 else Vector3.UP
	camera.basis = start_basis.slerp(Basis.looking_at(direction, reference_up), factor)

func step(camera: Camera3D, dt: float, reduced: bool, deep_space: bool = false) -> void:
	if mode == Mode.APPROACH:
		elapsed = minf(elapsed + dt, duration)
		var t := smoothstep(0.0, duration, elapsed)
		var next := _guided_position(apex, t)
		camera.position = _sweep(camera.position, next)
		_face_target(camera, smoothstep(0.0, 0.55, t))
		if contact >= 0:
			# A solid body intercepted the assisted track. Give control back
			# instead of teleporting through it or getting stuck on the route.
			enter_free(camera)
		elif elapsed >= duration:
			mode = Mode.ORBIT
	elif mode == Mode.FREE:
		var input := translation + (Vector3.FORWARD if thrust else Vector3.ZERO)
		var accelerating := not input.is_zero_approx() and not braking
		var limit := speed_limit(reduced, deep_space)
		var wanted := (ship_basis * input.limit_length()) * limit if accelerating else Vector3.ZERO
		var rate := maxf(11.0, limit * 0.62) if accelerating else (maxf(55.0, limit * 4.0) if braking else maxf(22.0, limit * 2.4))
		# A command follows the airframe, not the free-look camera. Velocity
		# changes at a bounded rate, even when the child reverses at full speed.
		velocity = velocity.move_toward(wanted, rate * dt)
		var next := camera.position + velocity * dt
		contact = -1
		camera.position = next if deep_space else _sweep(camera.position, next)
		if contact >= 0:
			velocity = Vector3.ZERO

func rebase(camera: Camera3D) -> Vector3:
	# No clipping sphere or forced handover: preserve model coordinates while
	# keeping a local render frame near the current ship position.
	if mode != Mode.FREE or camera.position.length_squared() <= REBASE_DISTANCE * REBASE_DISTANCE:
		return Vector3.ZERO
	var shift := camera.position
	origin += shift
	camera.position -= shift
	return shift

func _clearance_radius(id: int) -> float:
	return radius(id) + maxf(0.025, radius(id) * 0.04)

func _clearance(p: Vector3) -> Vector3:
	for i in BODY_COUNT:
		var offset := p - center(i)
		var limit := _clearance_radius(i)
		if offset.length_squared() < limit * limit:
			p = center(i) + (offset.normalized() if not offset.is_zero_approx() else Vector3.BACK) * limit
	return p

func _sweep(from: Vector3, to: Vector3) -> Vector3:
	contact = -1
	var safe := _clearance(from)
	var step_vector := to - from
	var length_squared := step_vector.length_squared()
	if length_squared < 0.00000001:
		return _clearance(safe + step_vector)
	var first := 1.0
	for i in BODY_COUNT:
		var offset := safe - center(i)
		var limit := _clearance_radius(i)
		var half_b := offset.dot(step_vector)
		if half_b >= 0.0:
			continue
		var c := maxf(0.0, offset.dot(offset) - limit * limit)
		var discriminant := half_b * half_b - length_squared * c
		if discriminant < 0.0:
			continue
		var hit := (-half_b - sqrt(discriminant)) / length_squared
		if hit >= 0.0 and hit <= first:
			first = hit
			contact = i
	return safe + step_vector * maxf(0.0, first - (0.0001 / sqrt(length_squared) if contact >= 0 else 0.0))
