extends SceneTree
## Lumos Escape Room, Raum 2 (Zauberlabor): Rätsel-Logik ohne Szene. Jede
## Rätselart muss für viele Startwerte lösbar sein, falsche Eingaben ändern
## nichts Wichtiges, und ein Spielstand übersteht Speichern und Laden.
const LAB = preload("res://scripts/creative/escape/escape_lab_state.gd")
var checks := 0
var failures: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func _check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures.append(label)
		push_warning("[EscapeLab] FAIL " + label)


func _run() -> void:
	for level in [1, 2]:
		for seed_value in range(1, 161):
			_check_round(seed_value, level)
	_check_save()
	if failures.is_empty():
		print("[EscapeLab] PASS checks=%d" % checks)
		quit(0)
	else:
		print("[EscapeLab] FAIL %d of %d: %s" % [failures.size(), checks, failures.slice(0, 12)])
		quit(1)


func _check_round(seed_value: int, level: int) -> void:
	var tag := "seed %d level %d: " % [seed_value, level]
	var lab = LAB.new()
	lab.setup(seed_value, level)
	_check(lab.locks_open() == 0, tag + "all locks closed")
	# Trank: eine falsche Mischung leert nur den Kessel.
	_check(lab.potion_targets.size() == (1 if level == 1 else 2), tag + "potion count fits the level")
	for target in lab.potion_targets:
		_check(LAB.MIXES.has(target), tag + "target is a real mix")
		for base in str(target).split("+"):
			_check(lab.bases().has(base), tag + "target uses available bottles")
	var wrong_pair := _wrong_pair(lab)
	_check(lab.pour(wrong_pair[0]) == "", tag + "first bottle waits")
	_check(lab.pour(wrong_pair[1]) == "falsch", tag + "wrong mix bubbles")
	_check(lab.cauldron.is_empty() and lab.potion_index == 0, tag + "wrong mix keeps the recipe")
	_check(lab.gears_left() == 0, tag + "no gears before the potion")
	_check(not lab.toggle_gear(lab.gear_solution[0]), tag + "gear cannot be placed without gears")
	var outcome := ""
	for target in lab.potion_targets:
		var parts: PackedStringArray = str(target).split("+")
		lab.pour(parts[1])
		outcome = lab.pour(parts[0])
	_check(outcome == "fertig" and lab.is_solved("trank"), tag + "right mixes finish the potion")
	_check(lab.inventory.has("zahnrad"), tag + "potion gives the gears")
	_check(lab.pour("rot") == "", tag + "finished cauldron ignores bottles")
	# Reihe: genau eine passende Karte.
	_check(lab.row_options.size() == 4, tag + "four jars to choose from")
	var fits := 0
	for option in lab.row_options:
		if LAB._same_cell(option, lab.row_cells[5]):
			fits += 1
	_check(fits == 1, tag + "exactly one jar fits")
	_check(not lab.choose_row((lab.row_answer + 1) % 4), tag + "wrong jar keeps the lock")
	_check(lab.choose_row(lab.row_answer), tag + "right jar opens the lock")
	# Zahnrad: der kürzeste Weg dreht falsch herum, der Lösungsweg richtig.
	_check(lab.gears_needed == lab.gear_solution.size(), tag + "gear count matches the solution")
	_check(lab.gears_needed >= (2 if level == 1 else 3), tag + "enough gears for the level")
	var shortest: Array = []
	for path in lab._induced_paths(lab.gears_needed + 2):
		if shortest.is_empty() or path.size() < shortest.size():
			shortest = path
	_check(not shortest.is_empty() and shortest.size() < lab.gear_solution.size() + 2, tag + "a shorter trap path exists")
	var trap: Array = shortest.slice(1, shortest.size() - 1)
	for peg in trap:
		lab.toggle_gear(peg)
	var state: Dictionary = lab.gear_state()
	_check(not lab.is_solved("zahnrad"), tag + "trap path does not open the lock")
	_check(int(state["target"]) == -lab.target_direction, tag + "trap path turns the door wheel the wrong way")
	for peg in trap:
		lab.toggle_gear(peg)
	_check(lab.placed.is_empty(), tag + "gears come off again")
	for peg in lab.gear_solution:
		_check(lab.toggle_gear(peg), tag + "solution gear fits")
	_check(lab.is_solved("zahnrad"), tag + "solution turns the door wheel the right way")
	_check(not lab.gear_state()["jammed"], tag + "solution never jams")
	_check(lab.cage_open(), tag + "all three locks open")
	for puzzle in LAB.PUZZLES:
		for stage in [1, 2, 3]:
			_check(lab.hint_text(puzzle, stage).length() > 10, tag + "hint %s %d" % [puzzle, stage])


func _wrong_pair(lab) -> Array:
	var bases: Array[String] = lab.bases()
	for a in bases:
		for b in bases:
			if a != b and LAB.mix_key(a, b) != lab.potion_targets[0]:
				return [a, b]
	return ["rot", "rot"]


func _check_save() -> void:
	var lab = LAB.new()
	lab.setup(77, 2)
	lab.find_card()
	var first: PackedStringArray = str(lab.potion_targets[0]).split("+")
	lab.pour(first[0])
	lab.pour(first[1])
	var loaded = LAB.new()
	_check(loaded.from_dict(JSON.parse_string(JSON.stringify(lab.to_dict()))), "lab save loads")
	_check(loaded.card_found and loaded.potion_index == 1, "potion progress survives saving")
	var second: PackedStringArray = str(loaded.potion_targets[1]).split("+")
	loaded.pour(second[0])
	loaded.pour(second[1])
	loaded.toggle_gear(loaded.gear_solution[0])
	var again = LAB.new()
	_check(again.from_dict(JSON.parse_string(JSON.stringify(loaded.to_dict()))), "second lab save loads")
	_check(again.is_solved("trank") and again.placed == [loaded.gear_solution[0]], "placed gear survives saving")
	_check(again.gears_left() == again.gears_needed - 1, "gear count survives saving")
	var broken = LAB.new()
	_check(not broken.from_dict({"version": 3, "seed": 1}), "unknown lab save starts fresh")
	_check(broken.from_dict({"version": 1, "seed": 5, "placed": [[1, 1]]}), "partial lab save loads")
	_check(broken.placed.is_empty(), "gears need the potion even in a forged save")
