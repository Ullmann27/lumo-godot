extends SceneTree
## Checks real GameSoundscape behaviour using isolated assets and no global state.
var failed := 0
var checks := 0

func _initialize() -> void:
	call_deferred("_run")

func _require(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failed += 1
		printerr("FAIL: ", label)

func _run() -> void:
	var sound: Node = root.get_node("GameSoundscape")
	sound.enter_route("learning")
	_require(sound.debug_state().music == "learning", "existing learning music enters")
	sound.enter_route("unknown_fixture_route")
	_require(sound.debug_state().music == "learning", "unrelated unregistered route preserves existing fallback")
	sound.enter_route("expedition")
	_require(sound.is_own_audio_route(), "space cockpit owns its audio")
	_require(sound.debug_state().music == "" and sound.debug_state().ambience == "", "expedition never inherits other music")
	for i in 12:
		sound.step(.15)
	for slot in sound.debug_state().music_decks:
		_require(not slot.playing, "previous music fades to complete stop")
	sound.enter_route("learning")
	_require(sound.debug_state().music == "learning", "leaving space restores proper learning music")
	sound.enter_route("kart")
	_require(sound.is_own_audio_route() and sound.debug_state().music == "", "kart remains independent")
	sound.enter_route("home")
	_require(sound.debug_state().music == "", "home stays silent")
	for i in 12:
		sound.step(.15)
	await create_timer(.14).timeout
	print("LUMO space soundscape route: %d checks, %d failures." % [checks, failed])
	quit(failed)
