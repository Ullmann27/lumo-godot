extends RefCounted
## Lumos Escape Room: die reine Rätsel-Logik, ohne Szene, damit sie geprüft
## werden kann. Baby-Lumo sitzt im Zauberkäfig der Bibliothek; drei Schlösser
## öffnen ihn: die Code-Truhe (Raum-Rätsel), der Zauberrahmen (IQ-Rätsel) und
## der Lichtstrahl (Logik zum Bauen).
##
## Keine Sterne, kein Lernfortschritt, keine Bewertung: gespeichert wird nur,
## wie weit das Kind im Escape Room gekommen ist.

const SAVE_VERSION := 1
const ROOMS := ["bibliothek"]
const ROOM_PUZZLES := {"bibliothek": ["truhe", "rahmen", "licht"]}

## Buchfarben mit eigenem Zeichen, damit niemand nur über die Farbe raten muss.
const BOOK_COLORS := [
	{"id": "rot", "name": "rote", "color": Color("e5484d"), "symbol": "Herz"},
	{"id": "blau", "name": "blaue", "color": Color("3e8ef7"), "symbol": "Tropfen"},
	{"id": "gruen", "name": "grüne", "color": Color("46c46d"), "symbol": "Blatt"},
	{"id": "gelb", "name": "gelbe", "color": Color("f5c542"), "symbol": "Sonne"},
	{"id": "lila", "name": "lila", "color": Color("a46ef0"), "symbol": "Mond"},
]
const SHAPES := ["Kreis", "Dreieck", "Quadrat", "Stern"]
const SHAPE_ARTICLE := ["einen", "ein", "ein", "einen"]
const MATRIX_COLORS := [
	{"id": "rot", "name": "roten", "neuter": "rotes", "plural": "rote", "color": Color("e5484d")},
	{"id": "blau", "name": "blauen", "neuter": "blaues", "plural": "blaue", "color": Color("3e8ef7")},
	{"id": "gruen", "name": "grünen", "neuter": "grünes", "plural": "grüne", "color": Color("46c46d")},
	{"id": "gelb", "name": "gelben", "neuter": "gelbes", "plural": "gelbe", "color": Color("f5c542")},
]
## Spiegel: "/" und "\". Ein leerer Halter lässt das Licht gerade durch.
const MIRROR_SLASH := 0
const MIRROR_BACKSLASH := 1
const MIRROR_EMPTY := -1
const RIGHT := Vector2i(1, 0)
const LEFT := Vector2i(-1, 0)
const UP := Vector2i(0, -1)
const DOWN := Vector2i(0, 1)

var seed_value: int = 0
## 1 = Klasse 1–2, 2 = Klasse 3–4.
var level: int = 1
var room_index: int = 0
var solved: Dictionary = {}
var inventory: Array[String] = []
var hints_used: Dictionary = {}
var finished: bool = false

# Truhe
var books: Array = []  # [{color_index, stars}] in Regal-Reihenfolge
var banner: Array[int] = []  # Reihenfolge der Buchfarben auf der Fahne
var chest_digits: Array[int] = [0, 0, 0]

# Rahmen
var matrix_cells: Array = []  # 9 Zellen {shape, color, count}
var matrix_missing: int = 8
var matrix_options: Array = []  # 4 Zellen
var matrix_answer: int = 0
var matrix_rule_count: bool = false

# Licht
var grid_size := Vector2i(4, 3)
var lamp_row: int = 0
var target_column: int = 0
var mirrors: Dictionary = {}  # Vector2i -> Ausrichtung
var mirror_solution: Dictionary = {}
var empty_holder := Vector2i(-1, -1)
var mirror_placed: bool = false


func setup(new_seed: int, new_level: int) -> void:
	seed_value = new_seed
	level = clampi(new_level, 1, 2)
	room_index = 0
	solved = {}
	inventory = []
	hints_used = {}
	finished = false
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	_make_books(rng)
	_make_matrix(rng)
	_make_light(rng)


