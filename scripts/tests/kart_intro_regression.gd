extends SceneTree
## Real packaged media, owning viewport, pause/input and menu handoff.
## A contact-sheet argument requires an actual renderer and four decoded shots.
## Headless contract-only execution never claims a rendered-media or host pass.

const GAME := "res://scenes/games/kart_island.tscn"
var checks := 0
var failures: Array[String] = []
var decoded_frames := 0
var pictures: Array[Dictionary] = []
var output := ""
var require_render := false
var original_router_options: Dictionary
var original_host_options: Dictionary


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		failures.append(label)
		push_error("[KartIntro] " + label)
	return ok


func _game(mode: String, options: Dictionary = {}) -> Variant:
	var launch := {"soundEnabled": true, "reduceAnimations": false, "childKey": "kart-intro-regression"}
	launch.merge(options, true)
	SceneRouter.launch_options = launch.duplicate(true)
	HostBridge._options = launch.duplicate(true)
	var game = load(GAME).instantiate()
	game.intro_mode = mode
	root.add_child(game)
	await process_frame
	await process_frame
	return game


func _drop(game) -> void:
	if is_instance_valid(game):
		game.abandoned = true
		game.queue_free()
	for frame in range(4): await process_frame


func _until_action(intro, seconds: float, timeout_ms: int = 60000) -> bool:
	var deadline := Time.get_ticks_msec() + timeout_ms
	while Time.get_ticks_msec() < deadline:
		if not is_instance_valid(intro) or intro.leaving or not is_instance_valid(intro.film):
			return false
		if intro.sequence.phase == &"action" and intro.film.stream_position >= seconds:
			return true
		await process_frame
	return false


func _until_gone(game) -> bool:
	var deadline := Time.get_ticks_msec() + 5000
	while is_instance_valid(game.intro) and Time.get_ticks_msec() < deadline:
		await process_frame
	return not is_instance_valid(game.intro)


func _black_frame() -> bool:
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	if image == null or image.is_empty(): return false
	for y in range(0, image.get_height(), 8):
		for x in range(0, image.get_width(), 8):
			var pixel := image.get_pixel(x, y)
			if maxf(pixel.r, maxf(pixel.g, pixel.b)) > 0.005:
				return false
	return true


func _pause_contract(intro, audio) -> void:
	intro._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	audio._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	var frozen := [intro.sequence.phase, intro.sequence.phase_time, intro.sequence.action_time]
	for frame in range(4): await process_frame
	_check([intro.sequence.phase, intro.sequence.phase_time, intro.sequence.action_time] == frozen,
		"application focus loss freezes all presentation clocks")
	_check(audio._blocked() and intro.film.paused, "application focus loss pauses picture and sound")
	intro._notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	audio._notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	intro._notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	audio._notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	_check(audio._blocked() and intro.film.paused, "restoring application focus does not clear a separate window pause")
	intro._notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_IN)
	audio._notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_IN)
	await process_frame
	_check(not audio._blocked() and not intro.film.paused, "matching focus resumes the same presentation")
	paused = true
	await process_frame
	frozen = [intro.sequence.phase, intro.sequence.phase_time, intro.sequence.action_time]
	for frame in range(3): await process_frame
	_check([intro.sequence.phase, intro.sequence.phase_time, intro.sequence.action_time] == frozen,
		"global tree pause freezes the opening clock")
	_check(audio._blocked() and intro.film.paused, "always-processing audio still observes global tree pause")
	paused = false
	await process_frame
	audio.set_muted(true)
	intro._apply_media_state()
	_check(is_zero_approx(intro.film.volume), "mute silences the actual movie stream")
	audio.set_muted(false)
	audio.set_volumes(1.0, 0.0)
	intro._apply_media_state()
	_check(is_zero_approx(intro.film.volume), "effects preference controls the original recorded motor soundtrack")
	audio.set_volumes(1.0, 1.0)
	intro._apply_media_state()


