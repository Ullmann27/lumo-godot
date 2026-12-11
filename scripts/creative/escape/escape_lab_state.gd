extends RefCounted
## Lumos Escape Room, Raum 2: das Zauberlabor. Reine Rätsel-Logik ohne Szene.
## Drei Schlösser: der Zaubertrank (Raum-Rätsel: Rezeptkarte im Raum finden,
## zwei Farben in den Kessel gießen), die Glasreihe (IQ-Rätsel: was kommt als
## Nächstes?) und die Zahnradwand (Logik zum Bauen: Zahnräder so setzen, dass
## sich das Türrad in die richtige Richtung dreht).
##
## Keine Sterne, kein Lernfortschritt, keine Bewertung.

const SAVE_VERSION := 1
const PUZZLES := ["trank", "reihe", "zahnrad"]
const TOKENS_STATE = preload("res://scripts/creative/escape/escape_state.gd")

## Grundfarben in den Flaschen; Weiß nur ab Klasse 3.
const BASES := {
	"rot": {"name": "Rot", "color": Color("e5484d")},
	"gelb": {"name": "Gelb", "color": Color("f5c542")},
	"blau": {"name": "Blau", "color": Color("3e8ef7")},
	"weiss": {"name": "Weiß", "color": Color("f4f1ea")},
}
## Mischungen aus genau zwei Flaschen (Schlüssel alphabetisch sortiert).
const MIXES := {
	"gelb+rot": {"id": "orange", "name": "Orange", "color": Color("f28c28")},
	"blau+gelb": {"id": "gruen", "name": "Grün", "color": Color("46c46d")},
	"blau+rot": {"id": "lila", "name": "Lila", "color": Color("a46ef0")},
	"rot+weiss": {"id": "rosa", "name": "Rosa", "color": Color("f6a5c0")},
	"blau+weiss": {"id": "hellblau", "name": "Hellblau", "color": Color("9fd3ff")},
	"gelb+weiss": {"id": "hellgelb", "name": "Hellgelb", "color": Color("fff1a6")},
}
const LEVEL_ONE_MIXES := ["gelb+rot", "blau+gelb", "blau+rot"]

## Zahnradwand: Dreiecksgitter, damit es Wege mit gerader und ungerader
## Länge gibt. Jedes Zahnrad dreht sich andersherum als sein Nachbar.
const CLOCKWISE := 1
const COUNTER := -1

var seed_value: int = 0
var level: int = 1
var solved: Dictionary = {}
var inventory: Array[String] = []
var hints_used: Dictionary = {}
var finished: bool = false

# Trank
var card_found: bool = false
var potion_targets: Array[String] = []  # MIXES-Schlüssel, nacheinander
var potion_index: int = 0
var cauldron: Array[String] = []
var last_mix: String = ""

# Reihe
var row_cells: Array = []  # 6 Zellen {shape, color, count}; die letzte ist gesucht
var row_options: Array = []
var row_answer: int = 0
var row_rule: String = ""

# Zahnrad
var lattice: Vector2i = Vector2i(4, 3)  # Spalten, Reihen
var pegs: Array[Vector2i] = []
var motor_peg: Vector2i
var target_peg: Vector2i
var target_direction: int = CLOCKWISE
var gears_needed: int = 2
var placed: Array[Vector2i] = []
var gear_solution: Array[Vector2i] = []


func setup(new_seed: int, new_level: int) -> void:
	seed_value = new_seed
	level = clampi(new_level, 1, 2)
	solved.clear()
	inventory.clear()
	hints_used.clear()
	finished = false
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value * 7919 + 2
	_make_potions(rng)
	_make_row(rng)
	_make_gears(rng)


func is_solved(puzzle: String) -> bool:
	return bool(solved.get(puzzle, false))


func locks_open() -> int:
	var count := 0
	for puzzle in PUZZLES:
		if is_solved(puzzle):
			count += 1
	return count


