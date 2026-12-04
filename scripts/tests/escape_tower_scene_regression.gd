extends SceneTree
## Lumos Escape Room, Raum 3 (Sternwarte), als echte Szene: Laden, Antippen per
## Kamerastrahl, Kartenteile suchen, Sternbild, Planetenuhr und Sternenringe
## über dieselben Funktionen wie Knöpfe und Antippen lösen, das Finale (Blase
## platzt, Baby-Lumo landet), Speichern, Wiederladen und „Neues Abenteuer“.
## Mit --capture entstehen gerenderte Belegbilder.
const SCENE := "res://scenes/creative/escape_tower_world.tscn"
const TOWER = preload("res://scripts/creative/escape/escape_tower_state.gd")
const LIFT_MIN := 1.27  # Stabspitze: Sockel 0.77 plus Stab 0.5
var checks := 0
var failures: Array[String] = []
var capture := false
var out_dir := ""


func _initialize() -> void:
	capture = "--capture" in OS.get_cmdline_user_args()
	out_dir = OS.get_environment("LUMO_CAPTURE_DIR")
	if out_dir.is_empty():
		out_dir = "user://escape_tower_capture"
	DirAccess.make_dir_recursive_absolute(out_dir)
	call_deferred("_run")


func _check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures.append(label)
		push_warning("[EscapeTower] FAIL " + label)


func _frames(count: int) -> void:
	for i in range(count):
		await process_frame


func _shot(name: String) -> void:
	if not capture:
		return
	await _frames(4)
	await RenderingServer.frame_post_draw
	var image := root.get_viewport().get_texture().get_image()
	_check(image != null and image.get_width() > 0, "capture %s has pixels" % name)
	if image != null:
		image.save_png(out_dir.path_join(name + ".png"))


func _tap(room: Node3D, world: Vector3) -> Dictionary:
	return room.pick(room.camera.unproject_position(world))


