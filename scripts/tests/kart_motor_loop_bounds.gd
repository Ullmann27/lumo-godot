extends SceneTree
## Exercise production PCM through native playback across real loop boundaries.
## Players created by VOICE stay stopped; each manually mixed playback is private.
const VOICE = preload("res://scripts/games/kart_fx/kart_motor_voice.gd")
const FLEET = preload("res://scripts/games/kart_fleet.gd")
const PITCH_SCALES: Array[float] = [0.55, 1.0, 2.35]
const BLOCK_FRAMES: int = 4096
const PROBES_PER_BLOCK: int = 65
const MIN_PERIODS: float = 2.25
const MIN_PROBE_MEAN_SQUARE: float = 0.0000000001
const EXPECTED_FLEET: int = 24
const EXPECTED_PART_OPTIONS: int = 8
const EXPECTED_LOOPS: int = 80
const EXPECTED_PITCH_RUNS: int = 240
const LONGEST_PROFILE: String = "noa_tide"
## Leave twenty seconds for teardown before the stricter 120-second APK-PCK gate.
const WORK_LIMIT_MSEC: int = 100000

var _checks: int = 0
var _failures: Array[String] = []
var _loop_cases: int = 0
var _valid_loops: int = 0
var _pitch_runs: int = 0
var _completed_pitch_runs: int = 0
var _native_blocks: int = 0
var _mixed_frames: int = 0
var _sampled_frames: int = 0
var _observed_wraps: int = 0
var _started_msec: int = 0
var _timed_out: bool = false
var _mix_rate: float = 0.0
var _playback_speed: float = 1.0
var _stream_refs: Array[WeakRef] = []
var _playback_refs: Array[WeakRef] = []


func _initialize() -> void:
	_started_msec = Time.get_ticks_msec()
	_run.call_deferred()


func _check(condition: bool, description: String) -> bool:
	_checks += 1
	if not condition:
		_failures.append(description)
		printerr("[KartMotorLoopBounds] FAIL: " + description)
	return condition


func _within_deadline() -> bool:
	if _timed_out:
		return false
	if Time.get_ticks_msec() - _started_msec < WORK_LIMIT_MSEC:
		return true
	_timed_out = true
	_check(false, "native loop exercise exceeded the 100-second work budget")
	return false


func _inspect_block(samples: PackedVector2Array, label: String) -> bool:
	if not _check(samples.size() == BLOCK_FRAMES, label + ": full native output block"):
		return false
	var finite: bool = true
	var energy: float = 0.0
	# Include both endpoints and distribute the remaining probes over the block.
	# Native mixing still renders every frame; only GDScript inspection is sparse.
	for probe in PROBES_PER_BLOCK:
		var index: int = floori(float(probe * (BLOCK_FRAMES - 1))
			/ float(PROBES_PER_BLOCK - 1))
		var frame: Vector2 = samples[index]
		if not is_finite(frame.x) or not is_finite(frame.y):
			finite = false
		else:
			energy += float(frame.x) * frame.x + float(frame.y) * frame.y
	_sampled_frames += PROBES_PER_BLOCK
	var finite_ok: bool = _check(finite and is_finite(energy),
		label + ": sampled PCM is finite")
	var energy_ok: bool = _check(
		energy / float(PROBES_PER_BLOCK * 2) > MIN_PROBE_MEAN_SQUARE,
		label + ": sampled PCM retains signal energy")
	return finite_ok and energy_ok


