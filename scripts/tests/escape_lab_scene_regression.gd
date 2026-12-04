extends SceneTree
## Lumos Escape Room, Raum 2 (Zauberlabor), als echte Szene: Laden, Antippen per
## Kamerastrahl, alle drei Rätsel über dieselben Funktionen wie die Knöpfe lösen,
## falsche Versuche, Speichern und Wiederladen. Mit --capture entstehen
## gerenderte Belegbilder.
const SCENE := "res://scenes/creative/escape_lab_world.tscn"
const LAB = preload("res://scripts/creative/escape/escape_lab_state.gd")
var checks := 0
var failures: Array[String] = []
var capture := false
var out_dir := ""


func _initialize() -> void:
	capture = "--capture" in OS.get_cmdline_user_args()
	out_dir = OS.get_environment("LUMO_CAPTURE_DIR")
	if out_dir.is_empty():
		out_dir = "user://escape_lab_capture"
	DirAccess.make_dir_recursive_absolute(out_dir)
	call_deferred("_run")


func _check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures.append(label)
		push_warning("[EscapeLab] FAIL " + label)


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


func _tap_kind(room: Node3D, world: Vector3) -> String:
	return str(room.pick(room.camera.unproject_position(world)).get("kind", ""))


func _run() -> void:
	root.size = Vector2i(1280, 720)
	var router := root.get_node("/root/SceneRouter")
	_check(router.SCENES.has("escape_lab"), "router knows the lab route")
	_check(ResourceLoader.exists(str(router.SCENES.get("escape_lab", ""))), "lab scene file exists")
	router.launch_options = {"grade": 1, "childKey": "escape_probe"}
	var save := "user://lumo_escape_lab_escape_probe.json"
	if FileAccess.file_exists(save):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save))
	var room: Node3D = load(SCENE).instantiate()
	root.add_child(room)
	current_scene = room
	await _frames(20)
	var model = room.model
	_check(router.current_scene_id == "escape_lab", "router knows the lab")
	_check(room.baby != null and room.baby_player != null, "Meshy Baby-Lumo floats along")
	_check(FileAccess.file_exists(save), "a fresh lab is saved at once")
	_check(room.bubble.visible, "Baby-Lumo greets the child")
	_check(room.lock_icons.size() == 3, "three locks in the top bar")
	await _shot("01_labor")
	# Antippen per Kamerastrahl aus der Raumansicht.
	_check(_tap_kind(room, room.cauldron_root.global_position + Vector3(0, 0.4, 0)) == "kessel", "tapping the cauldron picks it")
	_check(_tap_kind(room, room.card_node.global_position) == "karte", "tapping the recipe card picks it")
	_check(_tap_kind(room, room.jar_nodes[2].global_position + Vector3(0, 0.15, 0)) == "reihe", "tapping the jars picks the row")
	_check(_tap_kind(room, room.gear_board.get_child(0).global_position) in ["zahnradwand", "stift"], "tapping the gear wall picks it")
	# Trank ohne Rezept: nichts passiert.
	room.activate({"kind": "kessel"})
	await _frames(50)
	_check(room.station == "kessel" and room.panel_host.visible, "cauldron station opens with its panel")
	_check(room.option_buttons.is_empty(), "no bottles to pour without the recipe")
	_check(room.pour("rot") == "" and model.cauldron.is_empty(), "pouring without the recipe does nothing")
	await _shot("02_kessel_ohne_rezept")
	room.activate({"kind": "tafel"})
	await _frames(50)
	_check(room.station == "tafel", "chalkboard station opens")
	await _shot("03_tafel")
	_check(room.take_card(), "child takes the recipe card")
	_check(not room.card_node.visible, "card leaves the board")
	_check(not room.take_card(), "card can be taken only once")
	room.activate({"kind": "kessel"})
	await _frames(50)
	_check(room.option_buttons.size() == model.bases().size(), "one button per bottle")
	# Falsche Mischung: Kessel wird wieder leer, kein Schloss.
	var target: String = model.potion_targets[0]
	var parts: PackedStringArray = target.split("+")
	var wrong_pair := ["rot", "rot"]
	_check(room.pour(wrong_pair[0]) == "", "first bottle waits for a second")
	_check(room.pour(wrong_pair[1]) == "falsch", "same colour twice is not a potion")
	_check(model.cauldron.is_empty() and not model.is_solved("trank"), "wrong potion empties the cauldron")
	_check(room.pour(parts[0]) == "" and room.pour(parts[1]) == "fertig", "right colours brew the potion")
	_check(model.is_solved("trank") and model.inventory.has("zahnrad"), "potion gives the gears")
	await _frames(20)
	_check(room.lock_icons[0].open, "first lock icon turns gold")
	_check(room.gear_pile.visible, "gears glitter in the cauldron")
	await _shot("04_kessel_fertig")
	# Glasreihe.
	room.activate({"kind": "reihe"})
	await _frames(50)
	_check(room.option_buttons.size() == 4, "row offers four jars")
	await _shot("05_reihe")
	var wrong: int = (int(model.row_answer) + 1) % 4
	_check(not room.choose_row(wrong), "wrong jar keeps the lock shut")
	_check(room.choose_row(model.row_answer), "right jar opens the lock")
	_check(not room.answer_jar.get_node("Question").visible, "last jar is filled")
	# Zahnradwand: zuerst der kurze, falsche Weg wird erkannt, dann die Lösung.
	room.activate({"kind": "zahnradwand"})
	await _frames(50)
	_check(room.station == "zahnrad", "gear wall station opens")
	var peg_point: Vector2 = room.camera.unproject_position(room.peg_world(model.gear_solution[0]) + Vector3(0, 0, 0.08))
	var hit: Dictionary = room.pick(peg_point)
	_check(str(hit.get("kind", "")) == "stift" and hit.get("peg") == model.gear_solution[0], "tapping a peg picks that peg (%s)" % str(hit))
	await _shot("06_zahnrad_leer")
	for peg in model.gear_solution:
		room.toggle_peg(peg)
	_check(model.is_solved("zahnrad"), "solution path turns the door gear the right way")
	_check(model.cage_open(), "all three locks are open")
	await _frames(30)
	await _shot("07_zahnrad_geloest")
	await create_timer(2.2).timeout
	await _frames(60)
	_check(room.door_root.rotation_degrees.y < -40.0, "door to the observatory swings open")
	_check(room._next_scene() == "escape_tower" and ResourceLoader.exists(str(router.SCENES.get("escape_tower", ""))),
		"the lab door leads to the observatory")
	await _shot("08_tuer_offen")
	room._ask_hint()
	_check(room.bubble.visible, "hint button always answers")
	room.queue_free()
	await _frames(5)
	var again: Node3D = load(SCENE).instantiate()
	root.add_child(again)
	current_scene = again
	await _frames(20)
	_check(again.model.cage_open(), "solved lab survives leaving and returning")
	_check(again.door_root.rotation_degrees.y < -40.0, "door stays open after reload")
	_check(not again.card_node.visible, "card stays taken after reload")
	again.queue_free()
	await _frames(5)
	# Klemmen und falsche Richtung in einem frischen Labor, Klasse 3.
	DirAccess.remove_absolute(ProjectSettings.globalize_path(save))
	router.launch_options = {"grade": 3, "childKey": "escape_probe"}
	var harder: Node3D = load(SCENE).instantiate()
	root.add_child(harder)
	current_scene = harder
	await _frames(20)
	var hard = harder.model
	_check(hard.level == 2 and hard.lattice == Vector2i(5, 4), "grade 3 gets the bigger gear wall")
	_check(hard.potion_targets.size() == 2 and hard.bases().has("weiss"), "grade 3 brews two potions with white")
	_check(not harder.toggle_peg(hard.gear_solution[0]), "no gears before the potion")
	harder.take_card()
	for key in hard.potion_targets:
		var colours: PackedStringArray = str(key).split("+")
		harder.pour(colours[0])
		harder.pour(colours[1])
	_check(hard.is_solved("trank"), "both potions brewed")
	harder.activate({"kind": "zahnradwand"})
	await _frames(50)
	# Kürzester Weg: dreht das Türrad falsch herum (das ist der Trick).
	var shortest := _shortest(hard)
	for peg in shortest:
		harder.toggle_peg(peg)
	var state: Dictionary = hard.gear_state()
	_check(not hard.is_solved("zahnrad"), "shortest path does not solve the wall")
	_check(int(state["target"]) == -hard.target_direction, "shortest path turns the door gear the wrong way")
	await _frames(20)
	await _shot("09_zahnrad_falsch_stufe2")
	harder.clear_gears()
	_check(hard.placed.is_empty() and hard.gears_left() == hard.gears_needed, "clear button returns all gears")
	harder.queue_free()
	await _frames(5)
	if failures.is_empty():
		print("[EscapeLab] PASS checks=%d capture=%s" % [checks, str(capture)])
		quit(0)
	else:
		print("[EscapeLab] FAIL %d of %d: %s" % [failures.size(), checks, failures.slice(0, 12)])
		quit(1)


## Kürzester Weg Motor -> Türrad über freie Stifte (Breitensuche).
func _shortest(model) -> Array[Vector2i]:
	var previous := {model.motor_peg: model.motor_peg}
	var queue: Array[Vector2i] = [model.motor_peg]
	while not queue.is_empty():
		var peg: Vector2i = queue.pop_front()
		if peg == model.target_peg:
			break
		for next in LAB.neighbors(peg):
			if model.pegs.has(next) and not previous.has(next):
				previous[next] = peg
				queue.append(next)
	var path: Array[Vector2i] = []
	var walk: Vector2i = previous[model.target_peg]
	while walk != model.motor_peg:
		path.push_front(walk)
		walk = previous[walk]
	return path
