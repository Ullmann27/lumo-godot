extends SceneTree
## godot --headless --path <isolated fixture> --script res://scripts/tests/space_audio_regression.gd
const AUDIO := preload("res://scripts/learning/weltraum/space_audio.gd")
var failures := 0
var checks := 0

func _initialize() -> void:
	call_deferred("_run")

func _require(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL: ", label)

func _advance(audio: Node, ticks: int = 12) -> void:
	for i in ticks:
		audio._process(.05)

func _run() -> void:
	var sound: Node = AUDIO.new()
	root.add_child(sound)
	_require(sound.get_child_count() == 3, "one player per mix layer")
	_require(sound._pad.stream is AudioStreamOggVorbis and sound._pad.stream.loop, "pad imported and loops")
	_require(sound._motor.stream is AudioStreamWAV and sound._motor.stream.loop_mode == AudioStreamWAV.LOOP_FORWARD and sound._motor.stream.loop_end == 22050, "motor imported and loops")
	_require(sound._nav.stream is AudioStreamOggVorbis and not sound._nav.stream.loop, "cue imported and one-shot")
	_require(not sound._pad.playing, "silent before first flight")
	var broken: AudioStreamPlayer = sound._new_player("TestMissing", "res://missing-fixture.ogg", true)
	_require(broken.stream == null, "missing optional asset fails safely")
	broken.free()
	sound.set_flight_active(true)
	_advance(sound)
	_require(sound._pad.playing and sound._pad.volume_db < -14.0, "quiet soundtrack starts")
	_require(not sound._motor.playing, "does not infer thrust from flight being open")
	sound.set_thrust(2.0)
	_advance(sound)
	_require(sound._thrust == 1.0 and sound._motor.playing, "thrust gets clamped and motor starts")
	_require(sound._motor.volume_db < -12.0, "engine peak gain remains restrained")
	var level: float = sound._pad.volume_db
	sound.play_nav_cue()
	_require(sound._nav.playing, "explicit UI cue starts")
	sound.set_speech_active(true)
	_advance(sound)
	_require(not sound._nav.playing and sound._pad.volume_db < level - 10.0, "speech ducks and clears competing cue")
	sound.play_nav_cue()
	_require(not sound._nav.playing, "no cue over speech")
	sound.set_speech_active(false)
	_advance(sound)
	_require(sound._pad.volume_db > level - 1.0, "gain restores smoothly after speech")
	sound.set_thrust(0.0)
	_advance(sound)
	_require(not sound._motor.playing, "no motor during coast")
	sound.set_muted(true)
	_require(not sound._pad.playing and not sound._nav.playing, "local mute is immediate")
	sound.set_muted(false)
	_advance(sound)
	_require(sound._pad.playing and not sound._motor.playing, "unmute resumes pad only")
	AudioServer.set_bus_mute(0, true)
	_advance(sound)
	_require(not sound._pad.playing, "honors global mute without modifying it")
	AudioServer.set_bus_mute(0, false)
	sound.set_host_sound_enabled(false)
	_advance(sound)
	_require(not sound._pad.playing, "honors host soundEnabled")
	sound.set_host_sound_enabled(true)
	sound.set_thrust(.7)
	_advance(sound)
	sound.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	_require(not sound._pad.playing and not sound._motor.playing, "backgrounding stops players immediately")
	sound.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	_advance(sound)
	_require(sound._pad.playing and not sound._motor.playing, "application resumes without stale boost")
	sound.set_thrust(.7)
	_advance(sound)
	sound.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	_require(not sound._pad.playing and not sound._motor.playing, "focus loss stops players immediately")
	sound.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	_advance(sound)
	_require(not sound._pad.playing, "resume notification alone cannot defeat focus loss")
	sound.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	_advance(sound)
	_require(sound._pad.playing and not sound._motor.playing, "focus returns without stale boost")
	for i in 30:
		sound.set_flight_active(false)
		_require(not sound._pad.playing and not sound._motor.playing and not sound._nav.playing, "leaving cockpit stops all players %s" % i)
		# Let the mixer consume this stop before the next simulated scene exists.
		await create_timer(0.045).timeout
		sound.set_flight_active(true)
		sound.set_thrust(.5)
		_advance(sound)
		_require(sound._pad.playing and sound._motor.playing and sound.get_child_count() == 3, "no added player per return %s" % i)
		await create_timer(0.045).timeout
	var playing_pad: AudioStreamPlayer = sound._pad
	var playing_motor: AudioStreamPlayer = sound._motor
	root.remove_child(sound)
	_require(not playing_pad.playing and not playing_motor.playing, "scene remove reliably ends all audio")
	sound.free()
	_require(not is_instance_valid(playing_pad) and not is_instance_valid(playing_motor), "players released with scene")
	await create_timer(0.30).timeout
	print("LUMO space audio: %d checks, %d failures." % [checks, failures])
	quit(failures)
