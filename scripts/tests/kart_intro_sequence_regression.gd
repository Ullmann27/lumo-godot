extends SceneTree
## Presentation-clock contract only. Actual media decoding and host frames are
## separate requirements in kart_intro_regression and the Android tour.

const SEQUENCE = preload("res://scripts/games/kart_intro_sequence.gd")
var failures: Array[String] = []
var checks := 0
var output := ""


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="):
			output = arg.trim_prefix("--output=")
	call_deferred("_run")


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append(label)
		push_error("[KartIntroSequence] " + label)


func _state(clock) -> Array:
	return [clock.phase, clock.phase_time, clock.action_time, clock.stall_time,
		clock.playback_stalled, clock.finish_reason]


func _run() -> void:
	_check(SEQUENCE.PAUSE_SECONDS == 3.0, "full three-second black interval")
	_check(SEQUENCE.SKIP_AFTER_ACTION_SECONDS == 6.0, "skip requires six seconds of action")
	_check(SEQUENCE.ACTION_SECONDS == 18.0, "three complete six-second original racing sections")
	var clock = SEQUENCE.new()
	_check(clock.phase == &"black" and clock.opacity() == 1.0, "entry is fully black")
	_check(not clock.begin_transition("skip"), "black entry cannot be skipped")
	for value in [0.0, -0.1, NAN, INF]:
		var before := _state(clock)
		clock.advance(value, 0.0, false)
		_check(_state(clock) == before, "invalid or zero time does not change presentation")
	clock.advance(100.0, 0.0, false)
	_check(clock.phase == &"black", "a blocked frame cannot consume unseen phases")
	clock.advance(0.2, 0.0, false)
	_check(clock.phase == &"logo", "original logo follows initial black")
	var before_pause := _state(clock)
	clock.advance(10.0, 100.0, true)
	_check(_state(clock) == before_pause, "focus pause freezes the whole presentation state")
	for frame in range(180):
		if clock.phase == &"logo": clock.advance(1.0 / 60.0, 0.0, false)
	_check(clock.phase == &"pause" and clock.logo_alpha() == 0.0, "logo fades into black")
	for frame in range(29): clock.advance(0.1, 0.0, false)
	_check(clock.phase == &"pause", "2.9 seconds are insufficient for the black hold")
	clock.advance(0.11, 0.0, false)
	_check(clock.phase == &"action", "action begins only after the black hold")
	clock.advance(0.1, 5.99, false)
	_check(not clock.can_skip() and not clock.begin_transition("skip"), "5.99 playback seconds cannot skip")
	clock.advance(0.1, 6.0, false)
	_check(clock.can_skip(), "six playback seconds unlock skip")
	_check(clock.begin_transition("skip") and clock.phase == &"menu_wait", "skip waits for the actual menu")
	clock.advance(10.0, 17.0, false)
	_check(clock.phase == &"menu_wait" and clock.opacity() == 1.0, "unready menu remains fully covered")
	_check(not clock.begin_transition("skip"), "repeated input cannot start another transition")
	clock.menu_ready()
	clock.advance(0.2, 17.0, false)
	_check(clock.phase == &"crossfade" and clock.opacity() > 0.0 and clock.opacity() < 1.0, "ready menu crossfades")
	var fading := _state(clock)
	clock.advance(1.0, 18.0, true)
	_check(_state(clock) == fading, "global pause also freezes the crossfade")
	for frame in range(4): clock.advance(0.2, 18.0, false)
	_check(clock.phase == &"done" and clock.opacity() == 0.0, "finished transition retains no matte")
	var stalled = SEQUENCE.new()
	stalled.phase = &"action"
	for frame in range(33): stalled.advance(0.25, 0.0, false)
	_check(stalled.playback_stalled and not stalled.can_skip(), "stationary player clock cannot satisfy action gate")
	var invalid = SEQUENCE.new()
	invalid.phase = &"action"
	invalid.advance(0.1, NAN, false)
	_check(invalid.playback_stalled and not invalid.can_skip(), "invalid player clock is rejected")
	var early = SEQUENCE.new()
	early.phase = &"action"
	early.advance(0.1, 16.0, false)
	_check(not early.begin_transition("complete"), "shortened movie cannot claim complete playback")
	_check(early.begin_transition("decoder_error"), "damaged media may safely restore menu without accepted completion")
	var unknown = SEQUENCE.new()
	_check(not unknown.begin_transition("accepted_by_fixture"), "unknown completion reason is rejected")
	var report := {"schema": "lumo.intro-sequence-regression/v1", "checks": checks,
		"failures": failures, "media_accepted": false, "host_accepted": false}
	if not output.is_empty():
		var file := FileAccess.open(output, FileAccess.WRITE)
		if file == null:
			_check(false, "write sequence evidence")
		else:
			file.store_string(JSON.stringify(report, "\t") + "\n")
			file.close()
	print("[KartIntroSequence] ", "PASS" if failures.is_empty() else "FAIL", " checks=", checks)
	quit(0 if failures.is_empty() else 1)
