extends SceneTree
## Rendert das echte Kart-Hauptmenü (Startbild und die fünf Auswahlreiter) für den
## Vorher/Nachher-Vergleich. Aufruf mit echtem Renderer:
##   xvfb-run -a godot --rendering-method gl_compatibility --path . \
##     --script res://scripts/tests/kart_main_menu_refresh_capture.gd -- \
##     --output=/abs/ordner --size=1280x720
## Das Skript wertet nichts aus und ersetzt keine Regressionsprüfung.
const TEARDOWN = preload("res://scripts/tests/helpers/kart_scene_teardown.gd")
const MARK := "[KartMainMenuRefreshCapture]"
var output := "res://exports/kart-main-menu-refresh"
var dimensions := Vector2i(1280, 720)


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="):
			output = arg.trim_prefix("--output=")
		elif arg.begins_with("--size="):
			var parts := arg.trim_prefix("--size=").split("x")
			if parts.size() == 2:
				dimensions = Vector2i(int(parts[0]), int(parts[1]))
	call_deferred("_run")


func _settle(frames: int = 8) -> void:
	for _frame in range(frames):
		await process_frame
	await RenderingServer.frame_post_draw


func _shot(label: String) -> bool:
	await _settle(4)
	var image := root.get_texture().get_image()
	if image == null or image.is_empty() or image.get_size() != dimensions:
		printerr(MARK, " kein gültiges Bild für ", label, " ", image.get_size() if image != null else Vector2i.ZERO, " Fenster ", root.size, " Schirm ", DisplayServer.screen_get_size())
		return false
	var path := output.path_join("%s-%dx%d.png" % [label, dimensions.x, dimensions.y])
	if image.save_png(path) != OK:
		printerr(MARK, " Speichern fehlgeschlagen: ", path)
		return false
	print(MARK, " CAPTURE ", path)
	return true


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		printerr(MARK, " braucht einen echten Renderer")
		quit(1)
		return
	seed(20261203)
	DirAccess.make_dir_recursive_absolute(output)
	DirAccess.remove_absolute("user://kart_preferences.cfg")
	root.size = dimensions
	var game = load("res://scenes/games/kart_island.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	game.lightweight = true
	await _settle(4)
	# Die Szene setzt am Desktop 1280x720; das Zielformat danach erneut anfordern.
	root.size = dimensions
	await _settle(12)
	# Im Skriptmodus öffnet die Szene das Startbild nicht selbst.
	game._show_reference_landing(false)
	await _settle(12)
	# Die Kamerafahrt des Startbilds ausklingen lassen.
	await create_timer(1.6).timeout
	var ok := await _shot("0-start")
	var garage = game.garage
	game._hide_reference_landing()
	var names := ["1-rennen", "2-fahrer", "3-garage", "4-welten", "5-tempo"]
	for index in range(names.size()):
		garage.step = index
		garage._refresh()
		garage._apply_responsive_layout()
		await _settle(10)
		await create_timer(1.2).timeout
		ok = await _shot(names[index]) and ok
	if not await TEARDOWN.release_scene(self, game, MARK):
		ok = false
	game = null
	await _settle(8)
	await create_timer(0.25).timeout
	print(MARK, " PASS" if ok else " FAIL")
	quit(0 if ok else 1)