func _remove(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _run() -> void:
	root.size = Vector2i(1280, 720)
	var router := root.get_node("/root/SceneRouter")
	_check(router.SCENES.has("escape_tower"), "router knows the observatory route")
	_check(ResourceLoader.exists(str(router.SCENES.get("escape_tower", ""))), "observatory scene file exists")
	router.launch_options = {"grade": 1, "childKey": "escape_probe"}
	var save := "user://lumo_escape_tower_escape_probe.json"
	_remove(save)
	var room: Node3D = load(SCENE).instantiate()
	root.add_child(room)
	current_scene = room
	await _frames(20)
	var model = room.model
	_check(router.current_scene_id == "escape_tower", "router knows the observatory")
	_check(room.baby != null and room.baby_player != null, "Meshy Baby-Lumo floats along")
	_check(FileAccess.file_exists(save), "a fresh observatory is saved at once")
	_check(room.bubble.visible, "Baby-Lumo greets the child")
	_check(room.lock_icons.size() == 3 and room.door_gems.size() == 3, "three locks in the bar and on the window")
	_check(room.star_nodes.size() == model.sky_stars.size(), "every sky star is in the window")
	await _shot("01_sternwarte")
	# Antippen per Kamerastrahl aus der Raumansicht.
	var first_star: Vector2i = model.target_stars[0]
	_check(str(_tap(room, room.star_nodes[first_star].global_position).get("kind", "")) == "stern", "tapping a star picks it")
	_check(str(_tap(room, room.orrery_root.global_position + Vector3(0, 0.24, 0)).get("kind", "")) == "planetenuhr", "tapping the orrery picks it")
	var peg_hit := _tap(room, room.ring_root.global_position + Vector3(0, 1.1, 0))
	_check(str(peg_hit.get("kind", "")) == "stab" and int(peg_hit.get("peg", -1)) == 1, "tapping the middle peg picks it (%s)" % str(peg_hit))
	for spot in ["globus", "kiste", "regal"]:
		var node: Node3D = room.spot_nodes[spot]
		var at := node.global_position + Vector3(0, 0.3 if spot == "kiste" else 0.9, 0)
		if spot == "regal":
			at = room.piece_nodes["regal"].global_position + Vector3(-0.15, 0, 0)
		var hit := _tap(room, at)
		_check(str(hit.get("spot", "")) == spot, "tapping the %s searches it (%s)" % [spot, str(hit)])
	_check(str(_tap(room, room.telescope_pivot.global_position).get("kind", "")) == "fernrohr", "tapping the telescope picks it")
	# Sternbild ohne Karte: noch nichts antippbar.
	room.activate({"kind": "himmel"})
	await _frames(50)
	_check(room.station == "himmel" and room.panel_host.visible, "sky station opens with its panel")
	var star_hit := _tap(room, room.star_nodes[first_star].global_position)
	_check(star_hit.get("cell") == first_star, "a star is tappable from the sky station")
	_check(room.tap_star(first_star) == "karte" and model.selected.is_empty(), "no stars without the whole card")
	await _shot("02_himmel_ohne_karte")
	room._back_to_room()
	await _frames(50)
	# Kartenteile suchen: ein leeres Versteck und die richtigen.
	for spot in TOWER.PIECE_SPOTS:
		if not model.pieces_needed.has(spot):
			_check(not room.search_spot(spot), "empty hiding place gives nothing")
			_check(not room.piece_nodes[spot].visible, "empty hiding place shows no paper")
	for spot in model.pieces_needed:
		_check(room.piece_nodes[spot].visible, "a paper corner peeks out at " + spot)
		_check(room.search_spot(spot), "card piece found at " + spot)
		_check(not room.search_spot(spot), "a piece is found only once")
	_check(model.card_complete(), "the star card is whole")
	await create_timer(1.3).timeout
	for spot in model.pieces_needed:
		_check(not room.piece_nodes[spot].visible, "found paper leaves " + spot)
	room.activate({"kind": "himmel"})
	await _frames(50)
	await _shot("03_karte_ganz")
	# Falsche Sterne, dann die richtigen.
	var wrong := ""
	for star in model.sky_stars:
		if not model.target_stars.has(star):
			room.tap_star(star)
			break
	for i in range(model.shape.size() - 1):
		wrong = room.tap_star(model.target_stars[i])
	_check(wrong == "falsch" and model.selected.is_empty(), "wrong stars are rejected and cleared")
	var result := ""
	for star in model.target_stars:
		result = room.tap_star(star)
	_check(result == "richtig" and model.is_solved("sternbild"), "the constellation opens the first lock")
	_check(room.line_root.visible, "constellation lines light up")
	await _frames(20)
	_check(room.lock_icons[0].open, "first lock icon turns gold")
	await _shot("04_sternbild")
	# Planetenuhr.
	room.activate({"kind": "planetenuhr"})
	await _frames(50)
	_check(room.station == "planeten" and room.option_buttons.size() == 4, "orrery offers four pictures")
	await _shot("05_planetenuhr")
	_check(not room.choose_orbit((model.orbit_answer + 1) % 4), "wrong picture keeps the lock")
	_check(room.choose_orbit(model.orbit_answer), "right picture opens the second lock")
	# Sternenringe.
	room.activate({"kind": "stab", "peg": 0})
	await _frames(50)
	_check(room.station == "ringe" and room.peg_buttons.size() == 3, "ring station opens with three peg buttons")
	_check(not room.tap_peg(1), "an empty peg gives no ring")
	_check(room.tap_peg(0) and model.lifted == 0, "the top ring lifts")
	await _frames(30)
	var small: Node3D = room.ring_nodes[1]
	_check(small.position.y > LIFT_MIN, "lifted ring floats above the pegs")
	await _shot("06_ring_schwebt")
	_check(room.tap_peg(1) and model.lifted == -1 and model.peg_of(1) == 1, "the small ring moves to the middle")
	_check(room.tap_peg(0) and model.lifted == 0, "the next ring lifts")
	_check(not room.tap_peg(1) and model.lifted == 0, "a big ring may not go on a small one")
	_check(room.tap_peg(0) and model.lifted == -1, "tapping the same peg puts the ring back")
	var guard := 0
	while not model.is_solved("ringe") and guard < 20:
		guard += 1
		var next: Vector2i = model.best_move()
		room.tap_peg(next.x)
		room.tap_peg(next.y)
	_check(model.is_solved("ringe") and model.cage_open(), "the ring tower opens the last lock")
	# Finale: Fernrohr, Sternenlicht, Blase platzt, Baby-Lumo landet.
	var wait := 0
	while (room.beam == null or not room.beam.visible) and wait < 3000:
		wait += 1
		await process_frame
	_check(room.freed and room.beam != null and room.paused, "the telescope sends starlight while the room waits")
	await _shot("07_sternenlicht")
	await create_timer(6.5).timeout
	await _frames(30)
	var shell := room.cage_root.get_node_or_null("MagicBubble") as Node3D
	_check(shell == null or not shell.visible, "the magic bubble has popped")
	_check(absf(room.cage_root.position.y) < 0.01, "Baby-Lumo stands on the floor")
	_check(room.station == "finale" and room.panel_host.visible and not room.paused, "the finale panel shows")
	_check(model.finished, "the observatory is finished")
	await _shot("08_frei")
	room._ask_hint()
	_check(room.bubble.visible, "hint button still answers")
	room.queue_free()
	await _frames(5)
	var again: Node3D = load(SCENE).instantiate()
	root.add_child(again)
	current_scene = again
	await _frames(20)
	_check(again.model.cage_open() and again.freed, "freed Baby-Lumo stays free after reload")
	var shell_again := again.cage_root.get_node_or_null("MagicBubble") as Node3D
	_check(shell_again == null or not shell_again.visible, "no bubble after reload")
	_check(again.station == "finale", "finale panel after reload")
	# Neues Abenteuer: alle drei Räume dieses Kindes beginnen neu.
	for prefix in ["lumo_escape_", "lumo_escape_lab_"]:
		var file := FileAccess.open("user://" + prefix + "escape_probe.json", FileAccess.WRITE)
		file.store_string("{}")
		file.close()
	_check(again.reset_saves() == 3, "new adventure clears all three rooms")
	_check(not FileAccess.file_exists(save), "observatory save is gone")
	again.queue_free()
	await _frames(5)
	# Klasse 3: größere Rätsel, Hinweise bis zur dritten Stufe.
	router.launch_options = {"grade": 3, "childKey": "escape_probe"}
	var harder: Node3D = load(SCENE).instantiate()
	root.add_child(harder)
	current_scene = harder
	await _frames(20)
	var hard = harder.model
	_check(hard.level == 2 and hard.ring_count == 4, "grade 3 gets four rings")
	_check(hard.pieces_needed.size() == 3 and hard.shape.size() == 5, "grade 3 gets three card pieces and five stars")
	_check(hard.orbit_start.size() == 3 and harder.planet_nodes.size() == 3, "grade 3 gets three planets")
	harder.activate({"kind": "himmel"})
	await _frames(50)
	await _shot("09_stufe2_himmel")
	for i in range(3):
		harder._ask_hint()
	_check(int(hard.hints_used.get("sternbild", 0)) == 3, "three hint stages for the constellation")
	harder.activate({"kind": "ringturm"})
	await _frames(50)
	_check(harder.station == "ringe", "the ring plinth opens the ring station")
	for i in range(3):
		harder._ask_hint()
	_check(harder.bubble_text.text.begins_with("Nimm den Ring vom linken Stab"), "third ring hint names a move (%s)" % harder.bubble_text.text)
	await _shot("10_stufe2_ringe")
	harder.restart_rings()
	_check(hard.moves == 0, "rings can start over")
	harder.queue_free()
	await _frames(5)
	_remove(save)
	if failures.is_empty():
		print("[EscapeTower] PASS checks=%d capture=%s" % [checks, str(capture)])
		quit(0)
	else:
		print("[EscapeTower] FAIL %d of %d: %s" % [failures.size(), checks, failures.slice(0, 12)])
		quit(1)
