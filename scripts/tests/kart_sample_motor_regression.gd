extends SceneTree
## Real production voices and KartAudio with mesh-free emitters. Requires a
## ticking --audio-driver Dummy. This is mixer/control evidence, not subjective
## listening approval or an Android device/performance measurement.
const VOICE = preload("res://scripts/games/kart_fx/kart_motor_voice.gd")
const AUDIO = preload("res://scripts/games/kart_audio.gd")
const FLEET = preload("res://scripts/games/kart_fleet.gd")
const STEP: float = 1.0 / 60.0
const CAPTURE_BUS: String = "KartSampleMotorCapture"

class KartEmitter extends Node3D:
	var kart_style: String = "comet"
	var look: Dictionary = {}
	var motion_speed: float = 0.0
	var motion_boost: bool = false
	var motion_drift: bool = false

var _checks: int = 0
var _failures: Array[String] = []
var _metrics: Dictionary = {}
var _tap: AudioEffectCapture = AudioEffectCapture.new()
var _anchor: Node3D


func _initialize() -> void:
	_run.call_deferred()


func _check(value: bool, description: String) -> void:
	_checks += 1
	if not value:
		_failures.append(description)
		printerr("[KartSampleMotor] FAIL: " + description)


func _tick(voice: VOICE, frames: int, speed: float, throttle: float = 1.0,
		brake: float = 0.0, free_rev: bool = false) -> void:
	for frame in frames:
		voice.advance(STEP, speed, throttle, brake, false, free_rev, -10.0)


func _route(voice: VOICE, bus: String) -> void:
	for source in [voice.body, voice.induction, voice.road, voice.shift]:
		if is_instance_valid(source):
			source.bus = bus


func _snapshot(voice: VOICE) -> Array:
	return [voice.rpm, voice.load_amount, voice.previous_speed, voice.gear,
		voice.shifts, voice.downshifts, voice.body.pitch_scale,
		voice.induction.pitch_scale, voice.body.volume_db, voice.induction.volume_db]


func _loop_similarity(first: PackedByteArray, second: PackedByteArray) -> float:
	# Compare complete loop shapes at normalized time, independently of length
	# and gain. A rotary source should remain identifiable in an electric swap.
	const POINTS: int = 4096
	var first_frames: int = first.size() / 2
	var second_frames: int = second.size() / 2
	var cross: float = 0.0
	var first_energy: float = 0.0
	var second_energy: float = 0.0
	for index in POINTS:
		var a_at: float = float(index * first_frames) / POINTS
		var b_at: float = float(index * second_frames) / POINTS
		var a_index: int = floori(a_at)
		var b_index: int = floori(b_at)
		var a: float = lerpf(first.decode_s16(a_index * 2),
			first.decode_s16(((a_index + 1) % first_frames) * 2), a_at - a_index)
		var b: float = lerpf(second.decode_s16(b_index * 2),
			second.decode_s16(((b_index + 1) % second_frames) * 2), b_at - b_index)
		cross += a * b
		first_energy += a * a
		second_energy += b * b
	return cross / sqrt(maxf(0.000001, first_energy * second_energy))


func _pcm(label: String) -> Dictionary:
	# Flush one complete mixer window before measuring the changed state.
	var wanted: int = maxi(4096, roundi(AudioServer.get_mix_rate() * 0.16))
	for pass_index in 2:
		_tap.clear_buffer()
		var deadline: int = Time.get_ticks_msec() + 2500
		while _tap.get_frames_available() < wanted and Time.get_ticks_msec() < deadline:
			await process_frame
	var samples: PackedVector2Array = _tap.get_buffer(mini(wanted, _tap.get_frames_available()))
	var energy: float = 0.0
	var peak: float = 0.0
	for frame in samples:
		energy += frame.length_squared()
		peak = maxf(peak, maxf(absf(frame.x), absf(frame.y)))
	var result: Dictionary = {
		"frames": samples.size(),
		"rms": sqrt(energy / maxf(1.0, samples.size() * 2.0)),
		"peak": peak,
	}
	_metrics[label] = result
	_check(samples.size() >= 4096, label + ": native mixer supplies PCM")
	_check(peak < 0.80, label + ": mix retains peak headroom")
	return result


