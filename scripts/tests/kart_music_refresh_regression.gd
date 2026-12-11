extends SceneTree
## Native KartAudio regression with real imported Ogg masters and mixer PCM.
## Run with Godot 4.6.3 --headless --audio-driver Dummy. No race meshes required.
## The owning scene persists volumes: this test exercises its ConfigFile handoff,
## while kart_audio_regression.gd retains the complete garage/save/reopen gate.

const AUDIO = preload("res://scripts/games/kart_audio.gd")
const CATALOG = preload("res://scripts/games/kart_catalog.gd")
const THEME_KEYS: Array[String] = ["coast", "forest", "mountain", "neon"]
const CAPTURE_SECONDS: float = 0.18
const MIXER_DEADLINE_MSEC: int = 3000

var failures: Array[String] = []
var checks: int = 0
var audio: AUDIO
var capture: AudioEffectCapture
var capture_effect_index: int = -1
var metrics: Dictionary = {}
var restored_preferences_path: String = ""


func _initialize() -> void:
	_run.call_deferred()


func check(value: bool, description: String) -> void:
	checks += 1
	if not value:
		failures.append(description)
		printerr("[KartMusicRefresh] FAIL: " + description)


func _wall_wait(milliseconds: int) -> void:
	var deadline: int = Time.get_ticks_msec() + milliseconds
	while Time.get_ticks_msec() < deadline:
		await process_frame


func _sample(label: String, drain_msec: int = 100) -> Dictionary:
	# Drain frames already queued by the audio thread before observing a new gate.
	await _wall_wait(drain_msec)
	capture.clear_buffer()
	var requested: int = roundi(AudioServer.get_mix_rate() * CAPTURE_SECONDS)
	var deadline: int = Time.get_ticks_msec() + MIXER_DEADLINE_MSEC
	while capture.get_frames_available() < requested and Time.get_ticks_msec() < deadline:
		await process_frame
	var frames: PackedVector2Array = capture.get_buffer(mini(requested, capture.get_frames_available()))
	var energy: float = 0.0
	var peak: float = 0.0
	for frame: Vector2 in frames:
		energy += frame.length_squared()
		peak = maxf(peak, maxf(absf(frame.x), absf(frame.y)))
	var result: Dictionary = {
		"frames": frames.size(),
		"rms": sqrt(energy / maxf(1.0, float(frames.size()) * 2.0)),
		"peak": peak,
	}
	metrics[label] = result
	check(frames.size() >= requested, "native audio frames captured: " + label)
	check(peak < 0.80, "mixer retains headroom: " + label)
	return result


func _playing_music_count() -> int:
	var count: int = 0
	for player: AudioStreamPlayer in audio._music:
		if player.playing:
			count += 1
	return count


func _active_music() -> AudioStreamPlayer:
	return audio._music[audio._active]


func _assert_song(slot: String, label: String) -> void:
	var stream: AudioStreamOggVorbis = _active_music().stream as AudioStreamOggVorbis
	check(stream != null, "real Ogg resource selected: " + label)
	if stream == null:
		return
	check(stream.resource_path == "res://assets/audio/kart/music_refresh/%s.ogg" % slot,
		"correct packaged music master: " + label)
	check(stream.loop and stream.get_length() > 55.0,
		"complete authored loop longer than 55 seconds: " + label)


func _check_catalog_routes() -> void:
	check(CATALOG.TRACKS.size() >= 18, "current complete race-course catalog is exercised")
	var seen: Dictionary = {}
	for entry: Dictionary in CATALOG.TRACKS:
		var id: String = str(entry.id)
		check(not seen.has(id), "course ID is unique: " + id)
		seen[id] = true
		check(AUDIO.MUSIC_THEMES.has(id), "course has an explicit music theme: " + id)
		audio.play_track(id)
		_assert_song(str(AUDIO.MUSIC_THEMES.get(id, "missing")), id)
	for id: String in AUDIO.PARCOURS_MUSIC:
		check(AUDIO.MUSIC_THEMES.has(id), "adventure course has an explicit theme: " + id)
		audio.play_track(id)
		_assert_song(str(AUDIO.MUSIC_THEMES.get(id, "missing")), id)
	check(AUDIO.PARCOURS_MUSIC.size() == 3, "all three adventure-course music routes exercised")