static func level_for_grade(grade: int) -> int:
	return 2 if grade >= 3 else 1


func room_id() -> String:
	return ROOMS[clampi(room_index, 0, ROOMS.size() - 1)]


func is_solved(puzzle: String) -> bool:
	return bool(solved.get(puzzle, false))


func locks_open() -> int:
	var count := 0
	for puzzle in ROOM_PUZZLES[room_id()]:
		if is_solved(puzzle):
			count += 1
	return count


func cage_open() -> bool:
	return locks_open() == ROOM_PUZZLES[room_id()].size()


# ---------------------------------------------------------------- Truhe ---


func _make_books(rng: RandomNumberGenerator) -> void:
	var colors := range(BOOK_COLORS.size())
	_shuffle(colors, rng)
	var max_stars := 5 if level == 1 else 9
	var counts: Array[int] = []
	while counts.size() < 3:
		var value := rng.randi_range(1, max_stars)
		if not counts.has(value):
			counts.append(value)
	books = []
	for i in range(3):
		books.append({"color_index": int(colors[i]), "stars": counts[i]})
	# Die Fahne zeigt die Farben in einer anderen Reihenfolge als das Regal.
	var order: Array = [0, 1, 2]
	while order == [0, 1, 2]:
		_shuffle(order, rng)
	banner = []
	for i in order:
		banner.append(int(books[i]["color_index"]))
	chest_digits = [0, 0, 0]


func chest_code() -> Array[int]:
	var code: Array[int] = []
	for color_index in banner:
		for book in books:
			if int(book["color_index"]) == color_index:
				code.append(int(book["stars"]))
	return code


func turn_dial(dial: int, step: int = 1) -> void:
	if is_solved("truhe") or dial < 0 or dial > 2:
		return
	chest_digits[dial] = posmod(chest_digits[dial] + step, 10)


## Prüft die eingestellten Ziffern. Richtig: Truhe offen, Spiegel ins Gepäck.
func try_chest() -> bool:
	if is_solved("truhe"):
		return true
	if chest_digits != chest_code():
		return false
	solved["truhe"] = true
	if not inventory.has("spiegel"):
		inventory.append("spiegel")
	return true


# --------------------------------------------------------------- Rahmen ---


func _make_matrix(rng: RandomNumberGenerator) -> void:
	matrix_rule_count = level == 2
	var shapes := range(SHAPES.size())
	_shuffle(shapes, rng)
	var colors := range(MATRIX_COLORS.size())
	_shuffle(colors, rng)
	matrix_cells = []
	for row in range(3):
		for column in range(3):
			matrix_cells.append({
				"shape": int(shapes[row]),
				"color": int(colors[column]),
				"count": column + 1 if matrix_rule_count else 1,
			})
	matrix_missing = rng.randi_range(0, 8) if level == 2 else 8
	var answer: Dictionary = matrix_cells[matrix_missing]
	var options: Array = [answer.duplicate()]
	# Jede falsche Karte weicht in genau einer Eigenschaft ab.
	var wrong_shape: Dictionary = answer.duplicate()
	wrong_shape["shape"] = int(shapes[3])
	options.append(wrong_shape)
	var wrong_color: Dictionary = answer.duplicate()
	wrong_color["color"] = int(colors[(colors.find(answer["color"]) + 1) % 3])
	options.append(wrong_color)
	var wrong_third: Dictionary = answer.duplicate()
	if matrix_rule_count:
		wrong_third["count"] = 1 + posmod(int(answer["count"]), 3)
	else:
		wrong_third["shape"] = int(shapes[(shapes.find(answer["shape"]) + 1) % 3])
	options.append(wrong_third)
	_shuffle(options, rng)
	matrix_options = options
	for i in range(options.size()):
		if _same_cell(options[i], answer):
			matrix_answer = i


