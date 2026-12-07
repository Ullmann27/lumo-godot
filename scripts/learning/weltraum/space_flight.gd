extends RefCounted
## All coordinates are display units. Distances in the journal remain astronomical.
const SUN := Vector3(-12, 1, -34)
const CENTERS := [Vector3(-9, 0, -29), Vector3(-16, 0.4, -23), Vector3(0, 0, 0),
	Vector3(9, -1, -12), Vector3(22, 1, -51), Vector3(-43, 2.4, -70),
	Vector3(53, -2, -110), Vector3(-61, 0, -138)]
const RADII := [0.65, 1.1, 1.5, 0.85, 4.6, 3.5, 2.3, 2.2]
const SUN_RADIUS := 3.5
const SUN_ID := 8
enum Mode { ORBIT, FREE, APPROACH }
var mode := Mode.ORBIT
var target := 2
var speed := 0.0
var thrust := false
var braking := false
var yaw := 0.0
var pitch := 0.0
var look_yaw := 0.0
var look_pitch := 0.0
var start := Vector3.ZERO
var start_basis := Basis.IDENTITY
var arrival := Vector3.ZERO
var apex := Vector3.ZERO
var elapsed := 0.0
var duration := 0.0

func center(id: int) -> Vector3:
	return SUN if id == SUN_ID else CENTERS[id]

func radius(id: int) -> float:
	return SUN_RADIUS if id == SUN_ID else RADII[id]

func begin(camera: Camera3D, id: int, orbit_offset: Vector3, reduced: bool) -> void:
	target = id
	thrust = false
	braking = false
	speed = 0.0
	start = camera.position
	start_basis = camera.basis
	arrival = center(id) + orbit_offset
	apex = (start + arrival) * 0.5 + Vector3.UP * minf(15.0, start.distance_to(arrival) * 0.32)
	elapsed = 0.0
	duration = clampf(start.distance_to(arrival) / 21.0, 0.9, 5.5)
	mode = Mode.APPROACH
	if reduced:
		elapsed = duration
		step(camera, 0.0, reduced)

func enter_free(camera: Camera3D) -> void:
	if mode == Mode.FREE:
		return
	var angles := camera.basis.get_euler()
	yaw = angles.y
	pitch = angles.x
	look_yaw = 0.0
	look_pitch = 0.0
	mode = Mode.FREE

func steer(camera: Camera3D, delta: Vector2) -> void:
	enter_free(camera)
	yaw = wrapf(yaw - delta.x * 0.005, -PI, PI)
	pitch = clampf(pitch - delta.y * 0.005, -1.4, 1.4)
	_apply_look(camera)

func look(camera: Camera3D, delta: Vector2) -> void:
	if mode != Mode.FREE:
		return
	look_yaw = clampf(look_yaw - delta.x * 0.005, -1.1, 1.1)
	look_pitch = clampf(look_pitch - delta.y * 0.005, -0.75, 0.75)
	_apply_look(camera)

func center_look(camera: Camera3D) -> void:
	look_yaw = 0.0
	look_pitch = 0.0
	_apply_look(camera)

func heading_basis() -> Basis:
	return Basis.from_euler(Vector3(pitch, yaw, 0.0))

func forward() -> Vector3:
	return -heading_basis().z

func bearing_to(origin: Vector3, destination: Vector3) -> Vector2:
	# Positive yaw means right; positive elevation means up, in ship coordinates.
	# Camera look offsets are deliberately not part of this transform.
	var local := heading_basis().transposed() * (destination - origin)
	if local.is_zero_approx():
		return Vector2.ZERO
	var horizontal := Vector2(local.x, local.z).length()
	var angle := atan2(local.x, -local.z) if horizontal > 0.00001 else 0.0
	return Vector2(angle, atan2(local.y, horizontal))

func _apply_look(camera: Camera3D) -> void:
	camera.basis = heading_basis() * Basis.from_euler(Vector3(look_pitch, look_yaw, 0.0))

func step(camera: Camera3D, dt: float, reduced: bool) -> void:
	if mode == Mode.APPROACH:
		elapsed = minf(elapsed + dt, duration)
		var t := smoothstep(0.0, duration, elapsed)
		var p := start.bezier_interpolate(start.lerp(apex, 0.8), arrival.lerp(apex, 0.8), arrival, t)
		camera.position = _clearance(p)
		var direction := center(target) - camera.position
		if direction.length_squared() > 0.001:
			camera.basis = start_basis.slerp(Basis.looking_at(direction.normalized()), smoothstep(0.0, 0.4, t))
		if elapsed >= duration:
			mode = Mode.ORBIT
	elif mode == Mode.FREE:
		var accelerating := thrust and not braking
		speed = move_toward(speed, (10.0 if reduced else 27.0) if accelerating else 0.0, dt * (11.0 if accelerating else (55.0 if braking else 22.0)))
		camera.position = _clearance((camera.position + forward() * speed * dt).limit_length(210.0))

func _clearance(p: Vector3) -> Vector3:
	for i in range(9):
		var offset := p - center(i)
		var limit := radius(i) * 1.22
		if offset.length_squared() < limit * limit:
			p = center(i) + (offset.normalized() if not offset.is_zero_approx() else Vector3.BACK) * limit
	return p
