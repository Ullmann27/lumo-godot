extends RefCounted
## Lumos Escape Room, Raum 3: die Sternwarte. Reine Rätsel-Logik ohne Szene.
## Drei Schlösser, dann platzt die Zauberblase und Baby-Lumo ist frei:
## - das Sternbild (Raum-Rätsel): die Teile der Sternkarte im Raum finden,
##   dann am Himmelsfenster genau die Sterne des Sternbilds antippen.
## - die Planetenuhr (IQ-Rätsel): jeder Planet wandert jedes Bild gleich weit
##   auf seiner Bahn. Wie sieht das nächste Bild aus?
## - die Sternenringe (Logik zum Bauen): alle Ringe vom linken auf den rechten
##   Stab, immer nur einen, nie einen großen auf einen kleinen.
##
## Keine Sterne als Belohnung, kein Lernfortschritt, keine Bewertung.

const SAVE_VERSION := 1
const PUZZLES := ["sternbild", "planeten", "ringe"]
const TOKENS_STATE = preload("res://scripts/creative/escape/escape_state.gd")

## Verstecke der Sternkarten-Teile (Klasse 1-2: zwei, Klasse 3-4: drei).
const PIECE_SPOTS := ["globus", "kiste", "regal"]
const SPOT_NAMES := {"globus": "am Globus", "kiste": "in der Holzkiste", "regal": "im Bücherregal"}

## Himmel als Raster (Spalten, Reihen); Sternbilder als Rasterpunkte.
const SKY := Vector2i(8, 5)
const SHAPES_ONE := {
	"Drachen": [Vector2i(1, 0), Vector2i(0, 1), Vector2i(2, 1), Vector2i(1, 2)],
	"Wagen": [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 1), Vector2i(3, 1)],
	"Zickzack": [Vector2i(0, 1), Vector2i(1, 0), Vector2i(2, 1), Vector2i(3, 0)],
	"Haken": [Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 2), Vector2i(2, 2)],
}
const SHAPES_TWO := {
	"Krone": [Vector2i(0, 0), Vector2i(1, 1), Vector2i(2, 0), Vector2i(3, 1), Vector2i(4, 0)],
	"Haus": [Vector2i(1, 0), Vector2i(0, 1), Vector2i(2, 1), Vector2i(0, 2), Vector2i(2, 2)],
	"Zweig": [Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1), Vector2i(3, 0), Vector2i(3, 2)],
	"Schlange": [Vector2i(0, 2), Vector2i(1, 1), Vector2i(2, 1), Vector2i(3, 0), Vector2i(4, 0)],
}
## Verbindungslinien je Sternbild (Indizes in die Punktliste), für Karte und Himmel.
const SHAPE_LINES := {
	"Drachen": [[0, 1], [1, 3], [3, 2], [2, 0]],
	"Wagen": [[0, 1], [1, 2], [2, 3]],
	"Zickzack": [[0, 1], [1, 2], [2, 3]],
	"Haken": [[0, 1], [1, 2], [2, 3]],
	"Krone": [[0, 1], [1, 2], [2, 3], [3, 4]],
	"Haus": [[0, 1], [0, 2], [1, 2], [1, 3], [2, 4], [3, 4]],
	"Zweig": [[0, 1], [1, 2], [2, 3], [2, 4]],
	"Schlange": [[0, 1], [1, 2], [2, 3], [3, 4]],
}

## Planetenuhr: Bahnen mit 8 Plätzen; Platz 0 oben, im Uhrzeigersinn.
const ORBIT_SLOTS := 8
const PLANET_NAMES := ["Rote", "Blaue", "Grüne"]

var seed_value: int = 0
var level: int = 1
var solved: Dictionary = {}
var hints_used: Dictionary = {}
var finished: bool = false

# Sternbild
var pieces_needed: Array[String] = []
var pieces_found: Array[String] = []
var shape_name: String = ""
var shape: Array[Vector2i] = []  # relativ, wie auf der Karte
var sky_stars: Array[Vector2i] = []
var target_stars: Array[Vector2i] = []
var selected: Array[Vector2i] = []

# Planetenuhr
var orbit_start: Array[int] = []
var orbit_steps: Array[int] = []
var orbit_options: Array = []  # je Option ein Array[int] mit Plätzen
var orbit_answer: int = 0

# Sternenringe: Stäbe 0..2, Ringe 1..n (n = größter), von unten nach oben.
var ring_count: int = 3
var pegs: Array = [[], [], []]
var moves: int = 0
var lifted: int = -1  # angehobener Stab in der Szene (-1 = keiner)


