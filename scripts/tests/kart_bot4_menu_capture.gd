extends SceneTree
## Bildbeleg (Bot 4, 8.12.2026): echtes Kart-Hauptmenü in Fold- und Tablet-
## Formaten, einmal frisch und einmal nach einer Rennrückkehr. Nur mit
## Grafikserver sinnvoll; headless werden keine Bilder geschrieben.
## Aufruf: godot --rendering-method gl_compatibility --script <dies> -- --output=<ordner>
const FORMATS := [
	["fold_innen_hoch", Vector2i(1812, 2176), 2.25],
	["fold_innen_quer", Vector2i(2176, 1812), 2.25],
	["tablet_quer", Vector2i(2560, 1600), 2.0],
	["tablet_hoch", Vector2i(1600, 2560), 2.0],
]
var output := ""
var game


func _initialize() -> void:
	call_deferred("_run")


func _frames(count: int) -> void:
	for i in range(count):
		await process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if image == null or image.is_empty():
		printerr("[KartBot4Capture] leeres Bild ", name)
		return
	image.save_png(output.path_join(name + ".png"))
	print("[KartBot4Capture] ", name, " ", image.get_width(), "x", image.get_height())


func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="):
			output = arg.trim_prefix("--output=")
	if output.is_empty() or DisplayServer.get_name() == "headless":
		print("[KartBot4Capture] NOT RUN: kein Grafikserver oder kein Ziel")
		quit(0)
		return
	DirAccess.make_dir_recursive_absolute(output)
	var host = root.get_node("HostBridge")
	host._options["soundEnabled"] = false
	game = load("res://scenes/games/kart_island.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	await _frames(10)
	game.garage.setup.driver = "fox"
	game.garage.setup.kart = "gecko_velo"
	game.garage.setup.track = "zauberwald"
	game.garage.setup.mode = "race"
	game._show_reference_landing(true)
	for f in FORMATS:
		host._options["displayDensity"] = f[2]
		root.size = f[1]
		DisplayServer.window_set_size(f[1])
		await _frames(40)
		await _shot(f[0] + "_frisch")
	# Eine Rennrückkehr über den echten Ergebnisweg, dann dieselben Formate.
	if game.reference_landing.has_signal("quick_start"):
		game.reference_landing.quick_start.emit()
	await _frames(20)
	if is_instance_valid(game.world):
		game._end_preview()
		game.countdown = 0
		game.racing = true
		game.elapsed = 75.0
		game._finish(false)
		await _frames(4)
		var back: Node = game.modal_column.find_child("ResultSecondary", true, false)
		if is_instance_valid(back):
			back.pressed.emit()
			await _frames(8)
			game.garage.back_button.pressed.emit()
			await _frames(8)
	for f in FORMATS:
		host._options["displayDensity"] = f[2]
		root.size = f[1]
		DisplayServer.window_set_size(f[1])
		await _frames(40)
		await _shot(f[0] + "_nach_rueckkehr")
	quit(0)