func _check_all_masters() -> void:
	var paths: Dictionary = {}
	var representatives: Array[String] = ["sonnenhafen", "zauberwald", "bergwelt", "holo_city"]
	for index: int in representatives.size():
		var id: String = representatives[index]
		audio.play_track(id)
		await _wall_wait(500)
		_assert_song(THEME_KEYS[index], id)
		var path: String = _active_music().stream.resource_path
		check(not paths.has(path), "each racing theme has a different complete recording: " + id)
		paths[path] = true
		check(_playing_music_count() == 1, "crossfade retires the previous music voice: " + id)
		var sound: Dictionary = await _sample("master_" + THEME_KEYS[index])
		check(float(sound.rms) > 0.001, "master reaches the actual native mixer: " + id)
	check(paths.size() == 4, "four racing masters are all audible and distinct resources")


func _check_phrase_continuity() -> void:
	audio.play_track("sonnenhafen")
	await _wall_wait(550)
	var voice: AudioStreamPlayer = _active_music()
	var position: float = voice.get_playback_position()
	for id: String in ["winter_sprint", "windwerk_3000", "candy_cloud", "wolkenwerkstatt"]:
		audio.play_track(id)
		check(_active_music() == voice, "same-theme course retains the existing player: " + id)
		check(_playing_music_count() == 1, "same-theme course creates no parallel musical copy: " + id)
		check(voice.get_playback_position() >= position - 0.01, "same-theme change preserves musical phrase: " + id)
	check((await _sample("shared_theme")).rms > 0.001, "shared-theme phrase remains audible")


func _check_jungle_sections() -> void:
	audio.play_track(AUDIO.JUNGLE_ID)
	await _wall_wait(550)
	var voice: AudioStreamPlayer = _active_music()
	var phase: float = voice.get_playback_position()
	var full_level: float = voice.volume_db
	audio.update_course_state(1.0 / 60.0, 1250.0, 3600.0, false, false, Vector3.ZERO)
	check(audio._current == AUDIO.JUNGLE_ID + "/calm", "jungle calm section selected from actual course distance")
	check(_active_music() == voice and _playing_music_count() == 1, "jungle calm keeps one musical timeline")
	check(is_equal_approx(voice.volume_db, full_level - 3.0), "jungle calm lowers music by exactly three dB")
	check(voice.get_playback_position() >= phase - 0.01, "jungle calm does not restart the composition")
	audio.update_course_state(1.0 / 60.0, 1700.0, 3600.0, true, false, Vector3.ZERO)
	check(audio._current == AUDIO.JUNGLE_ID + "/final", "final-lap course state retains the configured racing theme")
	check(_active_music() == voice and _playing_music_count() == 1, "final lap keeps one musical timeline")
	check(is_equal_approx(voice.volume_db, full_level), "normal racing level returns after calm section")


