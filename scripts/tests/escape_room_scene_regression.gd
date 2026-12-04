extends SceneTree
## Lumos Escape Room, Raum 1, als echte Szene: Laden, Antippen per Kamerastrahl,
## alle drei Rätsel über dieselben Funktionen wie die Knöpfe lösen, Speichern
## und Wiederladen. Mit --capture entstehen gerenderte Belegbilder.
const SCENE := "res://scenes/creative/escape_room_world.tscn"
const STATE = preload("res://scripts/creative/escape/escape_state.gd")
var checks := 0
var failures: Array[String] = []
var capture := false
var out_dir := ""


func _initialize() -> void:
	capture = "--capture" in OS.get_cmdline_user_args()
	out_dir = OS.get_environment("LUMO_CAPTURE_DIR")
	if out_dir.is_empty():
		out_dir = "user://escape_capture"
	DirAccess.make_dir_recursive_absolute(out_dir)
	call_deferred("_run")


func _check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures.append(label)
		push_warning("[EscapeScene] FAIL " + label)


func _frames(count: int) -> void:
	for i in range(count):
		await process_frame


func _shot(name: String) -> void:
	if not capture:
		return
	await _frames(4)
	await RenderingServer.frame_post_draw
	var image := root.get_viewport().get_texture().get_image()
	var path := out_dir.path_join(name + ".png")
	_check(image != null and image.get_width() > 0, "capture %s has pixels" % name)
	if image != null:
		image.save_png(path)


## Einstieg: Startbild, Host-Freigabe und Kachel in der Godot-Spielewelt.
func _check_registration(router: Node) -> void:
	_check(router.SCENES.has("escape"), "router has the escape route")
	var bridge: Script = load("res://scripts/systems/host_bridge.gd")
	_check(bridge.validated_options({"game": "escape"}).scene == "escape", "host may start game=escape")
	var boot: Script = load("res://scripts/app/app_boot.gd")
	_check(boot.TITLE_BY_SCENE.get("escape", "") == "LUMOS ESCAPE ROOM", "boot screen names the escape room")
	_check(ResourceLoader.exists(str(boot.COVER_BY_SCENE.get("escape", ""))), "boot cover from a real room capture")
	var source: String = FileAccess.get_file_as_string("res://scripts/app/app_boot.gd")
	_check(source.contains('"stars", "escape"'), "app_boot accepts --scene=escape")
	var routes = load("res://scripts/games/game_hub_routes.gd")
	var listed := false
	for entry in routes.ENTRIES:
		listed = listed or str(entry.destination) == "escape"
	_check(listed, "game hub lists the escape room")
	_check(ResourceLoader.exists("res://assets/games/hub/escape.webp"), "hub tile picture exists")
	var options: Dictionary = routes.launch_options_for("escape", {"childKey": "kind_a"}, 3, "Deutsch")
	_check(int(options.get("grade", 0)) == 3 and str(options.get("childKey", "")) == "kind_a", "hub keeps grade and child for the room")


