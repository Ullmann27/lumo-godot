extends SceneTree
## Actual reference landing, preview region and production race route.
## Rendered screenshots are optional; headless mode does not imply a visual review.
const CATALOG = preload("res://scripts/games/kart_catalog.gd")
const TEARDOWN = preload("res://scripts/tests/helpers/kart_scene_teardown.gd")
const MARK := "[KartHubShowcase]"
var checks := 0
var failures := 0
var game
var output := OS.get_environment("LUMO_KART_HUB_PHOTOS")


func _initialize() -> void:
	call_deferred("_run")


func _check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		printerr(MARK, " FAIL: ", label)


func _frames(count: int = 5) -> void:
	for i in range(count):
		await process_frame


func _touch(control: Control) -> void:
	var pos := control.get_global_rect().get_center() * Vector2(root.size) / root.get_visible_rect().size
	for down in [true, false]:
		var tap := InputEventScreenTouch.new()
		tap.index = 0
		tap.pressed = down
		tap.position = pos
		Input.parse_input_event(tap)
		Input.flush_buffered_events()
		await process_frame
	await _frames()


func _photo(name: String) -> void:
	if output.is_empty() or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	_check(frame != null and not frame.is_empty() and frame.save_png(output.path_join(name + ".png")) == OK, "photo " + name)


