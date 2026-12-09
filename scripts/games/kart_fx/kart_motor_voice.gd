extends RefCounted
## Recorded chassis loops; Godot's native mixer handles all per-sample playback.
## Sources and offline processing: assets/audio/kart/motors/manifest.json.
## x: small pitch trim, y: clutch time, z: electric share (>= .9 = single speed).
const CHASSIS := {
	"comet": Vector3(1.0, .18, .02), "gecko_velo": Vector3(1.04, .15, .04),
	"boru_rally": Vector3(.96, .20, .0), "glider": Vector3(1.02, .16, .30),
	"nala_comet": Vector3(1.03, .16, .02), "noa_tide": Vector3(.95, .21, .08),
	"iva_aurora": Vector3(1.01, .17, .40), "turbo": Vector3(.98, .14, .10),
	"zuri_volt": Vector3(1.0, .18, 1.0), "blitz": Vector3(.97, .14, .02),
	"terra": Vector3(.94, .22, .01), "koloss": Vector3(.91, .24, .02),
	"phantom": Vector3(.96, .18, 1.0), "stella": Vector3(1.02, .15, .16),
	"kupferpfeil": Vector3(.95, .23, .0), "duenenspur": Vector3(.97, .20, .02),
	"schneewacht": Vector3(.93, .22, .18), "kristallfalter": Vector3(1.05, .17, .46),
	"hafenflitzer": Vector3(.98, .20, .05), "glutstrom": Vector3(.96, .15, .03),
	"wolkenkurier": Vector3(1.0, .18, .72), "mooslaeufer": Vector3(.94, .22, .02),
	"mondsprint": Vector3(1.04, .18, 1.0), "werkmeister": Vector3(.92, .24, .02),
}
const ENGINE_PITCH := {
	"sprint": 1.12, "dauer": .91, "lader": .96, "leicht": 1.16,
	"hybrid": 1.03, "berg": .85, "axial": .98,
}
## Coloration of installed parts, computed once on configuration.
## x: low-pass Hz, y: low collector gain, z: soft saturation drive.
const ENGINE_COLOR := {
	"serie": Vector3(5600, .0, 1.0), "sprint": Vector3(6400, -.12, 1.20),
	"dauer": Vector3(2400, .28, 1.02), "lader": Vector3(3900, .38, 1.38),
	"leicht": Vector3(7100, -.24, 1.10), "hybrid": Vector3(4500, .12, 1.08),
	"berg": Vector3(1800, .55, 1.25), "axial": Vector3(5000, -.16, .96),
}
const EXHAUST_COLOR := {
	"serie": Vector3(5600, .0, 1.0), "doppel": Vector3(2600, .62, 1.10),
	"rakete": Vector3(6800, -.24, 1.40), "rally": Vector3(3400, .28, 1.60),
	"schiefer": Vector3(1900, .12, .95), "kupfer": Vector3(1500, .48, 1.20),
	"gitter": Vector3(4600, -.10, 1.28), "versatz": Vector3(3000, .44, 1.46),
}
## Short pipe reflections make twin/offset/copper outlets audibly different
## even when a recording already has little treble. Applied only at setup.
const EXHAUST_REFLECTION := {
	"doppel": Vector2(.0031, .25), "kupfer": Vector2(.0068, .20),
	"versatz": Vector2(.0107, .27),
}
const GEAR_RATIO := {
	"kurz": 1.18, "lang": .82, "turbo": .92, "gelaende": 1.27,
	"sperre": 1.06, "doppelkupplung": 1.08,
}
const PARTS = preload("res://scripts/games/kart_part_catalog.gd")
const SAMPLE_PATH := "res://assets/audio/kart/motors/%s.wav"
const RADIUS := 40.0
const SHIFT_POINTS: Array[float] = [.26, .50, .76]
## A higher gear retains a lower shaft/wheel ratio after the clutch closes.
## Audio model only; vehicle physics remains in kart_powertrain.gd.
const SHAFT_RATIOS: Array[float] = [3.85, 2.05, 1.36, .96]
const SHIFT_HYSTERESIS := .055
const MIN_GEAR_HOLD := .18
const SILENT_DB := -80.0