func _fleet_streams(voice: VOICE) -> void:
	var bodies: Dictionary = {}
	var pairs: Dictionary = {}
	var ids: Array[String] = FLEET.ids()
	_check(ids.size() == 24, "the complete current 24-kart fleet is exercised")
	for style in ids:
		voice.configure(style, {})
		var body_stream: AudioStreamWAV = voice.body.stream as AudioStreamWAV
		var load_stream: AudioStreamWAV = voice.induction.stream as AudioStreamWAV
		_check(body_stream != null and load_stream != null, style + ": two real sample streams")
		if body_stream == null or load_stream == null:
			continue
		_check(body_stream.get_length() >= 1.20 and load_stream.get_length() >= 1.20,
			style + ": longer sample beds replace the half-second synthetic cycle")
		_check(body_stream.loop_mode == AudioStreamWAV.LOOP_FORWARD
			and load_stream.loop_mode == AudioStreamWAV.LOOP_FORWARD,
			style + ": both layers loop continuously")
		_check(body_stream.mix_rate >= 24000 and load_stream.mix_rate >= 24000,
			style + ": sample playback is at least 24 kHz")
		_check(body_stream.format == AudioStreamWAV.FORMAT_16_BITS
			and load_stream.format == AudioStreamWAV.FORMAT_16_BITS,
			style + ": imported PCM16 remains available for mounted-part coloration")
		var body_hash: int = hash(body_stream.data)
		var pair_hash: int = hash([body_stream.data, load_stream.data])
		_check(not bodies.has(body_hash), style + ": distinct body PCM, not just new pitch")
		_check(not pairs.has(pair_hash), style + ": distinct two-layer PCM pair")
		bodies[body_hash] = style
		pairs[pair_hash] = style
		_tick(voice, 30, 4.0)
		_check(voice.body.playing and voice.induction.playing, style + ": both players start")
		voice.stop()
		_check(not voice.body.playing and not voice.induction.playing, style + ": both players stop")


func _fleet_native_pcm(voice: VOICE) -> void:
	for style: String in FLEET.ids():
		voice.configure(style, {})
		_route(voice, CAPTURE_BUS)
		_tick(voice, 60, 12.0)
		var captured: Dictionary = await _pcm("fleet_" + style)
		_check(float(captured.rms) > 0.001, style + ": audible engine signal on the actual mixer bus")
		voice.stop()