func _check_reference_sections() -> void:
	var world := Node.new()
	root.add_child(world)
	audio.play_track("tiefenrausch")
	await _wall_wait(550)
	_assert_song("mountain", "Tiefenrausch daylight")
	check(audio.update_reference_course(world).is_empty(), "world without portal state keeps its current score")
	world.set_meta(AUDIO.REFERENCE_LIGHTING.STATE_META, {"weight": 0.80})
	var outside: AudioStreamPlayer = _active_music()
	var outside_path: String = outside.stream.resource_path
	var phase: float = outside.get_playback_position()
	check(audio.update_reference_course(world) == "tiefenrausch/cavern",
		"actual dark portal state selects the cavern score")
	_assert_song("neon", "Tiefenrausch cavern")
	var cavern: AudioStreamPlayer = _active_music()
	check(cavern != outside and cavern.stream.resource_path != outside_path,
		"cavern transition changes the actual recording, not only its catalog alias")
	check(absf(cavern.get_playback_position() - phase) < 0.15,
		"cavern transition starts at the running musical phase")
	await _wall_wait(180)
	audio.set_paused(true)
	var frozen_db: float = cavern.volume_db
	var frozen_phase: float = cavern.get_playback_position()
	world.set_meta(AUDIO.REFERENCE_LIGHTING.STATE_META, {"weight": 0.0})
	check(audio.update_reference_course(world).is_empty() and _active_music() == cavern,
		"paused reference course does not select another recording")
	check((await _sample("cavern_crossfade_paused")).peak < 0.0001,
		"pausing during the cavern crossfade silences actual PCM")
	await _wall_wait(1300)
	check(is_equal_approx(cavern.volume_db, frozen_db),
		"paused portal crossfade keeps its actual gain")
	check(absf(cavern.get_playback_position() - frozen_phase) < 0.15,
		"paused portal crossfade keeps its musical phase")
	audio.set_paused(false)
	await _wall_wait(1250)
	check(_playing_music_count() == 1, "resumed portal crossfade retires the previous voice")
	check((await _sample("cavern_resumed")).rms > 0.001,
		"cavern composition reaches the actual native mixer")
	for weight: float in [0.38, 0.40, 0.50, 0.60, 0.62]:
		world.set_meta(AUDIO.REFERENCE_LIGHTING.STATE_META, {"weight": weight})
		check(audio.update_reference_course(world).is_empty() and _active_music() == cavern,
			"portal hysteresis keeps one score at weight %.2f" % weight)
	world.set_meta(AUDIO.REFERENCE_LIGHTING.STATE_META, {"weight": 0.0})
	phase = cavern.get_playback_position()
	check(audio.update_reference_course(world) == "tiefenrausch",
		"actual daylight portal state restores the outside score")
	_assert_song("mountain", "Tiefenrausch daylight return")
	check(absf(_active_music().get_playback_position() - phase) < 0.15,
		"daylight transition preserves the running musical phase")
	await _wall_wait(1250)
	check(_playing_music_count() == 1, "daylight return leaves one playing score")
	check((await _sample("daylight_restored")).rms > 0.001,
		"restored daylight composition reaches the native mixer")
	audio.play_track("apex_lagune")
	world.set_meta(AUDIO.REFERENCE_LIGHTING.STATE_META, {"weight": 1.0})
	check(audio.update_reference_course(world).is_empty() and audio._current == "apex_lagune",
		"portal music state cannot change another course")
	_assert_song("coast", "Apex stays on its course theme")
	world.queue_free()
	await process_frame


func _check_gates() -> void:
	audio.play_track("bergwelt")
	audio.play_track("holo_city")
	audio.play_menu()
	var menu := _active_music()
	audio.play_menu()
	_assert_song("menu", "garage soundtrack")
	await _wall_wait(550)
	check(_playing_music_count() == 1 and _active_music() == menu,
		"return to garage leaves only one menu loop, without a restart")
	check((await _sample("garage_audible")).rms > 0.001, "garage reaches the native mixer")
	audio.set_volumes(0.0, 1.0)
	check((await _sample("garage_music_zero")).peak < 0.0001, "garage respects the music slider")
	audio.set_volumes(1.0, 1.0)
	check((await _sample("garage_music_restored")).rms > 0.001, "garage music resumes")
	audio.play_track("sonnenhafen")
	await _wall_wait(550)
	for gate: String in ["mute", "pause", "focus", "background"]:
		match gate:
			"mute": audio.set_muted(true)
			"pause": audio.set_paused(true)
			"focus": audio._notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
			"background": audio._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
		check((await _sample(gate + "_silent")).peak < 0.0001, "native music is silent during " + gate)
		match gate:
			"mute": audio.set_muted(false)
			"pause": audio.set_paused(false)
			"focus": audio._notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_IN)
			"background": audio._notification(Node.NOTIFICATION_APPLICATION_RESUMED)
		check((await _sample(gate + "_resumed")).rms > 0.001, "native music resumes after " + gate)
	# The previous music voice must not survive a cancelled crossfade at its old
	# level when the child moves the music slider to zero.
	audio.play_track("holo_city")
	await _wall_wait(90)
	audio.set_volumes(0.0, 1.0)
	check(_playing_music_count() <= 1, "volume change retires the old crossfade voice")
	check((await _sample("zero_during_crossfade")).peak < 0.0001,
		"music slider zero silences both sides of an interrupted crossfade")
	check(is_equal_approx(audio.music_volume, 0.0) and is_equal_approx(audio.effects_volume, 1.0),
		"music silence leaves the child's effects setting intact")
	audio.effect("collision")
	check((await _sample("effect_with_music_zero", 0)).rms > 0.0001,
		"effects remain independently audible with music at zero")
	audio.set_volumes(0.0, 0.0)
	check((await _sample("both_sliders_zero")).peak < 0.0001, "both zero sliders silence the real mixed output")
	audio.set_volumes(0.5, 0.0)
	check((await _sample("music_restored_effects_zero")).rms > 0.001,
		"restoring music does not require enabling effects")
	check(is_equal_approx(_active_music().volume_db, AUDIO.MUSIC_DB + linear_to_db(0.5)),
		"restored half-volume is applied to the live music player")


