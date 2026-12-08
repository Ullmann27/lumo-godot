extends SceneTree
# Test the installed mixer with host and router launch settings.
var checks := 0
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _expect(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error("[SoundHostOption] " + label)

func _run() -> void:
	await process_frame
	var gs := root.get_node("GameSoundscape")
	var router := root.get_node("SceneRouter")
	var host := root.get_node("HostBridge")
	router.launch_options = {}
	host._options = {}
	gs.enter_route("games")
	_expect(gs.host_sound_enabled, "absent option defaults to enabled")
	for entry in [[false, false], ["false", false], [" OFF ", false], ["0", false],
		[0, false], [0.0, false], [true, true], [" TRUE ", true], ["yes", true],
		[1, true], [1.0, true], ["invalid", false], [null, false], [[], false],
		[2, false], [{"value": true}, false], ["on", true]]:
		# Give the opposite value to begin, so errors cannot pass using stale state.
		host._options = {}
		router.launch_options = {"soundEnabled": not entry[1]}
		gs._refresh_settings()
		host._options = {"soundEnabled": entry[0]}
		gs._refresh_settings()
		var s: Dictionary = gs.debug_state()
		var label := "%s %s" % [type_string(typeof(entry[0])), str(entry[0])]
		_expect(gs.host_sound_enabled == entry[1], "canonical host flag: " + label)
		_expect(s.silenced == not entry[1], "mixer respects precedence: " + label)
		var deck_found := false
		for deck in s.ambience_decks:
			if deck.key == "playroom":
				deck_found = true
				_expect(deck.paused == not entry[1], "actual ambience deck matches: " + label)
		_expect(deck_found, "menu ambience deck retained: " + label)
	host._options = {}
	router.launch_options = {"soundEnabled": "no"}
	gs._refresh_settings()
	_expect(not gs.host_sound_enabled, "standalone router false string mutes")
	router.launch_options = {}
	gs._refresh_settings()
	_expect(gs.host_sound_enabled, "removing launch flags restores default")
	# Fixture teardown; the separate strict shutdown investigation is unchanged.
	gs.release_audio()
	await create_timer(0.35).timeout
	print("[SoundHostOption] %s checks=%s" %
		["PASS" if failures == 0 else "FAIL", checks])
	quit(0 if failures == 0 else 1)