func _same_cell(a: Dictionary, b: Dictionary) -> bool:
	return a["shape"] == b["shape"] and a["color"] == b["color"] and a["count"] == b["count"]


func choose_matrix(option: int) -> bool:
	if is_solved("rahmen"):
		return true
	if option != matrix_answer:
		return false
	solved["rahmen"] = true
	return true


func describe_cell(cell: Dictionary) -> String:
	var shape := int(cell["shape"])
	var color: Dictionary = MATRIX_COLORS[int(cell["color"])]
	var count := int(cell["count"])
	if count == 1:
		var adjective: String = color["neuter"] if SHAPE_ARTICLE[shape] == "ein" else color["name"]
		return "%s %s %s" % [SHAPE_ARTICLE[shape], adjective, SHAPES[shape]]
	return "%d %s %s" % [count, color["plural"], _plural(shape)]


func _plural(shape: int) -> String:
	return ["Kreise", "Dreiecke", "Quadrate", "Sterne"][shape]


# ---------------------------------------------------------------- Licht ---


func _make_light(rng: RandomNumberGenerator) -> void:
	grid_size = Vector2i(4, 3) if level == 1 else Vector2i(5, 4)
	var min_turns := 2 if level == 1 else 3
	for _attempt in range(400):
		var path := _random_beam_path(rng)
		if path.is_empty() or int(path["turns"]) < min_turns:
			continue
		mirror_solution = path["mirrors"]
		lamp_row = int(path["lamp_row"])
		target_column = int(path["target_column"])
		break
	assert(not mirror_solution.is_empty(), "escape: no light path generated")
	mirrors = {}
	var cells: Array = mirror_solution.keys()
	cells.sort_custom(func(a, b): return a.y < b.y or (a.y == b.y and a.x < b.x))
	empty_holder = cells[rng.randi_range(0, cells.size() - 1)]
	for cell in cells:
		mirrors[cell] = MIRROR_EMPTY if cell == empty_holder else rng.randi_range(0, 1)
	# Mindestens ein vorhandener Spiegel steht anfangs falsch.
	var wrong := false
	for cell in cells:
		if cell != empty_holder and mirrors[cell] != mirror_solution[cell]:
			wrong = true
	if not wrong:
		for cell in cells:
			if cell != empty_holder:
				mirrors[cell] = 1 - int(mirror_solution[cell])
				break
	mirror_placed = false


## Zufälliger Lichtweg: von der Lampe links, oben hinaus zum Käfig-Kristall.
## Jede Zelle wird höchstens einmal betreten; an jeder Abbiegung steht ein Spiegel.
func _random_beam_path(rng: RandomNumberGenerator) -> Dictionary:
	var row := rng.randi_range(0, grid_size.y - 1)
	var cell := Vector2i(0, row)
	var direction := RIGHT
	var visited := {cell: true}
	var turns := {}
	for _step in range(grid_size.x * grid_size.y * 2):
		var options: Array = [UP, DOWN] if direction.y == 0 else [RIGHT, LEFT]
		_shuffle(options, rng)
		# Meist abbiegen, manchmal geradeaus: so entstehen mehrere Spiegel.
		if rng.randf() < 0.4:
			options.push_front(direction)
		else:
			options.push_back(direction)
		var moved := false
		for next_direction in options:
			var next: Vector2i = cell + next_direction
			if next_direction == UP and next.y < 0:
				if next_direction != direction:
					turns[cell] = _mirror_for(direction, next_direction)
				return {
					"mirrors": turns,
					"turns": turns.size(),
					"lamp_row": row,
					"target_column": cell.x,
				}
			if next.x < 0 or next.y < 0 or next.x >= grid_size.x or next.y >= grid_size.y:
				continue
			if visited.has(next):
				continue
			if next_direction != direction:
				turns[cell] = _mirror_for(direction, next_direction)
			visited[next] = true
			cell = next
			direction = next_direction
			moved = true
			break
		if not moved:
			return {}
	return {}