func _run() -> void:
	var host = root.get_node("HostBridge")
	host._options = {"soundEnabled": false, "reduceAnimations": true}
	game = load("res://scenes/games/kart_island.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	game.lightweight = true
	await _frames(8)
	game.garage.setup.track = "zauberwald"
	game._show_reference_landing(true)
	await _frames()
	var matrix := [
		["cover-small", Vector2i(320, 568), 1.0, true, Rect2()],
		["cover", Vector2i(390, 844), 1.0, true, Rect2()],
		["fold", Vector2i(1812, 2176), 2.25, false, Rect2(7, 24, 7, 13)],
		["fold-quer", Vector2i(2176, 1812), 2.25, false, Rect2()],
		["phone-quer", Vector2i(640, 320), 1.0, false, Rect2(16, 32, 16, 48)],
		["desktop", Vector2i(1280, 720), 1.0, false, Rect2()],
	]
	for sample in matrix:
		var name: String = sample[0]
		host._options["displayDensity"] = sample[2]
		root.size = sample[1]
		await _frames()
		game._apply_safe_area(sample[4], Vector2(sample[1]))
		await _frames()
		var hub = game.reference_landing
		var stage: Panel = hub.find_child("LiveKartShowcase", true, false)
		var primary: Button = hub.find_child("Mode_race", true, false)
		var card: Panel = hub.find_child("StreckenHighlight", true, false)
		var photo: Button = hub.find_child("PlayFeaturedTrack", true, false)
		var title: Label = hub.find_child("SelectedCourseName", true, false)
		_check(stage != null and title != null and primary.get_parent() == card, name + " one distinct hero and action on the chosen course")
		if stage == null or title == null:
			continue
		var stage_rect := stage.get_global_rect()
		var course_rect := card.get_global_rect()
		var window: Rect2 = game.safe_ui.get_global_rect().grow(1)
		var stacked: bool = sample[3]
		_check(stacked == (stage_rect.end.y <= course_rect.position.y + 1), name + " stacked only on narrow portrait")
		_check(not stage_rect.intersects(course_rect), name + " distinct live stage and course card")
		_check(window.encloses(stage_rect) and window.encloses(course_rect), name + " both surfaces within safe area")
		_check(course_rect.encloses(primary.get_global_rect()) and not primary.get_global_rect().intersects(photo.get_global_rect()), name + " Start neither overlaps nor is hidden")
		var primary_dp: Vector2 = primary.size / hub._layout_scale
		_check(primary_dp.x >= 63.8 and primary_dp.y >= 63.8, name + " Start touch target at least 64 dp")
		_check(title.text == "Zauberwald" and primary.accessibility_name.contains("Zauberwald"), name + " real track carries through to both visible label and accessible action")
		_check(not hub._player.get_global_rect().intersects(hub._stars_chip.get_global_rect())
			and not hub._player.get_global_rect().intersects(hub._logo.get_global_rect()), name + " profile/brand/stars don't overlap")
		_check(window.encloses(hub._progress.get_global_rect()), name + " star path fits")
		for secondary in ["cup", "parcours", "event"]:
			var tile: Button = hub._mode_tiles[secondary]
			_check(tile.is_visible_in_tree() and window.encloses(tile.get_global_rect()) and not tile.get_global_rect().intersects(primary.get_global_rect()),
				name + " intact secondary mode " + secondary)
		for arrow in [hub._thumb_prev, hub._thumb_next]:
			var button: Button = arrow
			_check(button.focus_mode == Control.FOCUS_ALL and button.is_visible_in_tree()
				and button.size.x / hub._layout_scale >= 47.8 and photo.get_global_rect().grow(1.0).encloses(button.get_global_rect()),
				name + " course arrows focusable, 48dp, within photo")
		_check(hub._navigation.has_node("Landing_settings") and hub._navigation.has_node("Open_garage")
			and hub._navigation.has_node("Dock_race") and hub._navigation.has_node("Dock_rewards"), name + " common routes remain")
		await _photo(name)
	if failures > 0 and not is_instance_valid(game.reference_landing.find_child("LiveKartShowcase", true, false)):
		quit(1)
		return
	var menu = game.reference_landing
	await _touch(menu._navigation.get_node("Dock_race"))
	_check(menu._overlay.visible and menu._race_kinds.visible, "Spielarten opens production mode picker")
	await _touch(menu._race_kind_buttons.time_trial)
	_check(game.garage.setup.mode == "time_trial", "time trial still updates real garage configuration")
	await _touch(menu._overlay.find_child("CloseOverlay", true, false))
	_check(not menu._overlay.visible, "mode picker closes")
	await _touch(menu._mode_tiles.cup)
	_check(menu._overlay.visible and menu._overlay_list.has_node("CupTracks"), "tournament still shows actual cup tracks")
	await _touch(menu._overlay.find_child("CloseOverlay", true, false))
	await _touch(menu._highlight_pick)
	_check(not menu.visible and game.garage.step == 3, "course photograph opens world selection, not a race")
	game._show_reference_landing(true)
	await _frames()
	menu = game.reference_landing
	await _touch(menu._navigation.get_node("Open_garage"))
	_check(not menu.visible and game.garage.step == 2, "garage navigation still opens the garage")
	game._show_reference_landing(true)
	await _frames()
	menu = game.reference_landing
	await _touch(menu._navigation.get_node("Dock_rewards"))
	_check(menu._overlay.visible, "rewards navigation still opens actual rewards")
	await _touch(menu._overlay.find_child("CloseOverlay", true, false))
	var before: String = menu.selected_track
	var index: int = CATALOG.TRACKS.find(CATALOG.entry(CATALOG.TRACKS, before))
	var expect_track: String = str(CATALOG.TRACKS[posmod(index + 1, CATALOG.TRACKS.size())].id)
	await _touch(menu._thumb_next)
	_check(menu.selected_track == expect_track and game.garage.setup.track == expect_track, "arrow touch updates actual race config")
	_check(menu._mode_tiles.race.accessibility_name.contains(menu._highlight_course.text), "new track changes accessible Start name")
	await _touch(menu._mode_tiles.race)
	await _frames(12)
	_check(not game.menu_active and game.mode == "race" and game.track_id == expect_track, "gold Start touch opens selected actual race")
	var released := await TEARDOWN.release_scene(self, game, MARK)
	_check(released, "production teardown")
	print(MARK, " ", "PASS" if failures == 0 else "FAIL", " ", checks, " checks; relative geometry and real touch; renderer=", DisplayServer.get_name())
	quit(0 if failures == 0 else 1)