func cage_open() -> bool:
	return locks_open() == PUZZLES.size()


# ------------------------------------------------------------- Trank ---


func _make_potions(rng: RandomNumberGenerator) -> void:
	var pool: Array = LEVEL_ONE_MIXES.duplicate() if level == 1 else MIXES.keys()
	TOKENS_STATE._shuffle(pool, rng)
	potion_targets.clear()
	for i in range(1 if level == 1 else 2):
		potion_targets.append(str(pool[i]))
	potion_index = 0
	cauldron.clear()
	card_found = false
	last_mix = ""


func bases() -> Array[String]:
	var names: Array[String] = ["rot", "gelb", "blau"]
	if level == 2:
		names.append("weiss")
	return names


static func mix_key(a: String, b: String) -> String:
	var pair := [a, b]
	pair.sort()
	return "%s+%s" % pair


func current_target() -> Dictionary:
	if potion_index >= potion_targets.size():
		return {}
	return MIXES[potion_targets[potion_index]]


func find_card() -> void:
	card_found = true


## Eine Flasche in den Kessel gießen. Ergebnis: "" (wartet auf die zweite
## Farbe), "richtig", "falsch" (Kessel blubbert und wird wieder leer) oder
## "fertig" (alle Tränke gebraut).
func pour(base: String) -> String:
	if is_solved("trank") or not bases().has(base):
		return ""
	cauldron.append(base)
	if cauldron.size() < 2:
		return ""
	var key := mix_key(cauldron[0], cauldron[1])
	cauldron.clear()
	last_mix = key if MIXES.has(key) else ""
	if key != potion_targets[potion_index]:
		return "falsch"
	potion_index += 1
	if potion_index < potion_targets.size():
		return "richtig"
	solved["trank"] = true
	if not inventory.has("zahnrad"):
		inventory.append("zahnrad")
	return "fertig"


# ------------------------------------------------------------- Reihe ---


func _make_row(rng: RandomNumberGenerator) -> void:
	var rules: Array = ["farbe", "form", "anzahl"] if level == 1 else ["form_farbe", "anzahl_rueck", "form_anzahl"]
	row_rule = str(rules[rng.randi_range(0, rules.size() - 1)])
	var shapes := [0, 1, 2, 3]
	var colors := [0, 1, 2, 3]
	TOKENS_STATE._shuffle(shapes, rng)
	TOKENS_STATE._shuffle(colors, rng)
	var fixed_count := rng.randi_range(1, 2)
	row_cells.clear()
	for i in range(6):
		var cell := {"shape": shapes[0], "color": colors[0], "count": fixed_count}
		match row_rule:
			"farbe":
				cell["color"] = colors[i % 2]
			"form":
				cell["shape"] = shapes[i % 3]
			"anzahl":
				cell["count"] = 1 + i % 3
			"form_farbe":
				cell["shape"] = shapes[i % 2]
				cell["color"] = colors[i % 3]
			"anzahl_rueck":
				cell["count"] = 3 - i % 3
				cell["color"] = colors[i % 2]
			"form_anzahl":
				cell["shape"] = shapes[i % 3]
				cell["count"] = 1 + i % 2
		row_cells.append(cell)
	var answer: Dictionary = row_cells[5]
	var options: Array = [answer.duplicate()]
	var guard := 0
	while options.size() < 4 and guard < 200:
		guard += 1
		var wrong: Dictionary = answer.duplicate()
		match rng.randi_range(0, 2):
			0:
				wrong["shape"] = (int(wrong["shape"]) + rng.randi_range(1, 3)) % 4
			1:
				wrong["color"] = (int(wrong["color"]) + rng.randi_range(1, 3)) % 4
			2:
				wrong["count"] = 1 + (int(wrong["count"]) + rng.randi_range(0, 1)) % 3
		var duplicate := false
		for option in options:
			if _same_cell(option, wrong):
				duplicate = true
		if not duplicate:
			options.append(wrong)
	TOKENS_STATE._shuffle(options, rng)
	row_options = options
	for i in range(row_options.size()):
		if _same_cell(row_options[i], answer):
			row_answer = i