func setup(new_seed: int, new_level: int) -> void:
	seed_value = new_seed
	level = clampi(new_level, 1, 2)
	solved.clear()
	hints_used.clear()
	finished = false
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value * 104729 + 3
	_make_sky(rng)
	_make_orbits(rng)
	_make_rings()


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


# ----------------------------------------------------------- Sternbild ---


func _make_sky(rng: RandomNumberGenerator) -> void:
	var pool: Dictionary = SHAPES_ONE if level == 1 else SHAPES_TWO
	var names: Array = pool.keys()
	names.sort()
	pieces_needed.clear()
	pieces_found.clear()
	var spots: Array = PIECE_SPOTS.duplicate()
	TOKENS_STATE._shuffle(spots, rng)
	for i in range(2 if level == 1 else 3):
		pieces_needed.append(str(spots[i]))
	selected.clear()
	for attempt in range(500):
		shape_name = str(names[rng.randi_range(0, names.size() - 1)])
		shape.clear()
		for p in pool[shape_name]:
			shape.append(p)
		var size := _shape_size(shape)
		var offset := Vector2i(rng.randi_range(0, SKY.x - size.x), rng.randi_range(0, SKY.y - size.y))
		target_stars.clear()
		for p in shape:
			target_stars.append(p + offset)
		sky_stars = target_stars.duplicate()
		# Ablenkung: Klasse 3-4 bekommt ein fast fertiges zweites Sternbild.
		if level == 2:
			var other := Vector2i(rng.randi_range(0, SKY.x - size.x), rng.randi_range(0, SKY.y - size.y))
			var skip := rng.randi_range(0, shape.size() - 1)
			for i in range(shape.size()):
				if i != skip and not sky_stars.has(shape[i] + other):
					sky_stars.append(shape[i] + other)
		var extra := 5 if level == 1 else 6
		var guard := 0
		while sky_stars.size() < target_stars.size() + extra + (shape.size() - 1 if level == 2 else 0) and guard < 200:
			guard += 1
			var cell := Vector2i(rng.randi_range(0, SKY.x - 1), rng.randi_range(0, SKY.y - 1))
			if not sky_stars.has(cell):
				sky_stars.append(cell)
		if matches(sky_stars).size() == 1:
			return
	assert(false, "Sternenhimmel ohne eindeutiges Sternbild")


static func _shape_size(points: Array[Vector2i]) -> Vector2i:
	var most := Vector2i.ZERO
	for p in points:
		most = Vector2i(maxi(most.x, p.x), maxi(most.y, p.y))
	return most + Vector2i.ONE


## Alle Verschiebungen, an denen das Sternbild vollständig am Himmel steht.
func matches(stars: Array[Vector2i]) -> Array[Vector2i]:
	var found: Array[Vector2i] = []
	var size := _shape_size(shape)
	for y in range(SKY.y - size.y + 1):
		for x in range(SKY.x - size.x + 1):
			var all := true
			for p in shape:
				if not stars.has(p + Vector2i(x, y)):
					all = false
					break
			if all:
				found.append(Vector2i(x, y))
	return found


## Ein Versteck durchsuchen: true, wenn dort ein neues Kartenteil lag.
func search(spot: String) -> bool:
	if not pieces_needed.has(spot) or pieces_found.has(spot):
		return false
	pieces_found.append(spot)
	return true


func card_complete() -> bool:
	return pieces_found.size() >= pieces_needed.size()


## Einen Stern am Himmelsfenster antippen. Ergebnis: "karte" (Karte fehlt
## noch), "" (an/aus), "falsch" (genug Sterne, aber nicht das Sternbild; die
## Auswahl wird geleert) oder "richtig".
func tap_star(cell: Vector2i) -> String:
	if is_solved("sternbild") or not sky_stars.has(cell):
		return ""
	if not card_complete():
		return "karte"
	if selected.has(cell):
		selected.erase(cell)
		return ""
	selected.append(cell)
	if selected.size() < shape.size():
		return ""
	var right := true
	for star in target_stars:
		if not selected.has(star):
			right = false
	if not right:
		selected.clear()
		return "falsch"
	solved["sternbild"] = true
	return "richtig"


# ---------------------------------------------------------- Planetenuhr ---