func _gears(voice: VOICE) -> void:
	voice.configure("comet", {})
	for index in VOICE.SHIFT_POINTS.size():
		var threshold: float = VOICE.SHIFT_POINTS[index] * 43.0 / voice.gear_ratio
		_tick(voice, 120, threshold - 0.40)
		var before_pitch: float = voice.body.pitch_scale
		var before_shifts: int = voice.shifts
		var minimum_pitch: float = before_pitch
		for frame in 18:
			voice.advance(STEP, threshold + 0.40, 1.0, 0.0, false, false, -10.0)
			minimum_pitch = minf(minimum_pitch, float(voice.body.pitch_scale))
		_check(voice.gear == index + 1 and voice.shifts == before_shifts + 1,
			"G%d: one real upward transition" % (index + 2))
		_check(minimum_pitch < before_pitch * 0.90,
			"G%d: playback pitch drops at least ten percent" % (index + 2))
		_tick(voice, 120, threshold + 0.40)
		_check(voice.body.pitch_scale < before_pitch * 0.92,
			"G%d: lower RPM persists after the clutch transient" % (index + 2))
		_check(voice.shifts == before_shifts + 1,
			"G%d: steady speed never repeatedly shifts" % (index + 2))
		var stable_shifts: int = voice.shifts
		var stable_downshifts: int = voice.downshifts
		for frame in 180:
			var speed: float = threshold + sin(frame * 0.40) * 0.05
			voice.advance(STEP, speed, 1.0, 0.0, false, false, -10.0)
		_check(voice.shifts == stable_shifts and voice.downshifts == stable_downshifts,
			"G%d: threshold jitter cannot hunt between gears" % (index + 2))
	var downward_before: int = voice.downshifts
	for frame in 240:
		voice.advance(STEP, lerpf(34.0, 0.0, float(frame) / 239.0), 0.0, 1.0,
			false, false, -10.0)
	_check(voice.gear == 0 and voice.downshifts > downward_before,
		"braking returns progressively to the first gear")
	_tick(voice, 120, 0.0, 0.0)
	var idle_pitch: float = voice.body.pitch_scale
	_tick(voice, 90, 0.0, 1.0, 1.0, true)
	_check(voice.body.pitch_scale > idle_pitch * 1.25 and voice.gear == 0,
		"grid/brake rev raises RPM without an invented shift")
	var snapshot: Array = _snapshot(voice)
	voice.advance(0.0, 80.0, 0.0, 0.0, true, false, 0.0)
	_check(_snapshot(voice) == snapshot, "zero delta holds state, including the gearbox")
	voice.advance(-1.0, -40.0, 0.0, 0.0, true, false, 0.0)
	_check(_snapshot(voice) == snapshot, "negative delta cannot advance the audio model")
	voice.configure("comet", {})
	for frame in 180:
		voice.advance(STEP, -float(frame) * 0.20, 1.0, 0.0, false, false, -10.0)
	_check(voice.gear == 0 and voice.shifts == 0 and voice.downshifts == 0,
		"reverse motion never runs through the forward gearbox")
	for style in ["zuri_volt", "phantom", "mondsprint"]:
		voice.configure(style, {})
		for frame in 240:
			voice.advance(STEP, float(frame) * 0.22, 1.0, 0.0, false, false, -10.0)
		_check(voice.electric >= 0.9 and voice.gear == 0 and voice.shifts == 0,
			style + ": electric single-speed drive has no combustion upshifts")
		_check(not voice.shift.playing, style + ": no fake mechanical shift cue")
	voice.configure("comet", {})
	_tick(voice, 120, 8.0)
	var stock_pitch: float = voice.body.pitch_scale
	voice.configure("comet", {"gearbox": "kurz"})
	_tick(voice, 120, 8.0)
	_check(voice.body.pitch_scale > stock_pitch * 1.03,
		"shorter mounted gearing raises RPM at identical wheel speed")
	voice.configure("comet", {})
	var stock_shift_duration: float = voice.shift_duration
	voice.configure("comet", {"gearbox": "doppelkupplung"})
	_check(voice.shift_duration < stock_shift_duration * 0.75,
		"mounted dual-clutch gearbox shortens the actual clutch interruption")
	voice.configure("comet", {})
	_tick(voice, 120, 8.0)
	var before_resume: int = voice.shifts
	voice.stop()
	_tick(voice, 120, 35.0)
	_check(voice.gear == 3 and voice.shifts == before_resume and not voice.shift.playing,
		"a culled/resumed motor syncs to road speed without invented shift events")
	voice.stop()


func _mounted_motors(voice: VOICE) -> void:
	voice.configure("comet", {})
	var stock_body: PackedByteArray = voice.body.stream.data
	var stock_load: PackedByteArray = voice.induction.stream.data
	_tick(voice, 120, 24.0)
	var stock_pitch: float = voice.body.pitch_scale
	voice.configure("comet", {"gearbox": "kurz"})
	_tick(voice, 120, 24.0)
	_check(voice.body.pitch_scale > stock_pitch * 1.075,
		"at 24 m/s the installed short gearbox raises actual playback pitch")
	var rotor: AudioStreamWAV = load("res://assets/audio/kart/motors/zuri_volt_body.wav") as AudioStreamWAV
	var stock_similarity: float = _loop_similarity(stock_body, rotor.data)
	var hybrid_similarity: float = 0.0
	for engine in ["hybrid", "axial"]:
		voice.configure("comet", {"engine": engine})
		_check(voice.body.stream.data != stock_body and voice.induction.stream.data != stock_load,
			engine + ": the installed motor changes both actual PCM layers")
		var similarity: float = _loop_similarity(voice.body.stream.data, rotor.data)
		if engine == "hybrid":
			hybrid_similarity = similarity
			_check(similarity > stock_similarity + 0.20,
				"hybrid swap contains an identifiable real electrical source")
		else:
			_check(similarity > maxf(0.65, hybrid_similarity + 0.10),
				"axial swap is predominantly electrical in its actual PCM")
			for frame in 240:
				voice.advance(STEP, float(frame) * 0.22, 1.0, 0.0, false, false, -10.0)
			_check(voice.electric >= 0.9 and voice.gear == 0
				and voice.shifts == 0 and not voice.shift.playing,
				"mounted axial engine uses electrical single-speed behaviour")
	voice.stop()


