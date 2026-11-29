extends RefCounted
## Measurement only: this class never changes a vehicle, speed or clock.
## Both numerator and denominator use the same real path/time window.
const METHOD: String = "qualified_world_path_250ms_v2"
const WINDOW_SECONDS: float = 0.25
const SETTLE_SECONDS: float = 0.25

var completed_windows: int = 0
var contributing_substep_pieces: int = 0
var maximum_mps: float = 0.0
var maximum_metres: float = 0.0
var maximum_duration: float = 0.0
var maximum_completion_lag: float = 0.0
var last_mps: float = 0.0
var _qualified_seconds: float = 0.0
var _window_seconds: float = 0.0
var _window_metres: float = 0.0
var _window_pieces: int = 0


func reset_interval() -> void:
	_qualified_seconds = 0.0
	_window_seconds = 0.0
	_window_metres = 0.0
	_window_pieces = 0


## Returns true only when an entire qualifying measurement window completed.
## If a substep crosses a temporal boundary, its real distance is apportioned
## over that substep's time. No distance or simulation time is invented.
func sample(path_metres: float, delta: float, qualified: bool) -> bool:
	if not qualified or not is_finite(path_metres) or not is_finite(delta) or delta <= 0.0 or path_metres < 0.0:
		reset_interval()
		return false
	_qualified_seconds += delta
	var remaining: float = clampf(_qualified_seconds - SETTLE_SECONDS, 0.0, delta)
	if remaining <= 0.000000001:
		return false
	var instantaneous_mps: float = path_metres / delta
	var completed: bool = false
	while remaining > 0.000000001:
		var portion: float = minf(remaining, WINDOW_SECONDS - _window_seconds)
		_window_seconds += portion
		_window_metres += instantaneous_mps * portion
		_window_pieces += 1
		remaining = maxf(0.0, remaining - portion)
		if _window_seconds >= WINDOW_SECONDS - 0.000000001:
			last_mps = _window_metres / _window_seconds
			completed_windows += 1
			contributing_substep_pieces += _window_pieces
			if last_mps > maximum_mps:
				maximum_mps = last_mps
				maximum_metres = _window_metres
				maximum_duration = _window_seconds
				maximum_completion_lag = remaining
			_window_seconds = 0.0
			_window_metres = 0.0
			_window_pieces = 0
			completed = true
	return completed


func report() -> Dictionary:
	return {"method": METHOD, "window_seconds": WINDOW_SECONDS,
		"settling_seconds": SETTLE_SECONDS, "completed_windows": completed_windows,
		"contributing_substep_pieces": contributing_substep_pieces,
		"maximum_mps": maximum_mps, "maximum_window_metres": maximum_metres,
		"maximum_window_seconds": maximum_duration}