static func _mirror_for(incoming: Vector2i, outgoing: Vector2i) -> int:
	# "/": rechts→oben, links→unten, unten→links, oben→rechts.
	if (incoming == RIGHT and outgoing == UP) or (incoming == LEFT and outgoing == DOWN):
		return MIRROR_SLASH
	if (incoming == DOWN and outgoing == LEFT) or (incoming == UP and outgoing == RIGHT):
		return MIRROR_SLASH
	return MIRROR_BACKSLASH


static func reflect(direction: Vector2i, mirror: int) -> Vector2i:
	if mirror == MIRROR_SLASH:
		return Vector2i(direction.y, direction.x) * -1
	if mirror == MIRROR_BACKSLASH:
		return Vector2i(direction.y, direction.x)
	return direction


## Verfolgt den Strahl. Ergebnis: besuchte Zellen und wo er das Feld verlässt.
func trace() -> Dictionary:
	var cell := Vector2i(0, lamp_row)
	var direction := RIGHT
	var cells: Array[Vector2i] = []
	for _step in range(grid_size.x * grid_size.y * 4):
		cells.append(cell)
		if mirrors.has(cell):
			direction = reflect(direction, int(mirrors[cell]))
		var next := cell + direction
		if next.x < 0 or next.y < 0 or next.x >= grid_size.x or next.y >= grid_size.y:
			return {"cells": cells, "exit": next, "direction": direction}
		cell = next
	return {"cells": cells, "exit": Vector2i(-99, -99), "direction": direction}


func beam_reaches_crystal() -> bool:
	var result := trace()
	return result["exit"] == Vector2i(target_column, -1) and result["direction"] == UP


## Setzt den Spiegel aus der Truhe in den leeren Halter.
func place_mirror() -> bool:
	if mirror_placed or not inventory.has("spiegel"):
		return false
	mirror_placed = true
	inventory.erase("spiegel")
	mirrors[empty_holder] = MIRROR_SLASH
	_check_light()
	return true


## Dreht einen Spiegel. Der leere Halter dreht sich erst mit eingesetztem Spiegel.
func rotate_mirror(cell: Vector2i) -> bool:
	if is_solved("licht") or not mirrors.has(cell):
		return false
	if cell == empty_holder and not mirror_placed:
		return false
	mirrors[cell] = 1 - int(mirrors[cell])
	_check_light()
	return true


func _check_light() -> void:
	if mirror_placed and beam_reaches_crystal():
		solved["licht"] = true


## Für Hinweisstufe 3: der erste Spiegel auf dem richtigen Weg, der falsch steht.
func first_wrong_mirror() -> Vector2i:
	for cell in _solution_order():
		if cell == empty_holder and not mirror_placed:
			return cell
		if int(mirrors[cell]) != int(mirror_solution[cell]):
			return cell
	return Vector2i(-1, -1)


func _solution_order() -> Array:
	var order: Array = []
	var cell := Vector2i(0, lamp_row)
	var direction := RIGHT
	for _step in range(grid_size.x * grid_size.y * 4):
		if mirror_solution.has(cell):
			order.append(cell)
			direction = reflect(direction, int(mirror_solution[cell]))
		cell += direction
		if cell.x < 0 or cell.y < 0 or cell.x >= grid_size.x or cell.y >= grid_size.y:
			break
	return order


# ---------------------------------------------------------------- Hilfe ---


## Hinweise in drei Stufen; jede Stufe verrät ein bisschen mehr.
func hint(puzzle: String) -> String:
	var used := mini(int(hints_used.get(puzzle, 0)) + 1, 3)
	hints_used[puzzle] = used
	return hint_text(puzzle, used)