func _run() -> void:
	original_router_options = SceneRouter.launch_options.duplicate(true)
	original_host_options = HostBridge._options.duplicate(true)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="): output = arg.trim_prefix("--output=")
		elif not arg.begins_with("--") and output.is_empty(): output = arg
	require_render = not output.is_empty()
	if not _check(not require_render or DisplayServer.get_name() != "headless",
		"requested decoded-film contact sheet requires an actual renderer"):
		await _finish()
		return
	root.size = Vector2i(1280, 720)
	var plain = await _game("auto")
	_check(plain.menu_active and is_instance_valid(plain.garage), "automatic script entry shows the actual menu")
	_check(not is_instance_valid(plain.intro), "ordinary script checks do not trigger a movie")
	await _drop(plain)
	for options in [{"kartOpeningFilm": false}, {"reduceAnimations": true}]:
		var quiet = await _game("force", options)
		_check(not is_instance_valid(quiet.intro) and not is_instance_valid(quiet._intro_layer),
			"explicit opt-out and reduced motion take precedence over internal force")
		await _drop(quiet)
	var game = await _game("force")
	if not _check(is_instance_valid(game.intro), "first Kart entry creates its owned opening"):
		await _drop(game)
		await _finish()
		return
	var intro = game.intro
	_check(intro.get_parent() == game._intro_layer and not game.safe_ui.is_ancestor_of(intro),
		"full-viewport presentation is outside the inset gameplay safe area")
	_check(intro.sequence.phase == &"black", "the actual first opening phase is black")
	_check(intro.mouse_filter == Control.MOUSE_FILTER_STOP, "opening consumes touches above the menu")
	if not _check(intro.media_ready and is_instance_valid(intro.film) and intro.film.stream.resource_path == intro.OPENING_PATH,
		"the real packaged 18-second action film exists and has the required duration"):
		await _drop(game)
		await _finish()
		return
	_check(not intro.film.is_playing(), "decoder playback does not precede black, logo and black hold")
	var previous_safe_visible: bool = game.safe_ui.visible
	game.safe_ui.hide()
	_check(intro.is_visible_in_tree(), "hidden gameplay safe area cannot hide the black owner")
	if require_render: _check(await _black_frame(), "the initial rendered viewport is black through every sampled edge")
	game.safe_ui.visible = previous_safe_visible
	await _pause_contract(intro, game.kart_audio)
	var phase_deadline := Time.get_ticks_msec() + 30000
	var black_started_ms := -1
	var black_ended_ms := -1
	var checked_phases := {}
	while intro.sequence.phase != &"action" and Time.get_ticks_msec() < phase_deadline:
		if intro.sequence.phase == &"pause" and black_started_ms < 0:
			black_started_ms = Time.get_ticks_msec()
			if require_render: _check(await _black_frame(), "logo is followed by an actual full black frame")
		if not checked_phases.has(intro.sequence.phase):
			checked_phases[intro.sequence.phase] = true
			_check(not intro.request_skip(), "input cannot skip pre-action presentation")
		await process_frame
	black_ended_ms = Time.get_ticks_msec()
	_check(intro.sequence.phase == &"action" and black_started_ms >= 0, "logo and black hold precede action")
	_check(black_ended_ms - black_started_ms >= 2900, "observed black hold lasts three seconds within frame scheduling tolerance")
	_check(intro.film.is_playing(), "the actual decoder starts in the action phase")
	game._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	_check(not intro.leaving, "Back before six action seconds keeps the presentation")
	var sheet := Image.create(1920, 1080, false, Image.FORMAT_RGBA8)
	if require_render:
		for cue in [0.3, 6.3, 12.3, 16.8]:
			if not _check(await _until_action(intro, cue), "actual player reaches requested decoded shot"):
				break
			await RenderingServer.frame_post_draw
			var image: Image = root.get_texture().get_image()
			if not _check(image != null and not image.is_empty(), "actual decoded viewport image exists"):
				break
			var texture: Texture2D = intro.film.get_video_texture()
			var decoded: Image = texture.get_image() if texture != null else null
			if not _check(decoded != null and not decoded.is_empty() and decoded.get_size() == Vector2i(1280, 720),
				"the actual video texture contains a decoded 1280x720 frame"):
				break
			_check(_has_picture_detail(decoded), "actual movie frame is not a uniform blank surface")
			print("[KartIntro] Dekodiertes Filmbild ", decoded_frames, " bei ", intro.film.stream_position)
			pictures.append({"playback_seconds": intro.film.stream_position,
				"sha256": _image_hash(decoded), "viewport_sha256": _image_hash(image)})
			image.resize(960, 540)
			image.convert(Image.FORMAT_RGBA8)
			sheet.blit_rect(image, Rect2i(0, 0, 960, 540), Vector2i((decoded_frames % 2) * 960, (decoded_frames / 2) * 540))
			decoded_frames += 1
		_check(decoded_frames == 4, "all four decoded shots cover all three original sections")
		var identities := {}
		for picture in pictures: identities[picture.sha256] = true
		_check(identities.size() == 4, "four decoded shots are not duplicate frozen images")
	else:
		_check(await _until_action(intro, 6.0), "actual playback reaches the skip gate")
	var original_ready: Callable = intro.menu_is_ready
	intro.menu_is_ready = func() -> bool: return false
	var tap := InputEventScreenTouch.new()
	tap.pressed = true
	intro._gui_input(tap)
	_check(intro.leaving and intro.mouse_filter == Control.MOUSE_FILTER_STOP,
		"accepted skip keeps ownership until the menu is actually ready")
	for frame in range(4): await process_frame
	_check(intro.sequence.phase == &"menu_wait" and intro.modulate.a == 1.0,
		"unready menu is not exposed by a timer")
	intro.show_handoff_error("Die Spielstände konnten nicht sicher gespeichert werden.")
	var actual_error: String = intro._menu_notice.text
	intro._menu_wait_seconds = 31.0
	intro._process(1.0 / 60.0)
	_check(intro._menu_notice.text == actual_error and intro._return_button.visible,
		"a real save failure remains above the cover despite readiness timeout")
	intro.menu_is_ready = original_ready
	_check(await _until_gone(game), "menu crossfade completes and frees the intro")
	await process_frame
	_check(not is_instance_valid(game._intro_layer), "completed opening leaves no black layer")
	_check(game.menu_active and game.garage.is_visible_in_tree(), "the actual menu is visible after handoff")
	game._show_garage()
	_check(not is_instance_valid(game.intro), "returning to the garage does not replay the movie")
	await _drop(game)
	var back_game = await _game("force")
	if _check(is_instance_valid(back_game.intro), "separate Back-entry fixture opens"):
		if _check(await _until_action(back_game.intro, 6.0), "Back fixture reaches six real action seconds"):
			back_game._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
			_check(back_game.intro.leaving and back_game.menu_active, "Back at the gate leaves only the opening")
			_check(await _until_gone(back_game), "Back handoff removes the owned layer")
	await _drop(back_game)
	if require_render:
		DirAccess.make_dir_recursive_absolute(output.get_base_dir())
		_check(sheet.save_png(output) == OK, "save genuine four-frame contact sheet")
	await _finish()