## AudioStreamPlayer and AudioStreamPlayer3D have no common playback base class.
var body: Variant
var induction: Variant
var road: Variant
var shift: Variant
var rpm: float = 0.0
var load_amount: float = 0.0
var electric: float = 0.0
var gear_ratio: float = 1.0
var brake_timbre: float = 1.0
var tire_grip: float = 1.0
var boost_timbre: float = 1.0
var previous_speed: float = 0.0
var regen_brake: bool = false
var distance_sq: float = INF
var gear: int = 0
var shifts: int = 0
var downshifts: int = 0
var style_id: String = "comet"
var shift_duration: float = .18
var _shift_left: float = 0.0
var _gear_hold: float = 0.0
var _pitch_trim: float = 1.0
var _fade_in: float = 0.0
var _phase_offset: float = 0.0
var _sync_on_resume: bool = true
var _shift_up: AudioStreamWAV
var _shift_down: AudioStreamWAV
var _disposed: bool = false


func _init(parent: Node, spatial: bool) -> void:
	_phase_offset = float(posmod(get_instance_id(), 997)) / 997.0
	body = _player(parent, spatial, "Motor")
	induction = _player(parent, spatial, "Intake")
	shift = _player(parent, spatial, "GearShift")
	if spatial:
		road = _player(parent, true, "TiresOrTurbo")


func _player(parent: Node, spatial: bool, label: String) -> Variant:
	if spatial:
		var source := AudioStreamPlayer3D.new()
		source.name = label
		source.unit_size = 6.0
		source.max_distance = RADIUS + 12.0
		source.max_db = 0.0
		parent.add_child(source)
		return source
	var source := AudioStreamPlayer.new()
	source.name = label
	parent.add_child(source)
	return source


func configure(style: String, look: Dictionary) -> void:
	if _disposed:
		return
	stop()
	rpm = 0.0
	load_amount = 0.0
	previous_speed = 0.0
	gear = 0
	shifts = 0
	downshifts = 0
	_shift_left = 0.0
	_gear_hold = 0.0
	style_id = style if CHASSIS.has(style) else "comet"
	var chassis: Vector3 = CHASSIS[style_id]
	var engine: String = str(look.get("engine", "serie"))
	var exhaust: String = str(look.get("exhaust", "serie"))
	var levels: Dictionary = look.get("levels", {})
	var motor_level := clampi(int(levels.get("motor", 0)), 0, 3)
	var engine_electric := .98 if engine == "axial" else (.68 if engine == "hybrid" else 0.0)
	electric = maxf(chassis.z, engine_electric)
	_pitch_trim = chassis.x * float(ENGINE_PITCH.get(engine, 1.0)) * (1.0 + .015 * motor_level)
	gear_ratio = float(GEAR_RATIO.get(str(look.get("gearbox", "serie")), 1.0))
	shift_duration = .10 if look.get("gearbox") == "doppelkupplung" else chassis.y
	brake_timbre = float(PARTS.option("brakes", str(look.get("brakes", "serie"))).mul.get("brake", 1.0))
	regen_brake = look.get("brakes") == "reku"
	tire_grip = float(PARTS.option("tires", str(look.get("tires", "serie"))).mul.get("grip", 1.0))
	boost_timbre = float(PARTS.option("booster", str(look.get("booster", "serie"))).mul.get("boost_power", 1.0))
	var body_sample := _sample(style_id + "_body", true)
	var load_sample := _sample(style_id + "_load", true)
	if engine in ["hybrid", "axial"] and chassis.z < .9:
		var electric_mix := .87 if engine == "axial" else .45
		body_sample = _blend_electric(body_sample, _sample("zuri_volt_body", true), electric_mix)
		load_sample = _blend_electric(load_sample, _sample("zuri_volt_load", true), electric_mix)
	body.stream = _colored_loop(body_sample, engine, exhaust, motor_level)
	induction.stream = _colored_loop(load_sample, engine, exhaust, motor_level)
	_shift_up = _sample("gear_up", false)
	_shift_down = _sample("gear_down", false)


func _sample(key: String, looping: bool) -> AudioStreamWAV:
	var path := SAMPLE_PATH % key
	if not ResourceLoader.exists(path):
		push_warning("[KartMotor] Missing licensed sample: " + path)
		return null
	var original := load(path) as AudioStreamWAV
	if original == null:
		return null
	var stream := original.duplicate() as AudioStreamWAV
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD if looping else AudioStreamWAV.LOOP_DISABLED
	stream.loop_begin = 0
	# Godot 4.6's forward WAV mixer can read loop_end itself. Keep that
	# endpoint on the last stored frame, including after tuning duplicates.
	stream.loop_end = maxi(0, roundi(stream.get_length() * stream.mix_rate) - 1)
	return stream


