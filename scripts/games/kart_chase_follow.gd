extends RefCounted
## Translation is inherited immediately; only the desired framing offset is
## damped. Damping an absolute world position adds speed / damping metres to
## the camera distance and makes the driver shrink as the kart accelerates.

var _anchor := Vector3.ZERO
var _subject: int = 0
var _ready: bool = false


func reset() -> void:
	_ready = false
	_subject = 0


func position(previous: Vector3, desired: Vector3, anchor: Vector3,
		subject: int, delta: float, rate: float, snap: bool,
		maximum_translation: float = 32.0) -> Vector3:
	var translation: Vector3 = anchor - _anchor
	var discontinuity: bool = not _ready or subject != _subject \
		or translation.length() > maxf(1.0, maximum_translation)
	_anchor = anchor
	_subject = subject
	_ready = true
	if snap or discontinuity:
		return desired
	var weight: float = 1.0 - exp(-maxf(0.0, delta) * maxf(0.0, rate))
	return (previous + translation).lerp(desired, weight)