func _make_orbits(rng: RandomNumberGenerator) -> void:
	var count := 2 if level == 1 else 3
	var step_pool: Array = [1, 2] if level == 1 else [1, 2, 3, -1]
	TOKENS_STATE._shuffle(step_pool, rng)
	orbit_start.clear()
	orbit_steps.clear()
	for i in range(count):
		orbit_start.append(rng.randi_range(0, ORBIT_SLOTS - 1))
		orbit_steps.append(int(step_pool[i]))
	var answer := orbit_frame(3)
	var options: Array = [answer]
	# Typische Denkfehler als falsche Antworten: einen Planeten nicht weiter-
	# bewegen, ihn falsch herum laufen lassen oder einen Schritt zu weit.
	var candidates: Array = []
	for i in range(count):
		var stay := answer.duplicate()
		stay[i] = orbit_frame(2)[i]
		candidates.append(stay)
		var back := answer.duplicate()
		back[i] = posmod(int(orbit_frame(2)[i]) - orbit_steps[i], ORBIT_SLOTS)
		candidates.append(back)
		var far := answer.duplicate()
		far[i] = posmod(int(answer[i]) + orbit_steps[i], ORBIT_SLOTS)
		candidates.append(far)
	TOKENS_STATE._shuffle(candidates, rng)
	for candidate in candidates:
		if options.size() >= 4:
			break
		var duplicate := false
		for option in options:
			if option == candidate:
				duplicate = true
		if not duplicate:
			options.append(candidate)
	var guard := 0
	while options.size() < 4 and guard < 100:
		guard += 1
		var random_option: Array = []
		for i in range(count):
			random_option.append(rng.randi_range(0, ORBIT_SLOTS - 1))
		if not options.has(random_option):
			options.append(random_option)
	TOKENS_STATE._shuffle(options, rng)
	orbit_options = options
	orbit_answer = orbit_options.find(answer)


## Plätze aller Planeten in Bild k (0, 1, 2 werden gezeigt, 3 ist gesucht).
func orbit_frame(k: int) -> Array:
	var places: Array = []
	for i in range(orbit_start.size()):
		places.append(posmod(orbit_start[i] + k * orbit_steps[i], ORBIT_SLOTS))
	return places


func choose_orbit(option: int) -> bool:
	if is_solved("planeten") or option != orbit_answer:
		return false
	solved["planeten"] = true
	return true


# ------------------------------------------------------------- Ringe ---


func _make_rings() -> void:
	ring_count = 3 if level == 1 else 4
	pegs = [[], [], []]
	for size in range(ring_count, 0, -1):
		pegs[0].append(size)
	moves = 0
	lifted = -1


## Den Turm wieder links aufbauen (Knopf „Von vorne“).
func reset_rings() -> void:
	if not is_solved("ringe"):
		_make_rings()


func top(peg: int) -> int:
	var stack: Array = pegs[peg]
	return 0 if stack.is_empty() else int(stack[stack.size() - 1])


func can_move(from: int, to: int) -> bool:
	if from == to or from < 0 or from > 2 or to < 0 or to > 2:
		return false
	if (pegs[from] as Array).is_empty():
		return false
	return (pegs[to] as Array).is_empty() or top(to) > top(from)


func move_ring(from: int, to: int) -> bool:
	if is_solved("ringe") or not can_move(from, to):
		return false
	var ring: int = (pegs[from] as Array).pop_back()
	(pegs[to] as Array).append(ring)
	moves += 1
	if (pegs[2] as Array).size() == ring_count:
		solved["ringe"] = true
	return true


func peg_of(ring: int) -> int:
	for i in range(3):
		if (pegs[i] as Array).has(ring):
			return i
	return -1


## Der nächste kluge Zug zum rechten Stab, von jedem erlaubten Stand aus.
func best_move() -> Vector2i:
	return _first_move(ring_count, 2)


func _first_move(ring: int, target: int) -> Vector2i:
	if ring == 0:
		return Vector2i(-1, -1)
	var where := peg_of(ring)
	if where == target:
		return _first_move(ring - 1, target)
	var other := 3 - where - target
	var first := _first_move(ring - 1, other)
	if first.x >= 0:
		return first
	return Vector2i(where, target)


static func fewest_moves(count: int) -> int:
	return (1 << count) - 1


# ------------------------------------------------------------ Hinweise ---


func hint(puzzle: String) -> String:
	var stage := mini(int(hints_used.get(puzzle, 0)) + 1, 3)
	hints_used[puzzle] = stage
	return hint_text(puzzle, stage)