func hint_text(puzzle: String, stage: int) -> String:
	match puzzle:
		"truhe":
			if stage == 1:
				return "In den leuchtenden Büchern stecken Sterne. Tipp sie an und zähl nach!"
			if stage == 2:
				return "Die Fahne über der Tür zeigt, in welcher Reihenfolge die Farben kommen."
			var first: Dictionary = BOOK_COLORS[banner[0]]
			return "Die erste Zahl ist %d: so viele Sterne hat das %s Buch." % [
				chest_code()[0], first["name"]
			]
		"rahmen":
			if stage == 1:
				return "Schau, was in jeder Reihe gleich bleibt."
			if stage == 2:
				if matrix_rule_count:
					return "Von links nach rechts kommt immer eins dazu. Und jede Spalte hat ihre Farbe."
				return "In jeder Spalte bleibt die Farbe gleich."
			return "Gesucht ist %s." % describe_cell(matrix_cells[matrix_missing])
		"licht":
			if not mirror_placed:
				if stage == 1:
					return "Ein Spiegelhalter ist leer. Vielleicht ist in der Truhe etwas Passendes?"
				return "Hol zuerst den Spiegel aus der Truhe und setz ihn in den leeren Halter."
			if stage == 1:
				return "Tipp einen Spiegel an, dann dreht er sich."
			if stage == 2:
				return "Folge dem Licht von der Lampe aus. Wo biegt es falsch ab?"
			return "Der leuchtende Spiegel steht noch falsch. Dreh ihn einmal!"
	return ""


# ------------------------------------------------------------- Speichern ---


func to_dict() -> Dictionary:
	var mirror_list: Array = []
	for cell in mirrors:
		mirror_list.append([cell.x, cell.y, int(mirrors[cell])])
	return {
		"version": SAVE_VERSION,
		"seed": seed_value,
		"level": level,
		"room": room_index,
		"solved": solved.duplicate(),
		"inventory": inventory.duplicate(),
		"hints": hints_used.duplicate(),
		"finished": finished,
		"chest_digits": chest_digits.duplicate(),
		"mirrors": mirror_list,
		"mirror_placed": mirror_placed,
	}


## Lädt einen Spielstand. Unbekannte oder kaputte Stände ergeben ein neues Spiel.
func from_dict(data: Dictionary) -> bool:
	if int(data.get("version", 0)) != SAVE_VERSION or not data.has("seed"):
		return false
	setup(int(data["seed"]), int(data.get("level", 1)))
	room_index = clampi(int(data.get("room", 0)), 0, ROOMS.size() - 1)
	for puzzle in (data.get("solved", {}) as Dictionary):
		if ROOM_PUZZLES[room_id()].has(puzzle) and bool(data["solved"][puzzle]):
			solved[puzzle] = true
	for item in data.get("inventory", []):
		if str(item) == "spiegel" and not inventory.has("spiegel"):
			inventory.append("spiegel")
	for puzzle in (data.get("hints", {}) as Dictionary):
		hints_used[str(puzzle)] = clampi(int(data["hints"][puzzle]), 0, 3)
	finished = bool(data.get("finished", false))
	var digits: Array = data.get("chest_digits", [])
	if digits.size() == 3:
		for i in range(3):
			chest_digits[i] = posmod(int(digits[i]), 10)
	mirror_placed = bool(data.get("mirror_placed", false)) and is_solved("truhe")
	if mirror_placed:
		inventory.erase("spiegel")
	for entry in data.get("mirrors", []):
		if entry is Array and entry.size() == 3:
			var cell := Vector2i(int(entry[0]), int(entry[1]))
			if mirrors.has(cell):
				var value := int(entry[2])
				if cell == empty_holder and not mirror_placed:
					value = MIRROR_EMPTY
				elif value != MIRROR_SLASH and value != MIRROR_BACKSLASH:
					continue
				mirrors[cell] = value
	if is_solved("truhe") and not mirror_placed and not inventory.has("spiegel"):
		inventory.append("spiegel")
	return true


static func _shuffle(items: Array, rng: RandomNumberGenerator) -> void:
	for i in range(items.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var swap = items[i]
		items[i] = items[j]
		items[j] = swap