func _mix_pitch(stream: AudioStreamWAV, pitch: float, label: String) -> void:
	if not _within_deadline():
		return
	var playback: AudioStreamPlayback = stream.instantiate_playback()
	if not _check(playback != null, label + ": native playback is instantiated"):
		return
	_playback_refs.append(weakref(playback))
	_pitch_runs += 1
	var run_label: String = "%s pitch=%.2f" % [label, pitch]
	var period_frames: int = stream.loop_end - stream.loop_begin + 1
	var output_period: float = float(period_frames) * _mix_rate \
		/ (float(stream.mix_rate) * pitch * _playback_speed)
	var required_frames: int = ceili(output_period * MIN_PERIODS)
	# One extra full block covers resampler history and rate quantization.
	var block_count: int = ceili(float(required_frames) / float(BLOCK_FRAMES)) + 1
	var start_frame: int = maxi(stream.loop_begin, stream.loop_end - 64)
	var previous_position: float = float(start_frame) / float(stream.mix_rate)
	var rendered: int = 0
	var completed_blocks: int = 0
	var wraps: int = 0
	var valid_run: bool = true
	playback.start(previous_position)
	valid_run = _check(playback.is_playing(), run_label + ": playback starts")
	for block_index in block_count:
		if not valid_run or not _within_deadline():
			break
		var block_label: String = "%s block=%d" % [run_label, block_index]
		var samples: PackedVector2Array = playback.mix_audio(pitch, BLOCK_FRAMES)
		_native_blocks += 1
		_mixed_frames += samples.size()
		rendered += samples.size()
		completed_blocks += 1
		valid_run = _inspect_block(samples, block_label)
		var playing: bool = _check(playback.is_playing(),
			block_label + ": looping playback remains active")
		valid_run = valid_run and playing
		var position: float = playback.get_playback_position()
		var position_ok: bool = _check(is_finite(position) and position >= 0.0,
			block_label + ": native playback position is finite")
		valid_run = valid_run and position_ok
		if position_ok:
			if position < previous_position - 1.0 / float(stream.mix_rate):
				wraps += 1
			previous_position = position
	var duration_ok: bool = _check(rendered >= required_frames
		and completed_blocks == block_count,
		run_label + ": native output spans at least 2.25 complete periods")
	# WAV's get_loop_count() always returns zero in Godot 4.6.3. Observe its
	# actual playback-position resets instead; start() also primes native PCM.
	var wraps_ok: bool = _check(wraps >= 2,
		run_label + ": native position crosses the loop boundary at least twice")
	_observed_wraps += wraps
	playback.stop()
	var stopped: bool = _check(not playback.is_playing(),
		run_label + ": private playback stops cleanly")
	if valid_run and duration_ok and wraps_ok and stopped:
		_completed_pitch_runs += 1
	playback = null


func _exercise_stream(stream: AudioStreamWAV, label: String) -> void:
	_loop_cases += 1
	if not _check(stream != null, label + ": production layer exists"):
		return
	_stream_refs.append(weakref(stream))
	var pcm: PackedByteArray = stream.data
	var frame_count: int = pcm.size() / 2
	var format_ok: bool = _check(stream.format == AudioStreamWAV.FORMAT_16_BITS
		and not stream.stereo and pcm.size() >= 4 and pcm.size() % 2 == 0,
		label + ": nonempty whole-frame mono PCM16")
	var mode_ok: bool = _check(stream.loop_mode == AudioStreamWAV.LOOP_FORWARD,
		label + ": production layer uses a forward loop")
	var rate_ok: bool = _check(stream.mix_rate > 0, label + ": positive source rate")
	var bounds_ok: bool = _check(0 <= stream.loop_begin
		and stream.loop_begin < stream.loop_end and stream.loop_end < frame_count,
		"%s: 0 <= begin=%d < end=%d < frames=%d" % [
			label, stream.loop_begin, stream.loop_end, frame_count])
	# start() itself primes the native mixer. Reject unsafe data before creating
	# or starting any playback, so the unfixed revision fails without crashing.
	if not format_ok or not mode_ok or not rate_ok or not bounds_ok:
		return
	_valid_loops += 1
	pcm = PackedByteArray()
	for pitch: float in PITCH_SCALES:
		_mix_pitch(stream, pitch, label)


func _exercise_voice(voice: VOICE, label: String) -> void:
	var idle: bool = _check(not voice.body.playing and not voice.induction.playing
		and not voice.shift.playing, label + ": configure leaves players stopped")
	if not idle:
		voice.stop()
		return
	var body_stream: AudioStreamWAV = voice.body.stream as AudioStreamWAV
	var load_stream: AudioStreamWAV = voice.induction.stream as AudioStreamWAV
	_exercise_stream(body_stream, label + "/body")
	_exercise_stream(load_stream, label + "/load")