func hint_text(puzzle: String, stage: int) -> String:
	match puzzle:
		"sternbild":
			if not card_complete():
				var missing := ""
				for spot in pieces_needed:
					if not pieces_found.has(spot):
						missing = spot
						break
				return [
					"Die Sternkarte ist zerrissen. Die Teile liegen hier in der Sternwarte versteckt.",
					"Schau dir den Globus, die Holzkiste und das Bücherregal genau an.",
					"Ein Teil liegt %s." % SPOT_NAMES.get(missing, ""),
				][stage - 1]
			return [
				"Such am Himmel genau die Form von der Sternkarte: gleicher Abstand, gleiche Richtung.",
				"Das Sternbild %s hat %d Sterne. Nicht jede ähnliche Form passt ganz." % [shape_name, shape.size()],
				"Ein Stern des Sternbilds blinkt jetzt am Himmel. Fang dort an.",
			][stage - 1]
		"planeten":
			return [
				"Jeder Planet läuft auf seiner Bahn, jedes Bild gleich viele Plätze weiter.",
				_orbit_hint(),
				"Zähl bei jedem Planeten die Plätze vom zweiten zum dritten Bild. Genauso weit geht es im vierten Bild.",
			][stage - 1]
		"ringe":
			var next := best_move()
			return [
				"Alle Ringe sollen auf den rechten Stab. Nie ein großer Ring auf einen kleineren!",
				"Der kleinste Ring wandert immer wieder. Der größte Ring muss als Erstes ganz unten rechts liegen.",
				"Nimm den Ring vom %s Stab und leg ihn auf den %s Stab." % [_peg_name(next.x), _peg_name(next.y)],
			][stage - 1]
	return ""


func _orbit_hint() -> String:
	var i := 0
	var step: int = orbit_steps[i]
	var direction := "im Uhrzeigersinn" if step > 0 else "gegen den Uhrzeigersinn"
	return "Der %s Planet springt jedes Mal %d Platz%s %s." % [
		PLANET_NAMES[i], absi(step), "" if absi(step) == 1 else "e", direction
	]


static func _peg_name(peg: int) -> String:
	return ["linken", "mittleren", "rechten"][clampi(peg, 0, 2)]


## Ein Stern des Sternbilds, der noch nicht angetippt ist (dritter Hinweis).
func hint_star() -> Vector2i:
	for star in target_stars:
		if not selected.has(star):
			return star
	return Vector2i(-1, -1)


# ----------------------------------------------------------- Speichern ---


func to_dict() -> Dictionary:
	var selected_list: Array = []
	for cell in selected:
		selected_list.append([cell.x, cell.y])
	return {
		"version": SAVE_VERSION,
		"seed": seed_value,
		"level": level,
		"solved": solved.duplicate(),
		"hints": hints_used.duplicate(),
		"finished": finished,
		"pieces": Array(pieces_found),
		"selected": selected_list,
		"pegs": [Array(pegs[0]), Array(pegs[1]), Array(pegs[2])],
		"moves": moves,
	}


func from_dict(data: Dictionary) -> bool:
	if int(data.get("version", 0)) != SAVE_VERSION or not data.has("seed"):
		return false
	setup(int(data["seed"]), int(data.get("level", 1)))
	var saved_solved: Dictionary = data.get("solved", {})
	for puzzle in PUZZLES:
		if bool(saved_solved.get(puzzle, false)):
			solved[puzzle] = true
	var hints: Dictionary = data.get("hints", {})
	for puzzle in PUZZLES:
		if hints.has(puzzle):
			hints_used[puzzle] = clampi(int(hints[puzzle]), 0, 3)
	for spot in data.get("pieces", []):
		if pieces_needed.has(str(spot)) and not pieces_found.has(str(spot)):
			pieces_found.append(str(spot))
	if is_solved("sternbild"):
		selected = target_stars.duplicate()
		for spot in pieces_needed:
			if not pieces_found.has(spot):
				pieces_found.append(spot)
	else:
		for pair in data.get("selected", []):
			if pair is Array and pair.size() == 2:
				var cell := Vector2i(int(pair[0]), int(pair[1]))
				if sky_stars.has(cell) and not selected.has(cell) and selected.size() < shape.size() - 1:
					selected.append(cell)
	if is_solved("ringe"):
		pegs = [[], [], []]
		for size in range(ring_count, 0, -1):
			pegs[2].append(size)
	else:
		_load_rings(data.get("pegs", []))
	moves = maxi(0, int(data.get("moves", 0)))
	finished = bool(data.get("finished", false)) and cage_open()
	return true


## Nur einen gültigen Ringstand übernehmen (jeder Ring genau einmal, nach
## oben immer kleiner); sonst beginnt der Turm von vorne.
func _load_rings(saved) -> void:
	if not saved is Array or (saved as Array).size() != 3:
		return
	var seen := {}
	var restored: Array = [[], [], []]
	for i in range(3):
		var stack = saved[i]
		if not stack is Array:
			return
		var last := ring_count + 1
		for value in stack:
			var ring := int(value)
			if ring < 1 or ring > ring_count or seen.has(ring) or ring >= last:
				return
			seen[ring] = true
			last = ring
			restored[i].append(ring)
	if seen.size() != ring_count:
		return
	pegs = restored
	if (pegs[2] as Array).size() == ring_count:
		solved["ringe"] = true
