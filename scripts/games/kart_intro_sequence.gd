extends RefCounted
## Only VideoStreamPlayer playback position unlocks skipping. This is not a
## decoded-image counter; separate real frame/asset checks remain mandatory.
## Focus loss freezes every presentation phase.

const BLACK_SECONDS := 0.4
const LOGO_SECONDS := 2.8
const PAUSE_SECONDS := 3.0
const SKIP_AFTER_ACTION_SECONDS := 6.0
const CROSSFADE_SECONDS := 0.8
const DECODER_STALL_SECONDS := 8.0
const ACTION_SECONDS := 18.0
const FRAME_SECONDS := 1.0 / 24.0

var phase: StringName = &"black"
var phase_time := 0.0
var action_time := 0.0
var stall_time := 0.0
var finish_reason := ""
var playback_stalled := false


func advance(delta: float, playhead: float, paused: bool) -> void:
	if paused or not is_finite(delta) or delta <= 0.0:
		return
	# One long blocked frame cannot consume the logo and the following black
	# interval before either was presented. Slow devices retain the full phases.
	var step := minf(delta, 0.25)
	match phase:
		&"black":
			phase_time += step
			if phase_time >= BLACK_SECONDS:
				_set_phase(&"logo")
		&"logo":
			phase_time += step
			if phase_time >= LOGO_SECONDS:
				_set_phase(&"pause")
		&"pause":
			phase_time += step
			if phase_time >= PAUSE_SECONDS:
				_set_phase(&"action")
		&"action":
			if not is_finite(playhead) or playhead < 0.0:
				playback_stalled = true
				return
			if playhead > action_time + 0.001:
				action_time = playhead
				stall_time = 0.0
			else:
				stall_time += step
			playback_stalled = stall_time >= DECODER_STALL_SECONDS
		&"crossfade":
			phase_time += step
			if phase_time >= CROSSFADE_SECONDS:
				_set_phase(&"done")


func can_skip() -> bool:
	return phase == &"action" and action_time >= SKIP_AFTER_ACTION_SECONDS and not playback_stalled


func begin_transition(reason: String) -> bool:
	if phase in [&"menu_wait", &"crossfade", &"done"]:
		return false
	if reason == "skip" and not can_skip():
		return false
	if reason == "complete" and (phase != &"action" or action_time < ACTION_SECONDS - CROSSFADE_SECONDS):
		return false
	if reason not in ["skip", "complete", "decoder_error", "missing_media"]:
		return false
	finish_reason = reason
	_set_phase(&"menu_wait")
	return true


func menu_ready() -> void:
	if phase == &"menu_wait":
		_set_phase(&"crossfade")


func logo_alpha() -> float:
	if phase != &"logo":
		return 0.0
	return smoothstep(0.0, 0.65, phase_time) * (1.0 - smoothstep(LOGO_SECONDS - 0.6, LOGO_SECONDS, phase_time))


func opacity() -> float:
	if phase == &"done":
		return 0.0
	return 1.0 - smoothstep(0.0, CROSSFADE_SECONDS, phase_time) if phase == &"crossfade" else 1.0


func _set_phase(next: StringName) -> void:
	phase = next
	phase_time = 0.0
