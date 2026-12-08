extends Node
## Sealed cabin mix (not the sound of empty space). No HTTP, no speech fallback.
## Owned by the cockpit scene; persistent global AudioServer and preferences are read only.

const PAD := "res://assets/audio/space/orbit_pad.ogg"
const THRUST := "res://assets/audio/space/cabin_thrust.wav"
const NAV := "res://assets/audio/space/nav_chime.ogg"
const PAD_GAIN := 0.16
const MOTOR_GAIN := 0.24
const SPEECH_DUCK := 0.22
const MUTE_DB := -80.0

var _pad: AudioStreamPlayer
var _motor: AudioStreamPlayer
var _nav: AudioStreamPlayer
var _active: bool = false
var _thrust: float = 0.0
var _thrust_mix: float = 0.0
var _duck: float = 1.0
var _fade: float = 0.0
var _speech: bool = false
var _muted: bool = false
var _host_enabled: bool = true
var _backgrounded: bool = false
var _unfocused: bool = false

func _ready() -> void:
	_pad = _new_player("OrbitPad", PAD, true)
	_motor = _new_player("CabinThrust", THRUST, true)
	_nav = _new_player("NavChime", NAV, false)
	set_process(_active)

func _new_player(label: String, path: String, looping: bool) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.name = label
	player.volume_db = MUTE_DB
	player.max_polyphony = 1
	add_child(player)
	if ResourceLoader.exists(path, "AudioStream"):
		var template := load(path) as AudioStream
		if template is AudioStreamOggVorbis:
			var vorbis := template.duplicate() as AudioStreamOggVorbis
			vorbis.loop = looping
			player.stream = vorbis
		elif template is AudioStreamWAV:
			var pcm := template.duplicate() as AudioStreamWAV
			if looping:
				pcm.loop_mode = AudioStreamWAV.LOOP_FORWARD
				pcm.loop_begin = 0
				pcm.loop_end = roundi(pcm.get_length() * pcm.mix_rate)
			player.stream = pcm
	return player

func set_host_sound_enabled(enabled: bool) -> void:
	_host_enabled = enabled
	if not enabled:
		_stop_players()

func set_flight_active(active: bool) -> void:
	if active == _active:
		return
	_active = active
	if not active:
		_thrust = 0.0
		_stop_players()
	set_process(active)

func set_thrust(load_fraction: float) -> void:
	_thrust = clampf(load_fraction, 0.0, 1.0) if _active and is_finite(load_fraction) else 0.0

func set_speech_active(active: bool) -> void:
	_speech = active
	if active and is_instance_valid(_nav):
		_nav.stop()

func set_muted(muted: bool) -> void:
	_muted = muted
	if muted:
		_stop_players()

func play_nav_cue() -> void:
	# Cue on explicit target selection, not on HUD updates/frame ticks.
	if _active and not _silenced() and not _speech and not _global_speech() and is_instance_valid(_nav) and _nav.stream != null:
		_nav.volume_db = linear_to_db(.23)
		_nav.play()

func _silenced() -> bool:
	return _muted or _backgrounded or _unfocused or not _host_enabled or AudioServer.is_bus_mute(0)

func _global_speech() -> bool:
	var audio_manager := get_node_or_null("/root/AudioManager")
	return audio_manager != null and audio_manager.has_method("is_voice_playing") and audio_manager.call("is_voice_playing") == true

func _process(delta: float) -> void:
	if _silenced() or not _active:
		_stop_players()
		return
	var dt := clampf(delta, 0.0, 0.08)
	_thrust_mix = move_toward(_thrust_mix, _thrust, dt * (5.0 if _thrust > _thrust_mix else 2.8))
	var speaking := _speech or _global_speech()
	_duck = move_toward(_duck, SPEECH_DUCK if speaking else 1.0, dt * (8.0 if speaking else 1.9))
	_fade = move_toward(_fade, 1.0, dt * 1.45)
	_play_loop(_pad, PAD_GAIN * _duck * _fade)
	_play_loop(_motor, MOTOR_GAIN * _thrust_mix * _duck * _fade)
	if speaking and _nav.playing:
		_nav.stop()

func _play_loop(player: AudioStreamPlayer, level: float) -> void:
	if player.stream == null:
		return
	if level < .001:
		player.stop()
		player.volume_db = MUTE_DB
		return
	player.volume_db = linear_to_db(level)
	if not player.playing:
		player.play()

func _stop_players() -> void:
	for player in [_pad, _motor, _nav]:
		if is_instance_valid(player):
			player.stop()
			player.volume_db = MUTE_DB
	_thrust_mix = 0.0
	_fade = 0.0

func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED:
			_backgrounded = true
			_thrust = 0.0
			_stop_players()
		NOTIFICATION_APPLICATION_RESUMED:
			_backgrounded = false
		NOTIFICATION_APPLICATION_FOCUS_OUT:
			_unfocused = true
			_thrust = 0.0
			_stop_players()
		NOTIFICATION_APPLICATION_FOCUS_IN:
			_unfocused = false

func _exit_tree() -> void:
	_stop_players()