static func _same_cell(a: Dictionary, b: Dictionary) -> bool:
	return int(a["shape"]) == int(b["shape"]) and int(a["color"]) == int(b["color"]) and int(a["count"]) == int(b["count"])


func choose_row(option: int) -> bool:
	if is_solved("reihe") or option < 0 or option >= row_options.size():
		return false
	if option != row_answer:
		return false
	solved["reihe"] = true
	return true


# ----------------------------------------------------------- Zahnrad ---


static func neighbors(peg: Vector2i) -> Array[Vector2i]:
	# Versetzte Reihen (ungerade Reihen um eine halbe Breite nach rechts).
	var odd := peg.y % 2 == 1
	var result: Array[Vector2i] = [peg + Vector2i(1, 0), peg + Vector2i(-1, 0)]
	for dy in [-1, 1]:
		if odd:
			result.append(peg + Vector2i(0, dy))
			result.append(peg + Vector2i(1, dy))
		else:
			result.append(peg + Vector2i(-1, dy))
			result.append(peg + Vector2i(0, dy))
	return result


static func peg_position(peg: Vector2i) -> Vector2:
	return Vector2(float(peg.x) + (0.5 if peg.y % 2 == 1 else 0.0), float(peg.y) * 0.866)


func _make_gears(rng: RandomNumberGenerator) -> void:
	lattice = Vector2i(4, 3) if level == 1 else Vector2i(5, 4)
	var max_gears := 3 if level == 1 else 4
	for attempt in range(400):
		pegs.clear()
		for y in range(lattice.y):
			for x in range(lattice.x):
				pegs.append(Vector2i(x, y))
		motor_peg = Vector2i(0, rng.randi_range(0, lattice.y - 1))
		target_peg = Vector2i(lattice.x - 1, rng.randi_range(0, lattice.y - 1))
		# Ein paar Stifte fehlen, damit jede Wand anders aussieht.
		var holes := rng.randi_range(1, 2) if level == 1 else rng.randi_range(2, 4)
		for i in range(holes):
			var peg := pegs[rng.randi_range(0, pegs.size() - 1)]
			if peg != motor_peg and peg != target_peg:
				pegs.erase(peg)
		var paths := _induced_paths(max_gears + 2)
		if paths.is_empty():
			continue
		var shortest: Array = paths[0]
		for path in paths:
			if path.size() < shortest.size():
				shortest = path
		# Gesucht ist die andere Drehrichtung als beim kürzesten Weg: wer nur
		# den kurzen Weg baut, sieht das Türrad falsch herum drehen.
		var wanted_parity := (shortest.size() - 1 + 1) % 2
		var best: Array = []
		for path in paths:
			if (path.size() - 1) % 2 == wanted_parity and (best.is_empty() or path.size() < best.size()):
				best = path
		if best.is_empty() or best.size() - 2 > max_gears or best.size() - 2 < (2 if level == 1 else 3):
			continue
		target_direction = CLOCKWISE if (best.size() - 1) % 2 == 0 else COUNTER
		gears_needed = best.size() - 2
		gear_solution.clear()
		for i in range(1, best.size() - 1):
			gear_solution.append(best[i])
		placed.clear()
		return
	assert(false, "Zahnradwand ohne Lösung")


## Alle sehnenfreien Wege vom Motor zum Türrad bis zu einer Länge (Knoten).
func _induced_paths(max_nodes: int) -> Array:
	var found: Array = []
	var path: Array[Vector2i] = [motor_peg]
	_walk(path, max_nodes, found)
	return found


