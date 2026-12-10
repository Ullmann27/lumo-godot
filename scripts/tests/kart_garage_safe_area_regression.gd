extends SceneTree
## Android-Rundgang 48629229811 (10.12.2026, 2400 x 1080, Statusleiste, Kameraaussparung
## und Navigationsleiste): Nach Pause → „Neue Fahrt auswählen“ → Garage zeigte die
## Karts-Seite nur eine Wand. Die Kamera stand samt seitlichem Bildversatz hinter der
## rechten Garagenwand. Diese Prüfung baut dieselben Bildschirmränder nach und verlangt
## im tatsächlich gezeichneten Bild sichtbares Kart und sichtbaren Werkstatt-Lumo.
const TEARDOWN = preload("res://scripts/tests/helpers/kart_scene_teardown.gd")
const CASES := [
	{"label": "android_rundgang", "size": Vector2i(2400, 1080), "insets": Rect2(135, 63, 0, 63), "race": true},
	{"label": "quer_ohne_raender", "size": Vector2i(2400, 1080), "insets": Rect2(0, 0, 0, 0), "race": false},
	{"label": "quer_aussparung_rechts", "size": Vector2i(2400, 1080), "insets": Rect2(0, 63, 135, 63), "race": false},
	{"label": "fold_offen", "size": Vector2i(2176, 1812), "insets": Rect2(0, 63, 0, 48), "race": false},
	{"label": "hochformat", "size": Vector2i(1080, 2400), "insets": Rect2(0, 135, 0, 63), "race": false},
]
var failed := false
var game
var out := ""


func _initialize() -> void:
	out = OS.get_environment("LUMO_CAPTURE_DIR")
	call_deferred("_run")


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("[GarageSafeArea] A renderer is required.")
		quit(1)
		return
	if not out.is_empty():
		DirAccess.make_dir_recursive_absolute(out)
	root.get_node("HostBridge")._options["displayDensity"] = 2.625
	game = load("res://scenes/games/kart_island.tscn").instantiate()
	root.add_child(game)
	game.lightweight = true
	game.graphics_profile = "low"
	game.set_physics_process(false)
	await _frames(3)
	for case in CASES:
		await _check(case)
	game.abandoned = true
	await TEARDOWN.release_scene(self, game, "[GarageSafeArea]")
	print("[GarageSafeArea] ", "FAIL" if failed else "PASS: %d screen shapes" % CASES.size())
	quit(1 if failed else 0)


func _check(case: Dictionary) -> void:
	var label: String = case.label
	root.size = case.size
	await _frames(3)
	game._apply_safe_area(case.insets, Vector2(case.size))
	await _frames(3)
	if case.race:
		# The tour path: a running race, paused, then „Neue Fahrt auswählen“.
		game._start_selected_race({"mode": "race", "driver": "fox", "kart": "comet",
			"track": "sonnenhafen", "difficulty": "gemuetlich"})
		game._end_preview()
		game.countdown = 0
		game.racing = true
		game.elapsed = 12.0
		await _frames(4)
		game._pause()
		await _frames(2)
		game._leave_race_for_menu()
	else:
		game._show_garage()
	game._show_reference_landing(true)
	await _frames(8)
	game._reference_select_mode("garage")
	await _frames(12)
	var garage = game.garage
	var blocked: int = garage.garage_view_blocked_side()
	var problem: String = garage.preview_problem()
	if blocked != 0 or not problem.is_empty():
		printerr("[GarageSafeArea] %s: Sicht verdeckt=%d Zustand='%s' Kamera=%s" % [
			label, blocked, problem, garage.preview_camera.get_camera_transform().origin])
		failed = true
	await _measure(label)


func _measure(label: String) -> void:
	var garage = game.garage
	garage.process_mode = Node.PROCESS_MODE_DISABLED
	await RenderingServer.frame_post_draw
	var shown: Image = root.get_texture().get_image()
	if not out.is_empty():
		shown.save_png(out.path_join("garage_%s.png" % label))
	var displayed := garage.preview_container.get_global_rect() as Rect2
	var region: Rect2 = garage._visible_stage_region()
	var scale := Vector2(shown.get_size()) / root.get_visible_rect().size
	var corner := (displayed.position + region.position * displayed.size) * scale
	var extent := displayed.size * region.size * scale
	var roi := Rect2i(corner, extent).intersection(Rect2i(Vector2i.ZERO, shown.get_size()))
	var actor = garage.service_station.host if is_instance_valid(garage.service_station) else null
	if not roi.has_area() or not is_instance_valid(actor) or not actor.is_visible_in_tree():
		printerr("[GarageSafeArea] %s: Bühne oder Werkstatt-Lumo fehlt" % label)
		failed = true
		garage.process_mode = Node.PROCESS_MODE_INHERIT
		return
	shown = shown.get_region(roi)
	actor.hide()
	await RenderingServer.frame_post_draw
	var no_fox: Image = root.get_texture().get_image().get_region(roi)
	actor.show()
	garage.preview_kart.hide()
	await RenderingServer.frame_post_draw
	var no_kart: Image = root.get_texture().get_image().get_region(roi)
	garage.preview_kart.show()
	garage.process_mode = Node.PROCESS_MODE_INHERIT
	var fox_pixels := _changed(shown, no_fox)
	var kart_pixels := _changed(shown.duplicate(), no_kart)
	print("[GarageSafeArea] %s %s: Lumo %d, Kart %d von 19200 Bildpunkten" % [
		label, root.size, fox_pixels, kart_pixels])
	if fox_pixels < 100 or kart_pixels < 360:
		printerr("[GarageSafeArea] %s: Kart oder Lumo im gezeichneten Bild nicht sichtbar" % label)
		failed = true


func _changed(shown: Image, hidden: Image) -> int:
	var a_image := shown.duplicate() as Image
	var b_image := hidden.duplicate() as Image
	a_image.resize(160, 120)
	b_image.resize(160, 120)
	var changed := 0
	for y in 120:
		for x in 160:
			var a := a_image.get_pixel(x, y)
			var b := b_image.get_pixel(x, y)
			if absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) > 0.16:
				changed += 1
	return changed
