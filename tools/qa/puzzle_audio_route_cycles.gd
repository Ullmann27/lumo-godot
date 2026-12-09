extends SceneTree
# Let actual scene switches and audio playback settle, without touching the
# AudioManager pool or the Soundscape decks from the test.
var checks := 0
var failures := 0
var emitted := 0

func _initialize() -> void:
	_run.call_deferred()

func _expect(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error("[PuzzleAudioRoute] " + label)

func _frames(count: int) -> void:
	for frame in count:
		await process_frame

func _run() -> void:
	root.size = Vector2i(640, 360)
	var router := root.get_node("SceneRouter")
	var audio := root.get_node("AudioManager")
	router.launch_options = {"childKey": "puzzle-audio-route-cycles"}
	audio.sfx_played.connect(func(name: String) -> void:
		if name == "puzzle_snap":
			emitted += 1)
	for index in 30:
		router.goto("puzzle")
		await _frames(8)
		var game := current_scene
		_expect(is_instance_valid(game) and game.scene_file_path.ends_with("/puzzle_world.tscn"),
			"entered actual puzzle route %s" % index)
		if not is_instance_valid(game) or not game.has_method("_apply_drop"):
			quit(1)
			return
		var stage: WeakRef = weakref(game)
		game.start()
		await _frames(3)
		var before := emitted
		game._apply_drop(0, game.model.target(0))
		_expect(game.model.placed() == 1 and emitted == before + 1,
			"one snapped piece and one snap event %s" % index)
		_expect(audio._pool.size() == 6 and audio._pool.any(func(voice): return voice.playing),
			"bounded mixer and live playback %s" % index)
		game._leave()
		await _frames(8)
		_expect(stage.get_ref() == null, "previous puzzle scene released %s" % index)
		_expect(router.current_scene_id == "games" and is_instance_valid(current_scene)
			and stage.get_ref() == null, "real games menu return %s" % index)
		await create_timer(0.65).timeout
		_expect(not audio._pool.any(func(voice): return voice.playing),
			"one-shots naturally settle %s" % index)
		_expect(audio._samples.get("puzzle_snap", []).size() == 3,
			"exactly three cached puzzle variants %s" % index)
	print("[PuzzleAudioRoute] %s checks=%s snaps=%s" %
		["PASS" if failures == 0 else "FAIL", checks, emitted])
	quit(0 if failures == 0 else 1)