func _walk(path: Array[Vector2i], max_nodes: int, found: Array) -> void:
	var last: Vector2i = path[path.size() - 1]
	if last == target_peg:
		found.append(path.duplicate())
		return
	if path.size() >= max_nodes:
		return
	for next in neighbors(last):
		if not pegs.has(next) or path.has(next):
			continue
		# Sehnenfrei: der neue Stift berührt nur seinen Vorgänger.
		var touches := false
		for i in range(path.size() - 1):
			if neighbors(path[i]).has(next):
				touches = true
				break
		if touches:
			continue
		path.append(next)
		_walk(path, max_nodes, found)
		path.pop_back()


func gears_left() -> int:
	if not inventory.has("zahnrad") and not is_solved("zahnrad"):
		return 0
	return maxi(0, gears_needed - placed.size())


## Antippen eines Stifts: Zahnrad aufstecken oder wieder abnehmen.
func toggle_gear(peg: Vector2i) -> bool:
	if is_solved("zahnrad") or not pegs.has(peg) or peg == motor_peg or peg == target_peg:
		return false
	if placed.has(peg):
		placed.erase(peg)
		return true
	if gears_left() <= 0:
		return false
	placed.append(peg)
	_check_gears()
	return true


## Wie sich alles dreht: {turning: {Stift: Richtung}, jammed, target}.
## Bilden Zahnräder einen Kreis mit ungerader Zahl, klemmen sie.
func gear_state() -> Dictionary:
	var occupied := {motor_peg: true, target_peg: true}
	for peg in placed:
		occupied[peg] = true
	var turning := {motor_peg: CLOCKWISE}
	var queue: Array[Vector2i] = [motor_peg]
	var jammed := false
	while not queue.is_empty():
		var peg: Vector2i = queue.pop_front()
		for next in neighbors(peg):
			if not occupied.has(next):
				continue
			var direction: int = -int(turning[peg])
			if turning.has(next):
				if int(turning[next]) != direction:
					jammed = true
				continue
			turning[next] = direction
			queue.append(next)
	return {
		"turning": {} if jammed else turning,
		"jammed": jammed,
		"target": 0 if jammed else int(turning.get(target_peg, 0)),
	}


func _check_gears() -> void:
	var state := gear_state()
	if int(state["target"]) == target_direction:
		solved["zahnrad"] = true
		inventory.erase("zahnrad")


# ------------------------------------------------------------ Hinweise ---


func hint(puzzle: String) -> String:
	var stage := mini(int(hints_used.get(puzzle, 0)) + 1, 3)
	hints_used[puzzle] = stage
	return hint_text(puzzle, stage)


func hint_text(puzzle: String, stage: int) -> String:
	match puzzle:
		"trank":
			if not card_found:
				return [
					"Irgendwo im Labor hängt ein Rezept. Schau dich gut um!",
					"Das Rezept ist eine kleine Karte mit einem Farbklecks.",
					"Schau an der Tafel nach. Dort steckt die Rezeptkarte.",
				][stage - 1]
			var target := current_target()
			var name: String = str(target.get("name", ""))
			var parts: PackedStringArray = str(potion_targets[mini(potion_index, potion_targets.size() - 1)]).split("+")
			return [
				"Der Trank soll %s werden. Welche zwei Farben ergeben zusammen %s?" % [name, name],
				"Eine der beiden Farben ist %s." % BASES[parts[0]]["name"],
				"Gieß %s und %s in den Kessel." % [BASES[parts[0]]["name"], BASES[parts[1]]["name"]],
			][stage - 1]
		"reihe":
			return [
				"Schau, was sich in der Reihe wiederholt.",
				_row_hint(),
				_row_last_hint(),
			][stage - 1]
		"zahnrad":
			if not inventory.has("zahnrad") and not is_solved("zahnrad") and placed.is_empty():
				return [
					"Für die Zahnradwand brauchen wir Zahnräder. Vielleicht aus dem Zaubertrank?",
					"Wenn der Trank fertig ist, taucht etwas im Kessel auf.",
					"Braue zuerst den Trank. Dann bekommst du die Zahnräder.",
				][stage - 1]
			return [
				"Jedes Zahnrad dreht sich andersherum als sein Nachbar. Der Pfeil zeigt, wie sich das Türrad drehen soll.",
				"Du hast genau %d Zahnräder. Der kürzeste Weg dreht das Türrad falsch herum, nimm einen Umweg." % gears_needed,
				"Steck ein Zahnrad auf den leuchtenden Stift. Er gehört zum richtigen Weg.",
			][stage - 1]
	return ""


