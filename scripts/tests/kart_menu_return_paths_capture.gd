extends SceneTree
## Rendered proof for the menu vehicle after different ways back from a race:
## result -> track choice, "Noch einmal" -> second race -> track choice, and
## pause -> "Neue Fahrt auswählen". Saves one menu picture per return and
## measures how much of the vehicle stage differs from an empty stage.
## Usage: LUMO_KART_REVIEW_DIR=/abs/dir godot --path . --script \
##   res://scripts/tests/kart_menu_return_paths_capture.gd [-- --trips=6 --light]
const MARK := "[KartMenuReturnPaths]"
var game
var failures := 0
var destination := ""


func _initialize() -> void:
	call_deferred("_run")


func _frames(count: int) -> void:
	for i in range(count):
		await process_frame


func _fail(label: String) -> void:
	failures += 1
	printerr(MARK, " FAIL: ", label)


func _shot(label: String) -> Image:
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	image.save_png(destination.path_join(label + ".png"))
	return image


func _finish_race() -> void:
	game._end_preview()
	game.countdown = 0
	game.racing = true
	game.elapsed = 75.0
	game._finish(false)
	await _frames(6)


func _start_from_menu(trip: int) -> bool:
	var start: Button = game.reference_landing.find_child("Mode_race", true, false)
	if start == null or not start.is_visible_in_tree():
		_fail("Trip %d: Startknopf fehlt" % trip)
		return false
	start.pressed.emit()
	await _frames(10)
	if not is_instance_valid(game.world) or not is_instance_valid(game.player):
		_fail("Trip %d: kein Rennen gestartet" % trip)
		return false
	return true


func _press(node_name: String, trip: int) -> bool:
	var button: Node = game.modal_column.find_child(node_name, true, false)
	if not is_instance_valid(button):
		_fail("Trip %d: Knopf %s fehlt" % [trip, node_name])
		return false
	button.pressed.emit()
	await _frames(8)
	return true


func _run() -> void:
	destination = OS.get_environment("LUMO_KART_REVIEW_DIR")
	if destination.is_empty() or DisplayServer.get_name() == "headless":
		printerr(MARK, " needs LUMO_KART_REVIEW_DIR and a native rendering window")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(destination)
	var trips := 6
	var light := false
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--trips="):
			trips = int(argument.trim_prefix("--trips="))
		if argument == "--light":
			light = true
	var host = root.get_node("HostBridge")
	host._options["displayDensity"] = 2.25
	host._options["childKey"] = "kart_return_paths_%s" % OS.get_process_id()
	root.size = Vector2i(1080, 1500)
	game = load("res://scenes/games/kart_island.tscn").instantiate()
	root.add_child(game)
	game.lightweight = light
	await _frames(12)
	game.garage.setup.driver = "fox"
	game.garage.setup.kart = "gecko_velo"
	game.garage.setup.track = "zauberwald"
	game.garage.setup.mode = "race"
	game.garage.setup.difficulty = "gemuetlich"
	game._show_reference_landing(true)
	await _frames(40)
	var reference: Image = await _shot("menu_00_start")
	var rows: Array = []
	for trip in range(trips):
		var path: int = trip % 3
		if not await _start_from_menu(trip):
			break
		var label := ""
		match path:
			0:
				label = "ergebnis_streckenwahl"
				await _finish_race()
				if not await _press("ResultSecondary", trip):
					break
			1:
				label = "nochmal_dann_streckenwahl"
				await _finish_race()
				if not await _press("ResultPrimary", trip):
					break
				await _frames(20)
				await _finish_race()
				if not await _press("ResultSecondary", trip):
					break
			2:
				label = "pause_neue_fahrt"
				await _frames(30)
				game._pause()
				await _frames(6)
				if not await _press("PauseNewDrive", trip):
					break
		if is_instance_valid(game.garage) and is_instance_valid(game.garage.back_button) \
				and game.garage.back_button.is_visible_in_tree():
			game.garage.back_button.pressed.emit()
		await _frames(45)
		var problem: String = game.garage.preview_problem()
		var image: Image = await _shot("menu_%02d_%s" % [trip + 1, label])
		# Share of pixels in the middle stage that still match the first menu.
		var same := 0
		var total := 0
		for y in range(int(image.get_height() * 0.25), int(image.get_height() * 0.62), 6):
			for x in range(int(image.get_width() * 0.15), int(image.get_width() * 0.85), 6):
				total += 1
				var a: Color = image.get_pixel(x, y)
				var b: Color = reference.get_pixel(x, y)
				if absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) < 0.24:
					same += 1
		var share: float = float(same) / float(maxi(total, 1))
		rows.append({"trip": trip + 1, "weg": label, "problem": problem, "gleich": snappedf(share, 0.01)})
		print(MARK, " ", JSON.stringify(rows[-1]))
		if not problem.is_empty():
			_fail("Trip %d (%s): %s" % [trip + 1, label, problem])
	if rows.size() != trips:
		_fail("nur %d von %d Rückkehren" % [rows.size(), trips])
	game.queue_free()
	await _frames(6)
	print(MARK, " ", "PASS" if failures == 0 else "FAIL", " ", rows.size(), " returns")
	quit(1 if failures else 0)