func _controls_and_pcm(audio: AUDIO, player: KartEmitter) -> void:
	audio.configure_motors(player, [])
	var voice: VOICE = audio.player_motor
	_route(voice, CAPTURE_BUS)
	for frame in 120:
		audio.update_player_motor(STEP, 8.0, 0.0, true, false, false, false, false)
	var pulling: Dictionary = await _pcm("pulling")
	_check(float(pulling.rms) > 0.001, "loaded motor reaches the actual mixer")
	for frame in 120:
		audio.update_player_motor(STEP, 8.0, 0.0, false, false, false, false, false)
	var coasting: Dictionary = await _pcm("coasting")
	_check(float(coasting.rms) < float(pulling.rms) * 0.85,
		"releasing the pedal clearly unloads measured sound")
	_check(voice.load_amount < 0.01, "load decays when the pedal is released")
	for gate in ["pause", "mute", "effects", "focus", "background"]:
		audio.set_paused(false)
		audio.set_muted(false)
		audio.set_volumes(0.0, 1.0)
		audio._notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_IN)
		audio._notification(Node.NOTIFICATION_APPLICATION_RESUMED)
		audio.update_player_motor(STEP, 8.0, 0.0, true, false, false, false, false)
		match gate:
			"pause": audio.set_paused(true)
			"mute": audio.set_muted(true)
			"effects": audio.set_volumes(0.0, 0.0)
			"focus": audio._notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
			"background": audio._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
		audio.update_player_motor(STEP, 8.0, 0.0, true, false, false, false, false)
		_check(not voice.body.playing and not voice.induction.playing and not voice.shift.playing,
			gate + ": every motor layer and shift one-shot stop")
		var silent: Dictionary = await _pcm(gate)
		_check(float(silent.peak) < 0.0001, gate + ": real mixer output is silent")
	audio.set_paused(false)
	audio.set_muted(false)
	audio.set_volumes(0.0, 1.0)
	audio._notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_IN)
	audio._notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	voice.stop()
	var intake: AudioStream = voice.induction.stream
	voice.induction.stream = null
	for frame in 30:
		audio.update_player_motor(STEP, 8.0, 0.0, true, false, false, false, false)
	_check(voice.body.playing and not voice.induction.playing, "missing intake does not mute the recorded chassis")
	_check(float((await _pcm("chassis_without_intake")).rms) > 0.001,
		"the individual recorded chassis still reaches the mixer")
	voice.stop()
	voice.induction.stream = intake
	_route(voice, "Master")


func _music_volume_control(audio: AUDIO) -> void:
	# Use an already imported production loop as a deterministic input. This
	# checks crossfade ownership and mixer muting, not the choice of music.
	var stream: AudioStreamWAV = load("res://assets/audio/kart/motors/comet_body.wav") as AudioStreamWAV
	for source: AudioStreamPlayer in audio._music:
		source.stream = stream
		source.bus = CAPTURE_BUS
		source.play()
	audio._active = 1
	audio._fade = audio.create_tween().set_parallel()
	audio._fade.tween_property(audio._music[0], "volume_db", -60.0, 1.0)
	audio._fade.tween_property(audio._music[1], "volume_db", -17.0, 1.0)
	audio.set_volumes(0.0, 1.0)
	_check(not audio._music[0].playing and audio._fade == null,
		"changing volume during a crossfade releases the outgoing music player")
	_check(audio._music[1].stream_paused,
		"music volume zero pauses the active stream")
	var silent: Dictionary = await _pcm("music_muted")
	_check(float(silent.peak) < 0.0001, "music volume zero is silent in the native mixer")
	audio.set_volumes(0.5, 1.0)
	_check(not audio._music[1].stream_paused and not audio._music[0].playing,
		"restoring music volume resumes only the active stream")
	var restored: Dictionary = await _pcm("music_restored")
	_check(float(restored.rms) > 0.001, "restored music volume reaches the native mixer")
	for source: AudioStreamPlayer in audio._music:
		source.stop()
		source.stream = null
		source.bus = "Master"
	stream = null
	audio.set_volumes(0.0, 1.0)


