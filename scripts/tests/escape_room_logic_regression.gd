extends SceneTree
## Lumos Escape Room, Raum 1: Rätsel-Logik ohne Szene. Jede Rätselart muss für
## viele Startwerte lösbar sein, falsche Eingaben ändern nichts, und ein
## Spielstand übersteht Speichern und Laden.
const STATE = preload("res://scripts/creative/escape/escape_state.gd")
var checks := 0
var failures: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func _check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures.append(label)
		push_warning("[EscapeLogic] FAIL " + label)


func _run() -> void:
	for level in [1, 2]:
		for seed_value in range(1, 161):
			_check_round(seed_value, level)
	_check_save_round_trip()
	_check_broken_saves()
	_check_grade_levels()
	if failures.is_empty():
		print("[EscapeLogic] PASS checks=%d" % checks)
		quit(0)
	else:
		print("[EscapeLogic] FAIL %d of %d: %s" % [failures.size(), checks, failures.slice(0, 12)])
		quit(1)


func _check_round(seed_value: int, level: int) -> void:
	var tag := "seed %d level %d: " % [seed_value, level]
	var model = STATE.new()
	model.setup(seed_value, level)
	_check(model.locks_open() == 0 and not model.cage_open(), tag + "cage starts closed")
	# Truhe: drei verschiedene Bücher, Fahne in anderer Reihenfolge.
	var colors := {}
	for book in model.books:
		colors[book["color_index"]] = true
		var max_stars := 5 if level == 1 else 9
		_check(int(book["stars"]) >= 1 and int(book["stars"]) <= max_stars, tag + "star count fits the level")
	_check(colors.size() == 3, tag + "three different book colours")
	var shelf_order: Array = []
	for book in model.books:
		shelf_order.append(book["color_index"])
	_check(shelf_order != Array(model.banner), tag + "banner order differs from the shelf")
	var code: Array[int] = model.chest_code()
	_check(code.size() == 3, tag + "three-digit code")
	_check(not model.try_chest(), tag + "closed dials do not open the chest")
	_check(not model.inventory.has("spiegel"), tag + "no mirror before the chest opens")
	# Das Licht braucht den Spiegel aus der Truhe.
	_check(not model.place_mirror(), tag + "mirror cannot be placed before the chest")
	_check(
		not model.rotate_mirror(model.empty_holder), tag + "empty holder cannot be turned"
	)
	for dial in range(3):
		model.turn_dial(dial, code[dial])
	_check(model.try_chest(), tag + "right code opens the chest")
	_check(model.inventory.has("spiegel"), tag + "chest gives the mirror")
	var digits_after: Array = model.chest_digits.duplicate()
	model.turn_dial(0, 1)
	_check(model.chest_digits == digits_after, tag + "solved dials stay put")
	# Rahmen: genau eine richtige Karte, falsche Wahl bleibt folgenlos.
	_check(model.matrix_options.size() == 4, tag + "four answer cards")
	var correct := 0
	for option in model.matrix_options:
		if model._same_cell(option, model.matrix_cells[model.matrix_missing]):
			correct += 1
	_check(correct == 1, tag + "exactly one card fits")
	for i in range(4):
		if i != model.matrix_answer:
			_check(not model.choose_matrix(i), tag + "wrong card keeps the frame closed")
	_check(not model.is_solved("rahmen"), tag + "frame still closed after wrong cards")
	_check(model.choose_matrix(model.matrix_answer), tag + "right card opens the frame")
	_check(model.describe_cell(model.matrix_cells[model.matrix_missing]).length() > 6, tag + "answer can be described")
	# Licht: Spiegel einsetzen, dann solange drehen bis der Strahl ankommt.
	_check(model.mirror_solution.size() >= (2 if level == 1 else 3), tag + "enough mirrors for the level")
	_check(model.place_mirror(), tag + "mirror goes into the empty holder")
	_check(not model.inventory.has("spiegel"), tag + "mirror leaves the bag")
	var safety := 0
	while not model.is_solved("licht") and safety < 20:
		var wrong: Vector2i = model.first_wrong_mirror()
		_check(wrong != Vector2i(-1, -1), tag + "a wrong mirror is always named while unsolved")
		if wrong == Vector2i(-1, -1):
			break
		_check(model.rotate_mirror(wrong), tag + "mirror turns")
		safety += 1
	_check(model.is_solved("licht"), tag + "beam reaches the crystal")
	_check(model.beam_reaches_crystal(), tag + "trace confirms the crystal")
	_check(model.cage_open(), tag + "all three locks open the cage")
	_check(not model.rotate_mirror(model.mirror_solution.keys()[0]), tag + "solved mirrors stay")
	for puzzle in ["truhe", "rahmen", "licht"]:
		for stage in [1, 2, 3]:
			_check(model.hint_text(puzzle, stage).length() > 10, tag + "hint %s %d" % [puzzle, stage])


func _check_save_round_trip() -> void:
	var model = STATE.new()
	model.setup(4242, 2)
	var code: Array[int] = model.chest_code()
	for dial in range(3):
		model.turn_dial(dial, code[dial])
	model.try_chest()
	model.hint("rahmen")
	model.hint("rahmen")
	var data: Dictionary = JSON.parse_string(JSON.stringify(model.to_dict()))
	var loaded = STATE.new()
	_check(loaded.from_dict(data), "save loads")
	_check(loaded.is_solved("truhe") and loaded.inventory.has("spiegel"), "chest and mirror survive saving")
	_check(not loaded.mirror_placed and loaded.mirrors[loaded.empty_holder] == STATE.MIRROR_EMPTY, "holder still empty")
	_check(int(loaded.hints_used["rahmen"]) == 2, "hint stage survives saving")
	_check(loaded.chest_code() == code, "same seed gives the same room")
	loaded.place_mirror()
	var turned: Vector2i = loaded.first_wrong_mirror()
	if turned != Vector2i(-1, -1):
		loaded.rotate_mirror(turned)
	var again = STATE.new()
	_check(again.from_dict(JSON.parse_string(JSON.stringify(loaded.to_dict()))), "second save loads")
	_check(again.mirror_placed and not again.inventory.has("spiegel"), "placed mirror stays placed")
	for cell in loaded.mirrors:
		_check(int(again.mirrors[cell]) == int(loaded.mirrors[cell]), "mirror direction survives saving")


func _check_broken_saves() -> void:
	var model = STATE.new()
	_check(not model.from_dict({}), "empty save starts fresh")
	_check(not model.from_dict({"version": 99, "seed": 1}), "unknown version starts fresh")
	_check(model.from_dict({"version": 1, "seed": 7, "solved": {"licht": true, "fremd": true}, "mirror_placed": true}), "partial save loads")
	_check(not model.is_solved("fremd"), "unknown puzzle ignored")
	_check(not model.mirror_placed, "mirror cannot be placed without the chest")


func _check_grade_levels() -> void:
	_check(STATE.level_for_grade(1) == 1 and STATE.level_for_grade(2) == 1, "grades 1-2 easy")
	_check(STATE.level_for_grade(3) == 2 and STATE.level_for_grade(4) == 2, "grades 3-4 harder")
