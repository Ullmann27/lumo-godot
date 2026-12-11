extends SceneTree
# Tests real scene-to-audio and destination wiring, not playback by ear.
const EXPEDITION := preload("res://scenes/learning/space_expedition.tscn")
var checks := 0
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("[Native space audio] FAIL: " + message)

func _advance(scene: Node, audio: Node, frames: int = 12) -> void:
	for _frame in frames:
		scene._process(0.05)
		audio._process(0.05)

func _run() -> void:
	AudioServer.set_bus_mute(0, false)
	var router := root.get_node("SceneRouter")
	router.launch_options = {"reduceAnimations": true, "soundEnabled": true}
	var scene := EXPEDITION.instantiate()
	root.add_child(scene)
	await process_frame
	var audio := scene.get_node_or_null("SpaceAudio")
	_check(audio != null and audio.get_child_count() == 3, "real cockpit owns exactly three audio layers")
	if audio == null:
		quit(1)
		return
	_advance(scene, audio)
	_check(audio._pad.playing and not audio._motor.playing, "ready cockpit plays only the restrained background")
	scene.throttle.button_down.emit()
	_advance(scene, audio, 5)
	_check(audio._pad.playing and audio._motor.playing, "thrust button starts native cabin feedback")
	scene.throttle.button_up.emit()
	_advance(scene, audio, 14)
	_check(not audio._motor.playing, "release does not play motor merely because ship was moving")
	scene._toggle_atlas()
	_advance(scene, audio, 2)
	_check(not audio._pad.playing and not audio._motor.playing, "Atlas silences cockpit audio")
	var moon_button := scene.atlas.find_child("SolarDestination9", true, false) as Button
	_check(moon_button != null, "real Atlas includes Moon")
	if moon_button != null:
		moon_button.pressed.emit()
		_check(scene.beacon_target == 9 and audio._nav.playing, "Moon selection sets actual own beacon and cue plays once")
		_advance(scene, audio, 4)
		_check(audio._pad.playing, "closing Atlas by selection resumes cockpit background")
	scene.play_film("earth_day")
	_advance(scene, audio, 2)
	_check(scene.video.is_playing() and not audio._pad.playing and not audio._nav.playing, "original local film owns sound, never mixed with pad or cue")
	scene.close_films()
	_advance(scene, audio, 6)
	_check(audio._pad.playing and scene.beacon_target == 9, "return restores both cabin and Moon beacon")
	scene._toggle_atlas()
	scene.mission_button.pressed.emit()
	_advance(scene, audio, 2)
	_check(is_instance_valid(scene.gravity_lab) and not audio._pad.playing, "Schwerkraft-Labor does not inherit cockpit sound")
	scene.gravity_lab.back_button.pressed.emit()
	scene._toggle_atlas()
	_advance(scene, audio, 6)
	_check(audio._pad.playing and scene.beacon_target == 9, "return from lab restores original cabin and beacon")
	audio.set_host_sound_enabled(false)
	_advance(scene, audio, 6)
	_check(not audio._pad.playing and not audio._nav.playing, "muted host remains silent even with live cockpit")
	scene.queue_free()
	await process_frame
	_check(not is_instance_valid(audio), "scene removal frees its actual mixer")
	await create_timer(0.30).timeout
	print("[Native space audio] checks=%d failures=%d" % [checks, failures])
	quit(1 if failures else 0)
