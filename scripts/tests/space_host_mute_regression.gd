extends SceneTree
# Node-level film gain and playback checks. This is not a listening test.
const SCENE := preload("res://scenes/learning/space_expedition.tscn")
var checks := 0
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("[Space host sound] FAIL: " + message)


func _run() -> void:
	var router := root.get_node("SceneRouter")
	for sample in [[false, false], ["false", false], ["  OFF ", false], [0, false], [true, true], ["yes", true]]:
		var variant: Variant = sample[0]
		var enabled: bool = sample[1]
		router.launch_options = {"reduceAnimations": true, "soundEnabled": variant}
		var scene := SCENE.instantiate()
		root.add_child(scene)
		await process_frame
		_check(scene.video != null, "scene builds all players: " + str(variant))
		if scene.video == null:
			scene.queue_free()
			await process_frame
			continue
		var mixer := scene.get_node("SpaceAudio")
		scene.arrival_clock = -1.0
		scene._process(0.1)
		mixer._process(0.2)
		_check(mixer._pad.playing == enabled, "cockpit: " + str(variant))
		scene.play_film("earth_day")
		await process_frame
		var video: VideoStreamPlayer = scene.video
		_check(video.is_playing(), "Earth film stays playable: " + str(variant))
		_check((video.volume_db > -10.0) == enabled, "film gain: " + str(variant))
		var stream: VideoStream = video.stream
		scene.close_films()
		_check(scene.begin_launch_preview(stream, scene.camera.transform), "start preview opens: " + str(variant))
		_check((scene.launch.volume_db > -10.0) == enabled, "start preview gain: " + str(variant))
		scene.queue_free()
		await process_frame
	print("[Space host sound] checks=%d failures=%d" % [checks, failures])
	quit(1 if failures else 0)