func _run() -> void:
	root.size = Vector2i(1280, 720)
	var router := root.get_node("/root/SceneRouter")
	_check_registration(router)
	router.launch_options = {"grade": 1, "childKey": "escape_probe"}
	var save := "user://lumo_escape_escape_probe.json"
	if FileAccess.file_exists(save):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save))
	var room: Node3D = load(SCENE).instantiate()
	root.add_child(room)
	current_scene = room
	await _frames(20)
	_check(router.current_scene_id == "escape", "router knows the escape room")
	_check(room.baby != null, "Meshy Baby-Lumo is loaded")
	_check(room.baby_player != null and room.baby_player.has_animation("Idle"), "Baby-Lumo has its Idle clip")
	_check(room.chest_closed != null and room.chest_closed.name != "ChestFallback", "Meshy chest is loaded")
	_check(FileAccess.file_exists(save), "a fresh room is saved at once")
	_check(room.bubble.visible, "Baby-Lumo greets the child")
	await _shot("01_raum")
	var model = room.model
	# Antippen: die Truhe auf dem Bildschirm treffen und per Kamerastrahl öffnen.
	var chest_point: Vector2 = room.camera.unproject_position(Vector3(2.75, 0.35, 0.75))
	var hit: Dictionary = room.pick(chest_point)
	_check(str(hit.get("kind", "")) == "truhe", "tapping the chest picks the chest (%s)" % str(hit))
	var book_point: Vector2 = room.camera.unproject_position(room.book_nodes[0].global_position)
	var book_hit: Dictionary = room.pick(book_point)
	_check(str(book_hit.get("kind", "")) == "book", "tapping a glowing book picks it (%s)" % str(book_hit))
	room.activate({"kind": "book", "index": 0})
	await _frames(50)
	_check(room.station == "regal" and room.panel_host.visible, "book station opens with its panel")
	_check(room.back_button.visible, "child can always go back into the room")
	await _shot("02_buch")
	room.activate({"kind": "fahne"})
	await _frames(50)
	await _shot("03_fahne")
	room.activate({"kind": "truhe"})
	await _frames(50)
	_check(room.dial_labels.size() == 3, "chest shows three dials")
	await _shot("04_truhe")
	_check(not room.try_open_chest(), "closed dials keep the chest shut")
	var code: Array[int] = model.chest_code()
	for dial in range(3):
		for step in range(code[dial]):
			room._turn(dial, 1)
	_check(room.dial_labels[0].text == str(code[0]), "dial label follows the dial")
	_check(room.try_open_chest(), "right code opens the chest")
	_check(model.inventory.has("spiegel"), "chest gives the mirror")
	await _frames(10)
	_check(room.lock_icons[0].open, "first lock icon turns gold")
	room.activate({"kind": "rahmen"})
	await _frames(50)
	_check(room.option_buttons.size() == 4, "frame shows four answer cards")
	await _shot("05_rahmen")
	var wrong: int = (int(model.matrix_answer) + 1) % 4
	_check(not room.choose_matrix(wrong), "wrong card keeps the frame closed")
	_check(room.choose_matrix(model.matrix_answer), "right card opens the frame")
	room.activate({"kind": "licht"})
	await _frames(50)
	await _shot("06_licht_leer")
	_check(room.place_mirror(), "mirror goes into the empty holder")
	var safety := 0
	while not model.is_solved("licht") and safety < 20:
		var cell: Vector2i = model.first_wrong_mirror()
		if cell == Vector2i(-1, -1):
			break
		room.tap_mirror(cell)
		safety += 1
	_check(model.is_solved("licht"), "mirrors guide the beam to the crystal")
	_check(room.beam_root.get_child_count() >= 3, "beam is drawn")
	await _frames(20)
	await _shot("07_licht_geloest")
	_check(model.cage_open(), "all three locks are open")
	await create_timer(2.2).timeout
	await _frames(60)
	_check(room.door_root.rotation_degrees.y < -40.0, "door swings open")
	_check(room._next_scene() == "escape_lab", "open door leads to the lab")
	_check(ResourceLoader.exists(str(router.SCENES.get(room._next_scene(), ""))), "lab scene behind the door exists")
	await _shot("08_tuer_offen")
	# Hinweis-Knopf antwortet, auch wenn alles gelöst ist.
	room._ask_hint()
	_check(room.bubble.visible, "hint button always answers")
	# Wiederladen: derselbe Stand ohne erneutes Rätseln.
	var saved := FileAccess.get_file_as_string(save)
	room.queue_free()
	await _frames(5)
	var again: Node3D = load(SCENE).instantiate()
	root.add_child(again)
	current_scene = again
	await _frames(20)
	_check(again.model.cage_open(), "solved room survives leaving and returning")
	_check(again.door_root.rotation_degrees.y < -40.0, "door stays open after reload")
	_check(not saved.is_empty(), "save file has content")
	again.queue_free()
	await _frames(5)
	# Schulstufe 3: größeres Lichtfeld und Sterne bis 9.
	DirAccess.remove_absolute(ProjectSettings.globalize_path(save))
	router.launch_options = {"grade": 3, "childKey": "escape_probe"}
	var harder: Node3D = load(SCENE).instantiate()
	root.add_child(harder)
	current_scene = harder
	await _frames(20)
	_check(harder.model.level == 2 and harder.model.grid_size == Vector2i(5, 4), "grade 3 gets the bigger light field")
	harder.activate({"kind": "licht"})
	await _frames(50)
	await _shot("09_licht_stufe2")
	harder.queue_free()
	await _frames(5)
	if failures.is_empty():
		print("[EscapeScene] PASS checks=%d capture=%s" % [checks, str(capture)])
		quit(0)
	else:
		print("[EscapeScene] FAIL %d of %d: %s" % [failures.size(), checks, failures.slice(0, 12)])
		quit(1)