func _colored_loop(source: AudioStreamWAV, engine: String, exhaust: String, level: int) -> AudioStreamWAV:
	if source == null or (engine == "serie" and exhaust == "serie" and level == 0):
		return source
	# Import settings preserve PCM16. Never interpret compressed bytes as PCM
	# if somebody changes the resource's editor import settings later.
	if source.format != AudioStreamWAV.FORMAT_16_BITS or source.stereo:
		push_warning("[KartMotor] Tuning needs mono PCM16: " + style_id)
		return source
	var engine_color: Vector3 = ENGINE_COLOR.get(engine, ENGINE_COLOR.serie)
	var exhaust_color: Vector3 = EXHAUST_COLOR.get(exhaust, EXHAUST_COLOR.serie)
	var cutoff := minf(engine_color.x, exhaust_color.x)
	var collector := engine_color.y + exhaust_color.y
	var drive := engine_color.z * exhaust_color.z * (1.0 + .05 * level)
	var alpha := 1.0 - exp(-TAU * cutoff / source.mix_rate)
	var bass_alpha := 1.0 - exp(-TAU * 260.0 / source.mix_rate)
	var pcm := source.data
	var frames: int = pcm.size() / 2
	var reflection: Vector2 = EXHAUST_REFLECTION.get(exhaust, Vector2.ZERO)
	var reflection_frames := roundi(reflection.x * source.mix_rate)
	var result := PackedByteArray()
	result.resize(pcm.size())
	var filtered := 0.0
	var bass := 0.0
	# Warm filters with the actual tail so the loop boundary stays continuous.
	for index in range(maxi(0, frames - 512), frames):
		var value := float(pcm.decode_s16(index * 2)) / 32768.0
		if reflection_frames > 0:
			value = lerpf(value, float(pcm.decode_s16(posmod(index - reflection_frames, frames) * 2)) / 32768.0, reflection.y)
		filtered += alpha * (value - filtered)
		bass += bass_alpha * (value - bass)
	for index in frames:
		var value := float(pcm.decode_s16(index * 2)) / 32768.0
		if reflection_frames > 0:
			value = lerpf(value, float(pcm.decode_s16(posmod(index - reflection_frames, frames) * 2)) / 32768.0, reflection.y)
		filtered += alpha * (value - filtered)
		bass += bass_alpha * (value - bass)
		var shaped := tanh((filtered + collector * bass) * drive) / maxf(1.0, drive * .82)
		result.encode_s16(index * 2, roundi(clampf(shaped, -.92, .92) * 32767.0))
	var stream := source.duplicate() as AudioStreamWAV
	stream.data = result
	return stream


func _blend_electric(source: AudioStreamWAV, rotor: AudioStreamWAV, amount: float) -> AudioStreamWAV:
	if source == null or rotor == null:
		return source
	if source.format != AudioStreamWAV.FORMAT_16_BITS or rotor.format != AudioStreamWAV.FORMAT_16_BITS:
		return source
	var pcm := source.data
	var winding := rotor.data
	var frames: int = pcm.size() / 2
	var rotor_frames: int = winding.size() / 2
	if frames == 0 or rotor_frames == 0:
		return source
	var result := PackedByteArray()
	result.resize(pcm.size())
	for index in frames:
		# Match complete loop lengths, including their common seam, rather than
		# cutting a repeating electrical sample halfway through its last cycle.
		var position := float(index) * float(rotor_frames) / float(frames)
		var first := floori(position)
		var second := (first + 1) % rotor_frames
		var electric_sample := lerpf(float(winding.decode_s16(first * 2)),
			float(winding.decode_s16(second * 2)), position - first)
		var value := lerpf(float(pcm.decode_s16(index * 2)), electric_sample, amount)
		result.encode_s16(index * 2, clampi(roundi(value), -32767, 32767))
	var stream := source.duplicate() as AudioStreamWAV
	stream.data = result
	return stream


