extends SceneTree
## Lumos Escape Room, Raum 3 (Sternwarte): Rätsel-Logik ohne Szene. Jedes
## Rätsel muss für viele Startwerte eindeutig lösbar sein, falsche Eingaben
## schaden nicht, Hinweise führen zum Ziel, Spielstände überstehen Speichern
## und Laden und manipulierte Stände werden nicht übernommen.
const TOWER = preload("res://scripts/creative/escape/escape_tower_state.gd")
var checks := 0
var failures: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func _check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures.append(label)
		push_warning("[EscapeTower] FAIL " + label)


func _run() -> void:
	for level in [1, 2]:
		for seed_value in range(1, 161):
			_check_round(seed_value, level)
	_check_shape_lines()
	_check_rings_from_any_state()
	_check_save()
	if failures.is_empty():
		print("[EscapeTower] PASS checks=%d" % checks)
		quit(0)
	else:
		print("[EscapeTower] FAIL %d of %d: %s" % [failures.size(), checks, failures.slice(0, 12)])
		quit(1)


func _check_round(seed_value: int, level: int) -> void:
	var tag := "seed %d level %d: " % [seed_value, level]
	var tower = TOWER.new()
	tower.setup(seed_value, level)
	_check(tower.locks_open() == 0, tag + "all locks closed")
	# Sternbild: Karte in Teilen, eindeutige Stelle am Himmel.
	_check(tower.pieces_needed.size() == (2 if level == 1 else 3), tag + "card pieces fit the level")
	_check(tower.shape.size() == (4 if level == 1 else 5), tag + "constellation size fits the level")
	_check(tower.matches(tower.sky_stars).size() == 1, tag + "constellation appears exactly once")
	for star in tower.sky_stars:
		_check(star.x >= 0 and star.y >= 0 and star.x < TOWER.SKY.x and star.y < TOWER.SKY.y, tag + "star inside the sky")
	_check(tower.sky_stars.size() > tower.shape.size() + 3, tag + "enough other stars to search")
	_check(tower.tap_star(tower.target_stars[0]) == "karte", tag + "no stars without the full card")
	_check(tower.selected.is_empty(), tag + "tapping without card selects nothing")
	var empty_spot := ""
	for spot in TOWER.PIECE_SPOTS:
		if not tower.pieces_needed.has(spot):
			empty_spot = spot
	if not empty_spot.is_empty():
		_check(not tower.search(empty_spot), tag + "empty hiding place gives nothing")
	for spot in tower.pieces_needed:
		_check(tower.search(spot), tag + "piece found at " + spot)
		_check(not tower.search(spot), tag + "piece cannot be found twice")
	_check(tower.card_complete(), tag + "card complete")
	# Eine falsche Auswahl derselben Größe wird abgelehnt und geleert.
	var wrong: Array[Vector2i] = []
	for star in tower.sky_stars:
		if not tower.target_stars.has(star) and wrong.size() < 1:
			wrong.append(star)
	for i in range(tower.shape.size() - 1):
		wrong.append(tower.target_stars[i])
	var result := ""
	for star in wrong:
		result = tower.tap_star(star)
	_check(result == "falsch" and tower.selected.is_empty() and not tower.is_solved("sternbild"), tag + "wrong stars are rejected")
	# Antippen und wieder abwählen.
	_check(tower.tap_star(tower.target_stars[0]) == "" and tower.selected.size() == 1, tag + "star turns on")
	_check(tower.tap_star(tower.target_stars[0]) == "" and tower.selected.is_empty(), tag + "star turns off")
	# Mit den Hinweis-Sternen bis zur Lösung.
	var guard := 0
	while not tower.is_solved("sternbild") and guard < 10:
		guard += 1
		result = tower.tap_star(tower.hint_star())
	_check(result == "richtig" and tower.is_solved("sternbild"), tag + "hint stars complete the constellation")
	# Planetenuhr: vier verschiedene Bilder, genau eins passt.
	_check(tower.orbit_options.size() == 4, tag + "four orbit pictures")
	var answer: Array = tower.orbit_frame(3)
	var hits := 0
	for i in range(tower.orbit_options.size()):
		if tower.orbit_options[i] == answer:
			hits += 1
		for j in range(i + 1, tower.orbit_options.size()):
			_check(tower.orbit_options[i] != tower.orbit_options[j], tag + "orbit pictures differ")
	_check(hits == 1 and tower.orbit_options[tower.orbit_answer] == answer, tag + "exactly one orbit picture is right")
	_check(tower.orbit_steps.size() == (2 if level == 1 else 3), tag + "planet count fits the level")
	var seen_steps := {}
	for step in tower.orbit_steps:
		_check(step != 0 and not seen_steps.has(step), tag + "each planet has its own step")
		seen_steps[step] = true
	_check(tower.orbit_frame(0) != tower.orbit_frame(1), tag + "planets move between pictures")
	_check(not tower.choose_orbit((tower.orbit_answer + 1) % 4), tag + "wrong orbit picture keeps the lock")
	_check(tower.choose_orbit(tower.orbit_answer), tag + "right orbit picture opens the lock")
	# Sternenringe: Regeln und kürzeste Lösung mit den Hinweisen.
	_check(tower.ring_count == (3 if level == 1 else 4), tag + "ring count fits the level")
	_check(not tower.move_ring(1, 0), tag + "empty peg cannot give a ring")
	_check(tower.move_ring(0, 1), tag + "small ring moves")
	_check(not tower.move_ring(0, 1), tag + "big ring may not lie on a small one")
	_check(tower.move_ring(1, 0), tag + "small ring goes back")
	var steps := 0
	while not tower.is_solved("ringe") and steps < 40:
		var next: Vector2i = tower.best_move()
		_check(tower.can_move(next.x, next.y), tag + "hint move is allowed")
		tower.move_ring(next.x, next.y)
		steps += 1
	_check(tower.is_solved("ringe"), tag + "hints build the tower on the right")
	_check(steps == TOWER.fewest_moves(tower.ring_count), tag + "hints take the fewest moves")
	_check(tower.cage_open(), tag + "all three locks open")
	_check(not tower.move_ring(2, 0), tag + "finished tower stays")
	for puzzle in TOWER.PUZZLES:
		for stage in [1, 2, 3]:
			_check(not tower.hint_text(puzzle, stage).is_empty(), tag + "hint %s %d" % [puzzle, stage])