func _row_hint() -> String:
	match row_rule:
		"farbe", "form_farbe":
			return "Achte auf die Farben: welche Farbe kommt nach der letzten?"
		"form", "form_anzahl":
			return "Achte auf die Formen: sie kommen immer in derselben Reihenfolge."
		_:
			return "Zähl die Zeichen in jedem Glas: wie viele kommen als Nächstes?"


func _row_last_hint() -> String:
	var last: Dictionary = row_cells[5]
	for place in range(4, -1, -1):
		if _same_cell(row_cells[place], last):
			return "Das gesuchte Glas sieht genauso aus wie das Glas an Platz %d." % (place + 1)
	# Form und Farbe wiederholen sich in verschiedenen Abständen.
	var shape_place := 1
	var color_place := 1
	for place in range(4, -1, -1):
		if int(row_cells[place]["shape"]) == int(last["shape"]) and int(row_cells[place]["count"]) == int(last["count"]):
			shape_place = place + 1
			break
	for place in range(4, -1, -1):
		if int(row_cells[place]["color"]) == int(last["color"]):
			color_place = place + 1
			break
	return "Die Form wie an Platz %d, die Farbe wie an Platz %d." % [shape_place, color_place]


## Der Stift für den dritten Hinweis: ein Stift des Lösungswegs ohne Zahnrad.
func hint_peg() -> Vector2i:
	for peg in gear_solution:
		if not placed.has(peg):
			return peg
	return Vector2i(-1, -1)


# ----------------------------------------------------------- Speichern ---


func to_dict() -> Dictionary:
	var placed_list: Array = []
	for peg in placed:
		placed_list.append([peg.x, peg.y])
	return {
		"version": SAVE_VERSION,
		"seed": seed_value,
		"level": level,
		"solved": solved.duplicate(),
		"inventory": Array(inventory),
		"hints": hints_used.duplicate(),
		"finished": finished,
		"card_found": card_found,
		"potion_index": potion_index,
		"placed": placed_list,
	}


func from_dict(data: Dictionary) -> bool:
	if int(data.get("version", 0)) != SAVE_VERSION or not data.has("seed"):
		return false
	setup(int(data["seed"]), int(data.get("level", 1)))
	var saved_solved: Dictionary = data.get("solved", {})
	for puzzle in PUZZLES:
		if bool(saved_solved.get(puzzle, false)):
			solved[puzzle] = true
	card_found = bool(data.get("card_found", false))
	potion_index = 0 if is_solved("trank") == false else potion_targets.size()
	if not is_solved("trank"):
		potion_index = clampi(int(data.get("potion_index", 0)), 0, potion_targets.size() - 1)
	var hints: Dictionary = data.get("hints", {})
	for puzzle in PUZZLES:
		if hints.has(puzzle):
			hints_used[puzzle] = clampi(int(hints[puzzle]), 0, 3)
	# Zahnräder gibt es nur aus dem fertigen Trank.
	if is_solved("trank") and not is_solved("zahnrad"):
		inventory.append("zahnrad")
		for item in data.get("placed", []):
			if item is Array and item.size() == 2:
				var peg := Vector2i(int(item[0]), int(item[1]))
				if pegs.has(peg) and peg != motor_peg and peg != target_peg and not placed.has(peg) and placed.size() < gears_needed:
					placed.append(peg)
	if is_solved("zahnrad"):
		placed = gear_solution.duplicate()
	finished = bool(data.get("finished", false)) and cage_open()
	return true