func _has_picture_detail(image: Image) -> bool:
	var low := 1.0
	var high := 0.0
	for y in range(8, image.get_height(), 24):
		for x in range(8, image.get_width(), 24):
			var pixel := image.get_pixel(x, y)
			var level := (pixel.r + pixel.g + pixel.b) / 3.0
			low = minf(low, level)
			high = maxf(high, level)
	return high - low > 0.08


func _image_hash(image: Image) -> String:
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(image.get_data())
	return hash.finish().hex_encode()


func _finish() -> void:
	paused = false
	SceneRouter.launch_options = original_router_options
	HostBridge._options = original_host_options
	var report := {"schema": "lumo.intro-runtime-regression/v2", "checks": checks,
		"failures": failures, "render_required": require_render, "decoded_frames": decoded_frames,
		"decoded_images": pictures, "host_accepted": false,
		"source_sha256": FileAccess.get_sha256("res://scripts/games/kart_intro.gd")}
	if not output.is_empty():
		var file := FileAccess.open(output + ".json", FileAccess.WRITE)
		if file == null: _check(false, "write actual intro evidence")
		else:
			file.store_string(JSON.stringify(report, "\t") + "\n")
			file.close()
	var soundscape := root.get_node_or_null("GameSoundscape")
	if soundscape != null and soundscape.has_method("release_audio"):
		soundscape.release_audio()
	await create_timer(0.2).timeout
	print("[KartIntro] ", "PASS" if failures.is_empty() else "FAIL", " checks=", checks,
		" decoded_frames=", decoded_frames, " host_accepted=false")
	quit(0 if failures.is_empty() else 1)