func _exercise_parts(voice: VOICE, slot: String, options: Dictionary) -> void:
	_check(options.size() == EXPECTED_PART_OPTIONS,
		slot + ": all eight installed-part variants are covered")
	var ids: Array = options.keys()
	ids.sort()
	for id_value: Variant in ids:
		if not _within_deadline():
			break
		var option_id: String = str(id_value)
		var look: Dictionary = {"levels": {"motor": 3}}
		look[slot] = option_id
		voice.configure(LONGEST_PROFILE, look)
		_exercise_voice(voice, "%s/%s/%s/motor3" % [
			LONGEST_PROFILE, slot, option_id])


func _released_count(references: Array[WeakRef]) -> int:
	var released: int = 0
	for reference: WeakRef in references:
		if reference.get_ref() == null:
			released += 1
	return released


func _run() -> void:
	_mix_rate = AudioServer.get_mix_rate()
	_playback_speed = AudioServer.get_playback_speed_scale()
	var rates_ok: bool = _check(is_finite(_mix_rate) and _mix_rate > 0.0
		and is_finite(_playback_speed) and _playback_speed > 0.0,
		"native mixer exposes positive finite output and playback rates")
	var fleet_ids: Array[String] = FLEET.ids()
	_check(fleet_ids.size() == EXPECTED_FLEET, "catalog contains all 24 karts")
	_check(VOICE.CHASSIS.size() == EXPECTED_FLEET, "voice table contains all 24 profiles")
	for style: String in fleet_ids:
		_check(VOICE.CHASSIS.has(style), style + ": catalog profile has a production voice")
	_check(VOICE.CHASSIS.has(LONGEST_PROFILE), "longest profile noa_tide is present")
	var children_before: int = root.get_child_count()
	var voice: VOICE = VOICE.new(root, false)
	var player_ids: Array[int] = [
		voice.body.get_instance_id(),
		voice.induction.get_instance_id(),
		voice.shift.get_instance_id(),
	]
	if rates_ok:
		var chassis_ids: Array = VOICE.CHASSIS.keys()
		chassis_ids.sort()
		for id_value: Variant in chassis_ids:
			if not _within_deadline():
				break
			var style: String = str(id_value)
			_check(fleet_ids.has(style), style + ": voice profile is selectable in the catalog")
			voice.configure(style, {})
			_exercise_voice(voice, style + "/stock")
		_exercise_parts(voice, "engine", VOICE.ENGINE_COLOR)
		_exercise_parts(voice, "exhaust", VOICE.EXHAUST_COLOR)
	voice.dispose()
	voice = null
	await process_frame
	await process_frame
	for player_id: int in player_ids:
		_check(not is_instance_id_valid(player_id), "owned audio player was released: %d" % player_id)
	_check(root.get_child_count() == children_before, "test leaves no extra root children")
	_check(_released_count(_stream_refs) == _stream_refs.size(),
		"all configured loop resources were released")
	_check(_released_count(_playback_refs) == _playback_refs.size(),
		"all private native playbacks were released")
	_check(_loop_cases == EXPECTED_LOOPS, "48 fleet and 32 mounted-part layers were exercised")
	_check(_valid_loops == EXPECTED_LOOPS, "all 80 production layers have safe PCM bounds")
	_check(_pitch_runs == EXPECTED_PITCH_RUNS, "all 240 pitch runs were started")
	_check(_completed_pitch_runs == EXPECTED_PITCH_RUNS, "all 240 pitch runs mixed full periods")
	var summary: String = ("[KartMotorLoopBounds] %s loops=%d valid_loops=%d pitch_runs=%d "
		+ "completed_pitch_runs=%d blocks=%d frames=%d sampled_frames=%d "
		+ "observed_wraps=%d checks=%d failures=%d elapsed_ms=%d mix_rate=%.0f")
	print(summary % [
			"PASS" if _failures.is_empty() else "FAIL",
			_loop_cases, _valid_loops, _pitch_runs, _completed_pitch_runs,
			_native_blocks, _mixed_frames, _sampled_frames, _observed_wraps,
			_checks, _failures.size(), Time.get_ticks_msec() - _started_msec, _mix_rate])
	_stream_refs.clear()
	_playback_refs.clear()
	quit(0 if _failures.is_empty() else 1)