func _check_selected_track_recovery() -> void:
	audio.play_track("dino_schlucht")
	await _wall_wait(550)
	audio.set_muted(true)
	_active_music().stop()
	audio.play_track("dino_schlucht")
	check(_playing_music_count() == 0, "a stopped deck never restarts while muted")
	audio.set_muted(false)
	_assert_song("forest", "recovered dinosaur race soundtrack")
	check(_playing_music_count() == 1, "released gate restarts exactly one stopped deck")
	check((await _sample("stopped_score_recovered")).rms > 0.001, "recovered race music reaches mixer")


func _check_preferences_and_reentry() -> void:
	restored_preferences_path = "user://kart_music_refresh_%d.cfg" % OS.get_process_id()
	var saved: ConfigFile = ConfigFile.new()
	saved.set_value("audio", "music", 0.35)
	saved.set_value("audio", "effects", 0.60)
	check(saved.save(restored_preferences_path) == OK, "isolated owner preferences saved to an actual file")
	var restored: ConfigFile = ConfigFile.new()
	check(restored.load(restored_preferences_path) == OK, "owner volume preferences read back from disk")
	audio.set_volumes(float(restored.get_value("audio", "music")), float(restored.get_value("audio", "effects")))
	audio.play_track("bergwelt")
	await _wall_wait(550)
	check(is_equal_approx(audio.music_volume, 0.35) and is_equal_approx(audio.effects_volume, 0.60),
		"restored owner settings reach the production audio controller")
	check(is_equal_approx(_active_music().volume_db, AUDIO.MUSIC_DB + linear_to_db(0.35)),
		"restored owner music volume controls the actual playing stream")
	root.remove_child(audio)
	check(audio._fade == null and audio._streams.is_empty(), "detaching releases crossfade and stream cache")
	for player: AudioStreamPlayer in audio._music + audio._effects:
		check(not player.playing and player.stream == null, "detaching releases playing music/effect resource")
	check((await _sample("detached")).peak < 0.0001, "detached audio node leaves the native mixer silent")
	root.add_child(audio)
	audio.play_menu()
	_assert_song("menu", "re-entered menu soundtrack")
	check(_playing_music_count() == 1, "re-entered menu starts one loop")
	check((await _sample("reentered_menu")).rms > 0.001, "re-entered menu reaches the mixer")
	audio.play_track("bergwelt")
	_assert_song("mountain", "same instance re-entered race")
	await _wall_wait(550)
	check(_playing_music_count() == 1, "same audio instance restarts one music voice after re-entry")
	check(is_equal_approx(_active_music().volume_db, AUDIO.MUSIC_DB + linear_to_db(0.35)),
		"scene re-entry preserves owner-restored volume")
	check((await _sample("reentered")).rms > 0.001, "re-entered controller produces real music PCM again")
	DirAccess.remove_absolute(restored_preferences_path)
	restored_preferences_path = ""


func _run() -> void:
	capture = AudioEffectCapture.new()
	capture.buffer_length = 0.6
	capture_effect_index = AudioServer.get_bus_effect_count(0)
	AudioServer.add_bus_effect(0, capture)
	audio = AUDIO.new()
	root.add_child(audio)
	audio.set_muted(false)
	audio.set_paused(false)
	audio.set_volumes(1.0, 1.0)
	await process_frame
	_check_catalog_routes()
	await _check_all_masters()
	await _check_phrase_continuity()
	await _check_jungle_sections()
	await _check_reference_sections()
	await _check_gates()
	await _check_selected_track_recovery()
	await _check_preferences_and_reentry()
	audio.queue_free()
	audio = null
	await process_frame
	await process_frame
	AudioServer.remove_bus_effect(0, capture_effect_index)
	capture = null
	# The native mixer retires stopped playback handles on its own thread.
	# Let the final music buffers drain before SceneTree/Resource teardown.
	await create_timer(0.15).timeout
	print("[KartMusicRefresh] measurements=" + JSON.stringify(metrics))
	print("[KartMusicRefresh] %s checks=%d courses=%d parcours=%d failures=%d" % [
		"PASS" if failures.is_empty() else "FAIL", checks, CATALOG.TRACKS.size(),
		AUDIO.PARCOURS_MUSIC.size(), failures.size(),
	])
	quit(0 if failures.is_empty() else 1)

