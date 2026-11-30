extends RefCounted
## Bounded secondary motion for the original skinned tail.
## The seat adapter is the sole writer of its corrected tail bones. This model
## supplies angular offsets only; it never moves the pelvis, kart or physics.
const ANGULAR_LIMIT := Vector2(0.12, 0.07)
const RESPONSE_FREQUENCY := 10.0
const MAX_SAMPLE_DELTA := 0.10
var angles := Vector2.ZERO
var angular_velocity := Vector2.ZERO
var _previous_speed := 0.0
var _has_speed_sample := false


func reset() -> void:
	angles = Vector2.ZERO
	angular_velocity = Vector2.ZERO
	_previous_speed = 0.0
	_has_speed_sample = false


func advance(
	delta: float, speed: float, steering: float, drifting: bool, boosting: bool,
	airborne: bool, landing: float, hit: float, reduced_motion: bool
) -> Vector2:
	if reduced_motion:
		reset()
		return angles
	if not is_finite(delta) or delta <= 0.0:
		return angles
	var step: float = minf(delta, MAX_SAMPLE_DELTA)
	var safe_speed: float = speed if is_finite(speed) else _previous_speed
	var acceleration := 0.0
	if _has_speed_sample and delta <= MAX_SAMPLE_DELTA:
		acceleration = clampf((safe_speed - _previous_speed) / step, -20.0, 20.0)
	_previous_speed = safe_speed
	_has_speed_sample = true
	var safe_steer: float = clampf(steering, -1.0, 1.0) if is_finite(steering) else 0.0
	var safe_landing: float = clampf(landing, 0.0, 1.0) if is_finite(landing) else 0.0
	var safe_hit: float = clampf(hit, 0.0, 1.0) if is_finite(hit) else 0.0
	var target := Vector2(
		-safe_steer * (0.105 if drifting else 0.070) + safe_hit * 0.025,
		-acceleration * 0.0015 - (0.025 if boosting else 0.0)
		+ (0.025 if airborne else 0.0) + safe_landing * 0.045 - safe_hit * 0.020
	)
	target = target.clamp(-ANGULAR_LIMIT, ANGULAR_LIMIT)
	# Closed-form critically damped response: 30/60/120 Hz produce the same
	# response to a held input, with no unstable Euler spring after a frame hitch.
	var error: Vector2 = angles - target
	var velocity_term: Vector2 = angular_velocity + RESPONSE_FREQUENCY * error
	var decay: float = exp(-RESPONSE_FREQUENCY * step)
	angles = target + (error + velocity_term * step) * decay
	angular_velocity = (angular_velocity - RESPONSE_FREQUENCY * velocity_term * step) * decay
	for axis: int in range(2):
		var bounded: float = clampf(angles[axis], -ANGULAR_LIMIT[axis], ANGULAR_LIMIT[axis])
		if bounded != angles[axis]:
			angles[axis] = bounded
			angular_velocity[axis] = 0.0
	return angles