func _rivals(audio: AUDIO, player: KartEmitter) -> void:
	var rivals: Array = []
	for index in 4:
		var kart: KartEmitter = KartEmitter.new()
		kart.kart_style = ["boru_rally", "zuri_volt", "koloss", "glider"][index]
		_anchor.add_child(kart)
		kart.position = Vector3(2.0 + index * 3.0, 0.0, -3.0)
		kart.motion_speed = 7.0
		rivals.append(kart)
	audio.configure_motors(player, rivals)
	var counts: Array[int] = []
	for kart: KartEmitter in rivals:
		counts.append(kart.get_child_count())
	for iteration in 3:
		audio.configure_motors(player, rivals)
		await process_frame
		await process_frame
	for index in rivals.size():
		_check(rivals[index].get_child_count() == counts[index],
			"rival %d: reconfiguration releases old AudioStreamPlayers" % index)
	audio.update_rival_motors(STEP, player.global_position, "low", false)
	var active: int = 0
	for voice: VOICE in audio.rival_motors:
		active += int(voice.body.playing)
		_check(voice.body is AudioStreamPlayer3D and voice.induction is AudioStreamPlayer3D,
			"rival motor layers use native spatial players")
	_check(active == 1, "low profile keeps one nearby rival motor active")
	audio.update_rival_motors(STEP, player.global_position, "high", false)
	active = 0
	for voice: VOICE in audio.rival_motors:
		active += int(voice.body.playing)
	_check(active == 3, "high profile caps the nearby rivals at three")
	for kart: KartEmitter in rivals:
		kart.position += Vector3(200.0, 0.0, 0.0)
	audio.update_rival_motors(STEP, player.global_position, "high", false)
	for voice: VOICE in audio.rival_motors:
		_check(not voice.body.playing and not voice.induction.playing and not voice.shift.playing,
			"distant rival leaves all motor channels silent")
	audio.configure_motors(player, [])
	for kart: KartEmitter in rivals:
		kart.queue_free()
	await process_frame


func _run() -> void:
	_anchor = Node3D.new()
	root.add_child(_anchor)
	var camera: Camera3D = Camera3D.new()
	_anchor.add_child(camera)
	camera.make_current()
	var player: KartEmitter = KartEmitter.new()
	_anchor.add_child(player)
	var voice: VOICE = VOICE.new(_anchor, false)
	_fleet_streams(voice)
	_gears(voice)
	_mounted_motors(voice)
	voice.dispose()
	await process_frame
	AudioServer.add_bus()
	var bus: int = AudioServer.bus_count - 1
	AudioServer.set_bus_name(bus, CAPTURE_BUS)
	_tap.buffer_length = 0.8
	AudioServer.add_bus_effect(bus, _tap)
	var fleet_voice: VOICE = VOICE.new(_anchor, false)
	await _fleet_native_pcm(fleet_voice)
	fleet_voice.dispose()
	await process_frame
	var audio: AUDIO = AUDIO.new()
	_anchor.add_child(audio)
	# Capture feeds the production update methods deterministically. Disable
	# only the separate 250 ms watchdog while recording settled sound states.
	audio.set_process(false)
	audio.set_volumes(0.0, 1.0)
	await _controls_and_pcm(audio, player)
	await _music_volume_control(audio)
	await _rivals(audio, player)
	audio.stop_motors()
	audio.queue_free()
	await process_frame
	await process_frame
	AudioServer.remove_bus(bus)
	_anchor.queue_free()
	await process_frame
	# The native mixer retires stopped playback handles on its own thread.
	# Let the final music buffers drain before SceneTree/Resource teardown.
	await create_timer(0.15).timeout
	print("[KartSampleMotor] PCM " + JSON.stringify(_metrics))
	print("[KartSampleMotor] %s checks=%d failures=%d engine=%s" % [
		"PASS" if _failures.is_empty() else "FAIL", _checks, _failures.size(),
		Engine.get_version_info().string])
	quit(0 if _failures.is_empty() else 1)