## Jedes Sternbild hat Linien, die alle Sterne zu einer Figur verbinden.
func _check_shape_lines() -> void:
	for pool in [TOWER.SHAPES_ONE, TOWER.SHAPES_TWO]:
		for name in pool:
			var points: Array = pool[name]
			_check(TOWER.SHAPE_LINES.has(name), "lines for " + name)
			var reached := {0: true}
			var lines: Array = TOWER.SHAPE_LINES.get(name, [])
			for i in range(points.size()):
				for line in lines:
					_check(int(line[0]) < points.size() and int(line[1]) < points.size(), "line inside " + name)
					if reached.has(int(line[0])) or reached.has(int(line[1])):
						reached[int(line[0])] = true
						reached[int(line[1])] = true
			_check(reached.size() == points.size(), "lines join all stars of " + name)
	var tower = TOWER.new()
	tower.setup(9, 2)
	tower.move_ring(0, 1)
	tower.reset_rings()
	_check(tower.pegs == [[4, 3, 2, 1], [], []] and tower.moves == 0, "rings can start over")


## Von zufälligen erlaubten Ständen aus führen die Hinweise immer ans Ziel.
func _check_rings_from_any_state() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for round_index in range(300):
		var tower = TOWER.new()
		tower.setup(round_index + 1, 1 + round_index % 2)
		for i in range(rng.randi_range(0, 30)):
			var from := rng.randi_range(0, 2)
			var to := rng.randi_range(0, 2)
			tower.move_ring(from, to)
		var steps := 0
		while not tower.is_solved("ringe") and steps < 40:
			var next: Vector2i = tower.best_move()
			if not tower.move_ring(next.x, next.y):
				break
			steps += 1
		_check(tower.is_solved("ringe") and steps <= TOWER.fewest_moves(tower.ring_count), "random state %d solves by hints" % round_index)


func _check_save() -> void:
	var tower = TOWER.new()
	tower.setup(4242, 2)
	tower.search(tower.pieces_needed[0])
	tower.move_ring(0, 2)
	tower.move_ring(0, 1)
	tower.hint("ringe")
	var copy = TOWER.new()
	_check(copy.from_dict(JSON.parse_string(JSON.stringify(tower.to_dict()))), "save loads")
	_check(copy.pieces_found == tower.pieces_found, "found pieces survive")
	_check(copy.pegs == tower.pegs and copy.moves == 2, "ring tower survives")
	_check(copy.sky_stars == tower.sky_stars and copy.orbit_answer == tower.orbit_answer, "same puzzles after load")
	_check(int(copy.hints_used.get("ringe", 0)) == 1, "hint stage survives")
	# Manipulierte Stände.
	var data: Dictionary = tower.to_dict()
	data["pegs"] = [[4, 3], [2, 2], [1]]
	data["pieces"] = ["mond", tower.pieces_needed[0]]
	data["selected"] = [[99, 99], [tower.target_stars[0].x, tower.target_stars[0].y]]
	var broken = TOWER.new()
	_check(broken.from_dict(data), "tampered save still loads")
	_check(broken.pegs == [[4, 3, 2, 1], [], []], "invalid ring stack starts over")
	_check(broken.pieces_found == [tower.pieces_needed[0]], "unknown hiding place is ignored")
	_check(broken.selected == [tower.target_stars[0]], "stars outside the sky are ignored")
	data["pegs"] = [[1, 2, 3, 4], [], []]
	var upside = TOWER.new()
	upside.from_dict(data)
	_check(upside.pegs == [[4, 3, 2, 1], [], []], "upside-down tower is rejected")
	data["version"] = 99
	_check(not TOWER.new().from_dict(data), "unknown save version is refused")
	var done = TOWER.new()
	done.setup(5, 1)
	var solved_data: Dictionary = done.to_dict()
	solved_data["solved"] = {"sternbild": true, "planeten": true, "ringe": true}
	solved_data["finished"] = true
	var restored = TOWER.new()
	restored.from_dict(solved_data)
	_check(restored.cage_open() and restored.finished, "finished observatory stays finished")
	_check((restored.pegs[2] as Array).size() == restored.ring_count, "solved rings stand on the right")
	_check(restored.card_complete(), "solved constellation keeps its card")