func advance(step: float, speed: float, throttle: float, brake: float, boost: bool, free_rev: bool, gain_db: float) -> void:
	# A render-only call must not invent acceleration or advance the gearbox.
	if _disposed or not is_finite(step) or step <= 0.0:
		return
	if not is_finite(speed) or not is_finite(throttle) or not is_finite(brake) or not is_finite(gain_db):
		stop()
		return
	if not is_instance_valid(body) or body.stream == null:
		stop()
		return
	var delta := minf(step, .1)
	var road_speed := absf(speed)
	var gas := clampf(throttle, 0.0, 1.0)
	var braking := clampf(brake, 0.0, 1.0)
	var acceleration := 0.0 if _sync_on_resume else (road_speed - previous_speed) / delta
	previous_speed = road_speed
	var wheel_rate := clampf(road_speed * gear_ratio / 43.0, 0.0, 1.35)
	var reverse := speed < -.1
	_gear_hold = maxf(0.0, _gear_hold - delta)
	_shift_left = maxf(0.0, _shift_left - delta)
	var changed := 0
	if _sync_on_resume:
		gear = _gear_at(wheel_rate) if not reverse and electric < .9 and not free_rev else 0
	elif not free_rev:
		changed = _advance_gear(wheel_rate, reverse)
	var shaft_rate := wheel_rate * SHAFT_RATIOS[gear]
	if electric >= .9:
		shaft_rate = wheel_rate * .82
	elif reverse:
		shaft_rate = minf(.72, wheel_rate * 2.1)
	var target_load := gas * (1.0 if free_rev else 1.0 - braking)
	target_load *= clampf(.80 + acceleration * .012, .45, 1.0)
	if boost:
		target_load = 1.0
		shaft_rate += .055
	if free_rev:
		shaft_rate = maxf(shaft_rate, .94 * gas)
	shaft_rate = clampf(shaft_rate + .055 * target_load, 0.0, 1.18)
	if _shift_left > 0.0:
		target_load *= 1.0 - .78 * clampf(_shift_left / shift_duration, 0.0, 1.0)
	if _sync_on_resume and road_speed > 2.0 and not free_rev:
		rpm = shaft_rate
	_sync_on_resume = false
	rpm = move_toward(rpm, shaft_rate, delta * (3.2 if shaft_rate > rpm else 7.0))
	load_amount = move_toward(load_amount, target_load, delta * (4.5 if target_load > load_amount else 8.0))
	_fade_in = move_toward(_fade_in, 1.0, delta * 14.0)
	var pitch := clampf((.68 + 1.12 * rpm) * _pitch_trim, .55, 2.35)
	var regen := braking * minf(1.0, wheel_rate) * (1.0 if regen_brake else electric)
	body.pitch_scale = pitch
	induction.pitch_scale = pitch * (1.0 + .045 * regen)
	var body_gain := (.22 + .16 * minf(1.0, rpm) + .16 * load_amount) * _fade_in
	var load_gain := (.018 + .68 * load_amount * (.35 + .65 * minf(1.0, rpm)) + .12 * regen) * _fade_in
	var comfort := .80 if electric >= .9 else 1.0
	body.volume_db = _level(gain_db, body_gain * comfort)
	induction.volume_db = _level(gain_db, load_gain * comfort)
	if not body.playing:
		body.play(body.stream.get_length() * _phase_offset)
	if induction.stream != null and not induction.playing:
		induction.play(induction.stream.get_length() * fposmod(_phase_offset + .31, 1.0))
	if changed != 0 and electric < .9:
		shift.stop()
		shift.stream = _shift_up if changed > 0 else _shift_down
		shift.pitch_scale = clampf(_pitch_trim, .85, 1.2)
		shift.volume_db = gain_db - (9.0 if changed > 0 else 12.0)
		if shift.stream != null:
			shift.play()


func _gear_at(wheel_rate: float) -> int:
	var selected := 0
	for point in SHIFT_POINTS:
		if wheel_rate > point:
			selected += 1
	return selected


func _advance_gear(wheel_rate: float, reverse: bool) -> int:
	if electric >= .9 or reverse:
		gear = 0
		_shift_left = 0.0
		return 0
	if _gear_hold > 0.0:
		return 0
	var change := 0
	if gear < SHIFT_POINTS.size() and wheel_rate > SHIFT_POINTS[gear]:
		gear += 1
		shifts += 1
		change = 1
	elif gear > 0 and wheel_rate < SHIFT_POINTS[gear - 1] - SHIFT_HYSTERESIS:
		gear -= 1
		downshifts += 1
		change = -1
	if change != 0:
		_shift_left = shift_duration
		_gear_hold = maxf(MIN_GEAR_HOLD, shift_duration)
	return change


func _level(base_db: float, gain: float) -> float:
	return SILENT_DB if gain <= .0001 else base_db + linear_to_db(gain)


func stop() -> void:
	for player in [body, induction, road, shift]:
		if is_instance_valid(player) and player.playing:
			player.stop()
	_fade_in = 0.0
	_sync_on_resume = true


## Reconfiguration releases nodes owned by a previous rival voice.
func dispose() -> void:
	stop()
	for player in [body, induction, road, shift]:
		if is_instance_valid(player):
			player.stream = null
			player.queue_free()
	_shift_up = null
	_shift_down = null
	_disposed = true
