extends "res://scripts/creative/escape/escape_room_base.gd"
## Lumos Escape Room – Raum 1: die Zauberbibliothek.
##
## Baby-Lumo sitzt in der schwebenden Zauberblase. Die Tür der Bibliothek hat drei
## Schlösser: die Code-Truhe (Raum-Rätsel), den Zauberrahmen (IQ-Rätsel) und den
## Lichtstrahl (Logik zum Bauen). Das Kind tippt Dinge im Raum an, die Kamera
## fliegt hin, dort wird gerätselt. Baby-Lumo hilft in drei Hinweisstufen.
## Hinter der offenen Tür wartet Raum 2, das Zauberlabor.
##
## Keine Sterne, kein Lernfortschritt, keine Zeitnot, kein Verlieren: nur der
## eigene Spielstand (user://lumo_escape_<Kind>.json).

const STATE = preload("res://scripts/creative/escape/escape_state.gd")
const TOKENS = preload("res://scripts/creative/escape/escape_tokens.gd")
## Vorhandene Projektmodelle: Laterne der Kreativwelten und Kristall aus Lumo Lauf.
const LANTERN_PATH := "res://assets/creative/models/lumo_lantern.glb"
const CRYSTAL_PATH := "res://assets/games/run/jungle/models/crystal_a.glb"
const CELL := 0.62
## Höhe des Schlossblechs der Meshy-Truhe, als Anteil der Truhenhöhe.
const CHEST_LOCK_HEIGHT := 0.4

## Kamera-Stationen: Position und Blickpunkt.
const STATIONS := {
	"raum": [Vector3(0.0, 2.55, 6.3), Vector3(0.0, 1.05, -0.4)],
	"regal": [Vector3(-1.35, 1.55, 0.45), Vector3(-3.9, 1.35, -1.5)],
	"fahne": [Vector3(-0.35, 2.05, 0.1), Vector3(-0.35, 2.4, -2.95)],
	"truhe": [Vector3(1.9, 1.35, 2.35), Vector3(2.75, 0.4, 0.75)],
	"rahmen": [Vector3(1.6, 1.6, -0.3), Vector3(3.95, 1.6, -0.3)],
	"licht": [Vector3(0.0, 3.55, 1.85), Vector3(0.0, 0.0, -0.95)],
}

var book_nodes: Array[Node3D] = []
var book_lights: Array[OmniLight3D] = []
var banner_root: Node3D
var chest_closed: Node3D
var chest_open: Node3D
var frame_root: Node3D
var frame_cells: Node3D
var grid_root: Node3D
var mirror_nodes: Dictionary = {}  # Vector2i -> Node3D
var beam_root: Node3D
var receiver: Node3D
var chest_digits_3d: Array[Label3D] = []
var dial_labels: Array[Label] = []
var open_book := -1


func _init() -> void:
	model = STATE.new()


# --------------------------------------------------------- Haken der Grundlage ---


func _scene_id() -> String:
	return "escape"


func _save_prefix() -> String:
	return "lumo_escape_"


func _title() -> String:
	return "LUMOS ESCAPE ROOM · Die Zauberbibliothek"


func _new_game(grade: int) -> void:
	model.setup(int(Time.get_unix_time_from_system()) % 1000003, STATE.level_for_grade(grade))


func _stations() -> Dictionary:
	return STATIONS


func _puzzles() -> Array:
	return STATE.ROOM_PUZZLES[model.room_id()]


func _next_scene() -> String:
	return "escape_lab"


func _finished_text() -> String:
	return "Alle drei Schlösser sind offen! Die Tür geht auf. Tipp auf die Tür, dann schweben wir ins Zauberlabor."


func _build_room() -> void:
	# Dieselbe Bretterwand wie im Spielzimmer, etwas dunkler: Bibliothek am Abend.
	_room_shell(Color(0.74, 0.64, 0.66), Color(0.55, 0.45, 0.42))
	_rug(Vector3(0, 0, -0.85), Vector2(4.4, 4.4))
	_furniture()
	_cage_and_baby(Vector3(-2.55, 0.3, 0.95), 28.0)
	_shelf_and_books()
	_banner()
	_chest()
	_frame()
	_light_grid()
	_door(Vector3(1.9, 0, -2.96))


func _station_pose(id: String) -> Array:
	if id == "licht" and grid_root != null:
		# Das Lichtfeld ist je nach Schulstufe größer: Kamera passt sich an.
		var middle := _grid_origin().z + float(model.grid_size.y - 1) * CELL * 0.5
		var rows := float(model.grid_size.y)
		return [Vector3(0.0, 2.75 + rows * 0.28, middle + 2.0 + rows * 0.3), Vector3(0.0, 0.0, middle - 0.1)]
	return STATIONS[id]


func _tick(_delta: float, t: float) -> void:
	for i in range(book_lights.size()):
		book_lights[i].light_energy = 1.1 + 0.45 * sin(t * 2.2 + i)
	if receiver != null and not model.is_solved("licht"):
		receiver.scale = Vector3.ONE * (1.0 + 0.06 * sin(t * 3.0))


func _leaving_station() -> void:
	open_book = -1


func _panel_cleared() -> void:
	dial_labels.clear()


func _activate_room(data: Dictionary) -> void:
	match str(data["kind"]):
		"book":
			open_book = int(data["index"])
			AudioManager.play_sfx("card_flip")
			open_station("regal")
		"fahne":
			open_station("fahne")
		"truhe":
			open_station("truhe")
		"rahmen":
			open_station("rahmen")
		"licht":
			if station != "licht":
				open_station("licht")
		"spiegel":
			if station != "licht":
				open_station("licht")
			else:
				tap_mirror(data["cell"])


func _fill_panel(id: String) -> void:
	match id:
		"regal":
			_book_panel()
		"fahne":
			_panel_title("Die Zauberfahne")
			_panel_text("Drei Edelsteine, schön der Reihe nach: 1, 2, 3. Welche Farbe kommt zuerst?")
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 12)
			for i in range(3):
				var swatch := BookBadge.new()
				swatch.setup(int(model.banner[i]), i + 1, -1)
				row.add_child(swatch)
			panel_box.add_child(row)
		"truhe":
			_chest_panel()
		"rahmen":
			_frame_panel()
		"licht":
			_light_panel()


func _hint_target() -> String:
	match station:
		"truhe", "regal", "fahne":
			if not model.is_solved("truhe"):
				return "truhe"
		"rahmen":
			if not model.is_solved("rahmen"):
				return "rahmen"
		"licht":
			if not model.is_solved("licht"):
				return "licht"
	return super._hint_target()


func _after_hint(puzzle: String) -> void:
	if puzzle == "licht" and int(model.hints_used.get("licht", 0)) >= 3:
		_flash_wrong_mirror()


func _refresh_all() -> void:
	super._refresh_all()
	_refresh_chest_display()
	_refresh_frame()
	_refresh_light()
	if model.is_solved("truhe") and chest_open != null:
		chest_closed.visible = false
		chest_open.visible = true


func _welcome_text() -> String:
	if model.cage_open():
		return "Die Tür ist offen! Tipp auf die Tür, dann schweben wir ins Zauberlabor."
	if model.locks_open() > 0:
		return "Schön, dass du wieder da bist! Noch %d Schloss%s, dann ist die Tür offen." % [
			3 - model.locks_open(), "" if 3 - model.locks_open() == 1 else "er"
		]
	return "Hilfe! Ich stecke im Zauberkäfig. Die Tür hat drei Schlösser. Tipp im Raum alles an, was leuchtet!"


# ------------------------------------------------------------- Aufbau ---


func _furniture() -> void:
	_room_prop("shelf", Vector3(-2.7, 0, -2.78), 0.0)
	_room_prop("shelf", Vector3(-4.18, 0, -1.5), 90.0)
	_room_prop("shelf", Vector3(-4.18, 0, 0.9), 90.0)
	_room_prop("window", Vector3(4.28, 0.55, 2.0), -90.0, 0.9)
	_room_prop("clock", Vector3(0.85, 3.45, -2.96), 0.0, 0.9)
	_room_prop("plant", Vector3(-3.85, 0, 2.7), 30.0, 1.1)
	_room_prop("plant", Vector3(3.95, 0, -2.6), -40.0, 1.0)
	_room_prop("chair", Vector3(3.55, 0, 3.0), -140.0)
	for spot in [Vector3(-2.3, 3.05, -0.9), Vector3(2.5, 3.05, -0.6)]:
		_hanging_lamp(spot)


func _shelf_and_books() -> void:
	# Drei leuchtende Zauberbücher ragen aus dem linken Regal (von hinten nach vorne).
	var book_spots := [Vector3(-3.9, 1.4, -2.15), Vector3(-3.9, 0.88, -1.5), Vector3(-3.9, 1.9, -0.9)]
	for i in range(3):
		var info: Dictionary = model.books[i]
		var color: Color = STATE.BOOK_COLORS[int(info["color_index"])]["color"]
		var holder := Node3D.new()
		holder.position = book_spots[i]
		holder.rotation_degrees.y = 90.0
		add_child(holder)
		var book := _prop("book", Vector3.ZERO, 0.0, holder)
		if book != null:
			_tint(book, color)
		else:
			_spell_book(holder, int(info["color_index"]))
		var light := OmniLight3D.new()
		light.light_color = color
		light.light_energy = 1.4
		light.omni_range = 0.9
		light.position = Vector3(0, 0, 0.25)
		holder.add_child(light)
		book_lights.append(light)
		book_nodes.append(holder)
		_hotspot(holder, Vector3.ZERO, Vector3(0.36, 0.5, 0.42), {"kind": "book", "index": i})


## Ein Zauberbuch, das aus dem Regal ragt: Buchrücken in der Rätselfarbe,
## Goldbänder und das Zeichen, nach dem die Fahne fragt.
func _spell_book(holder: Node3D, color_index: int) -> void:
	var info: Dictionary = STATE.BOOK_COLORS[color_index]
	var color: Color = info["color"]
	var cover := StandardMaterial3D.new()
	cover.albedo_color = color
	cover.roughness = 0.55
	cover.emission_enabled = true
	cover.emission = color
	cover.emission_energy_multiplier = 0.45
	var spine: MeshInstance3D = kit.box(holder, Vector3(0, 0, 0.02), Vector3(0.075, 0.36, 0.3), color)
	spine.name = "SpellBook"
	spine.material_override = cover
	var pages: MeshInstance3D = kit.box(holder, Vector3(0, 0, 0.0), Vector3(0.06, 0.34, 0.31), Color("fff4dc"))
	pages.name = "Pages"
	for y in [-0.13, 0.13]:
		var band: MeshInstance3D = kit.box(holder, Vector3(0, y, 0.175), Vector3(0.08, 0.03, 0.012), Color.WHITE)
		band.material_override = ROOM.material("gold")
	var sign := Label3D.new()
	sign.text = str(info["symbol"]).substr(0, 1)
	sign.font_size = 42
	sign.pixel_size = 0.0022
	sign.outline_size = 8
	sign.modulate = Color("fff3c8")
	sign.position = Vector3(0, 0, 0.18)
	holder.add_child(sign)


## Leerer Halter: Holzfuß mit leuchtendem Ring, damit man sieht, wo der Spiegel hinkommt.
func _empty_marker(holder: Node3D) -> void:
	var marker := Node3D.new()
	marker.name = "EmptyMarker"
	holder.add_child(marker)
	var foot: MeshInstance3D = kit.box(marker, Vector3(0, 0.03, 0), Vector3(0.3, 0.06, 0.16), Color.WHITE)
	foot.material_override = ROOM.material("walnut")
	var torus := TorusMesh.new()
	torus.inner_radius = 0.2
	torus.outer_radius = 0.24
	var ring := MeshInstance3D.new()
	ring.mesh = torus
	ring.position = Vector3(0, 0.08, 0)
	ring.material_override = kit.material(CYAN, true)
	marker.add_child(ring)
	var pulse := create_tween().set_loops()
	pulse.tween_property(ring, "scale", Vector3.ONE * 1.25, 0.7).set_trans(Tween.TRANS_SINE)
	pulse.tween_property(ring, "scale", Vector3.ONE, 0.7).set_trans(Tween.TRANS_SINE)


## Spiegel im Messingrahmen auf einem kleinen Holzfuß.
func _framed_mirror(holder: Node3D) -> void:
	var foot: MeshInstance3D = kit.box(holder, Vector3(0, 0.03, 0), Vector3(0.3, 0.06, 0.16), Color.WHITE)
	foot.material_override = ROOM.material("walnut")
	var frame: MeshInstance3D = kit.box(holder, Vector3(0, 0.33, 0), Vector3(0.5, 0.54, 0.05), Color.WHITE)
	frame.material_override = ROOM.material("brass")
	frame.name = "MirrorFrame"
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color("cfefff")
	glass.metallic = 0.9
	glass.roughness = 0.08
	glass.emission_enabled = true
	glass.emission = Color("8fdcff")
	glass.emission_energy_multiplier = 0.35
	for side in [1.0, -1.0]:
		var pane: MeshInstance3D = kit.box(holder, Vector3(0, 0.33, 0.028 * side), Vector3(0.42, 0.46, 0.006), Color.WHITE)
		pane.material_override = glass
		pane.name = "MirrorGlass"


func _banner() -> void:
	banner_root = Node3D.new()
	banner_root.name = "Banner"
	banner_root.position = Vector3(-0.35, 2.45, -2.95)
	add_child(banner_root)
	var cloth := _prop("banner", Vector3(0, -0.9, 0), 0.0, banner_root)
	if cloth == null:
		var plate: MeshInstance3D = kit.box(banner_root, Vector3.ZERO, Vector3(1.5, 0.62, 0.04), Color("3b2552"))
		plate.name = "BannerFallback"
	for i in range(3):
		var color: Color = STATE.BOOK_COLORS[model.banner[i]]["color"]
		var gem := _orb(banner_root, Vector3(-0.45 + 0.45 * i, 0.0, 0.08), 0.13, color)
		gem.name = "BannerGem%d" % i
		var number := Label3D.new()
		number.text = str(i + 1)
		number.font_size = 48
		number.position = Vector3(-0.45 + 0.45 * i, -0.24, 0.09)
		number.modulate = Color("fff3c8")
		number.outline_size = 10
		banner_root.add_child(number)
	_hotspot(banner_root, Vector3.ZERO, Vector3(1.6, 0.8, 0.3), {"kind": "fahne"})


func _chest() -> void:
	var at := Vector3(2.75, 0, 0.75)
	chest_closed = _prop("chest", at, -35.0)
	chest_open = _prop("chest_open", at, -35.0)
	if chest_closed == null:
		chest_closed = kit.box(self, at + Vector3(0, 0.3, 0), Vector3(0.75, 0.6, 0.54), Color("b8743a"))
		chest_closed.name = "ChestFallback"
	if chest_open != null:
		chest_open.visible = false
	_chest_display(chest_closed)
	_hotspot(self, at + Vector3(0, 0.32, 0), Vector3(0.9, 0.7, 0.7), {"kind": "truhe"})


## Das Meshy-Schloss trägt aufgemalte Ziffern. Damit Kinder sie nicht für den
## Code halten, liegt darüber eine Anzeige, die immer die eingestellten Zahlen zeigt.
func _chest_display(chest: Node3D) -> void:
	var box := _local_aabb(chest)
	if box.size.y <= 0.01:
		return
	var plate := Node3D.new()
	plate.name = "CodeDisplay"
	var width := box.size.x * 0.34
	var height := box.size.y * 0.15
	plate.position = Vector3(box.get_center().x, box.position.y + box.size.y * CHEST_LOCK_HEIGHT, box.end.z + 0.012)
	chest.add_child(plate)
	var back: MeshInstance3D = kit.box(plate, Vector3.ZERO, Vector3(width, height, 0.02), Color.WHITE)
	back.material_override = ROOM.material("iron")
	var rim: MeshInstance3D = kit.box(plate, Vector3(0, 0, -0.004), Vector3(width + 0.03, height + 0.03, 0.018), Color.WHITE)
	rim.material_override = ROOM.material("gold")
	chest_digits_3d.clear()
	for i in range(3):
		var digit := Label3D.new()
		digit.text = "0"
		digit.font_size = 64
		digit.pixel_size = height * 0.9 / 64.0
		digit.outline_size = 6
		digit.modulate = GOLD
		digit.position = Vector3((float(i) - 1.0) * width * 0.3, 0, 0.012)
		plate.add_child(digit)
		chest_digits_3d.append(digit)


func _refresh_chest_display() -> void:
	for i in range(chest_digits_3d.size()):
		chest_digits_3d[i].text = str(model.chest_digits[i])


func _frame() -> void:
	frame_root = Node3D.new()
	frame_root.name = "MagicFrame"
	frame_root.position = Vector3(4.36, 1.6, -0.3)
	frame_root.rotation_degrees.y = -90.0
	add_child(frame_root)
	var frame := _prop("frame", Vector3(0, -0.95, 0), 0.0, frame_root)
	if frame == null:
		var back: MeshInstance3D = kit.box(frame_root, Vector3.ZERO, Vector3(1.75, 1.75, 0.05), Color("2a1b44"))
		back.name = "FrameFallback"
	frame_cells = Node3D.new()
	frame_cells.position = Vector3(0, 0, 0.09)
	frame_root.add_child(frame_cells)
	_hotspot(frame_root, Vector3.ZERO, Vector3(1.9, 1.9, 0.3), {"kind": "rahmen"})


func _grid_origin() -> Vector3:
	# Reihe 0 liegt hinten (zur Tür), Spalte 0 links (bei der Lampe).
	var size: Vector2i = model.grid_size
	return Vector3(-float(size.x - 1) * CELL * 0.5, 0.0, -1.55 + 0.0)


func cell_position(cell: Vector2i) -> Vector3:
	return _grid_origin() + Vector3(cell.x * CELL, 0.0, cell.y * CELL)


func _light_grid() -> void:
	grid_root = Node3D.new()
	grid_root.name = "LightGrid"
	add_child(grid_root)
	var size: Vector2i = model.grid_size
	for y in range(size.y):
		for x in range(size.x):
			var tile: MeshInstance3D = kit.box(
				grid_root, cell_position(Vector2i(x, y)) + Vector3(0, 0.02, 0),
				Vector3(CELL * 0.92, 0.04, CELL * 0.92), Color("2b2346")
			)
			tile.name = "Tile_%d_%d" % [x, y]
	var lamp_at := cell_position(Vector2i(-1, model.lamp_row))
	var lamp := _prop("lamp", lamp_at, 90.0, grid_root)
	if lamp == null:
		lamp = _fitted(LANTERN_PATH, grid_root, lamp_at, 0.78)
	var glow := _orb(grid_root, lamp_at + Vector3(0, 0.42, 0), 0.07, Color("fff1b8"))
	glow.name = "LampGlow"
	var receiver_at := cell_position(Vector2i(model.target_column, -1))
	# Der Kristall sitzt in einem eigenen Knoten, damit das Pulsieren seine Größe nicht überschreibt.
	receiver = Node3D.new()
	receiver.name = "Receiver"
	receiver.position = receiver_at + Vector3(0, 0.42, 0)
	grid_root.add_child(receiver)
	var crystal := _fitted(CRYSTAL_PATH, receiver, Vector3(0, -0.42, 0), 0.62)
	if crystal != null:
		var shine := StandardMaterial3D.new()
		shine.albedo_color = Color("9fe8ff")
		shine.roughness = 0.12
		shine.metallic = 0.2
		shine.emission_enabled = true
		shine.emission = Color("5fd8ff")
		shine.emission_energy_multiplier = 0.9
		shine.rim_enabled = true
		shine.rim = 0.6
		for mesh in crystal.find_children("*", "MeshInstance3D", true, false):
			(mesh as MeshInstance3D).material_override = shine
	else:
		_orb(receiver, Vector3.ZERO, 0.16, Color("9fe8ff"))
	for cell in model.mirrors:
		var holder := Node3D.new()
		holder.position = cell_position(cell)
		grid_root.add_child(holder)
		var body := Node3D.new()
		body.name = "MirrorBody"
		holder.add_child(body)
		var stand := _prop("mirror", Vector3.ZERO, 0.0, body)
		if stand == null:
			_framed_mirror(body)
		if cell == model.empty_holder:
			_empty_marker(holder)
		mirror_nodes[cell] = holder
		_hotspot(holder, Vector3(0, 0.3, 0), Vector3(CELL * 0.9, 0.7, CELL * 0.9), {"kind": "spiegel", "cell": cell})
	beam_root = Node3D.new()
	beam_root.name = "Beam"
	grid_root.add_child(beam_root)
	_hotspot(grid_root, Vector3(0, 0.05, -1.55 + float(model.grid_size.y - 1) * CELL * 0.5),
		Vector3(model.grid_size.x * CELL + 1.2, 0.1, model.grid_size.y * CELL + 0.8), {"kind": "licht"})


# ------------------------------------------------------------ Oberfläche ---


# ------------------------------------------------------------- Kamera ---


# ------------------------------------------------------------- Eingabe ---


# ------------------------------------------------------------- Rätsel ---


func _book_panel() -> void:
	if open_book < 0:
		_panel_title("Das Zauberregal")
		_panel_text("Drei Bücher leuchten. Tipp eins an und schau hinein!")
		return
	var info: Dictionary = model.books[open_book]
	var color: Dictionary = STATE.BOOK_COLORS[int(info["color_index"])]
	_panel_title("Das %s Buch (%s)" % [color["name"], color["symbol"]])
	_panel_text("Im Buch funkeln Sterne. Zähl sie!")
	var badge := BookBadge.new()
	badge.setup(int(info["color_index"]), 0, int(info["stars"]))
	panel_box.add_child(badge)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	for i in range(3):
		var other := i
		var name: String = STATE.BOOK_COLORS[int(model.books[i]["color_index"])]["name"]
		var adjective := (name + "s") if name.ends_with("e") else name
		var button := KIT.button("%s Buch" % adjective.capitalize(), func(): _show_book(other), 120)
		button.disabled = i == open_book
		row.add_child(button)
	panel_box.add_child(row)


func _show_book(index: int) -> void:
	open_book = index
	AudioManager.play_sfx("card_flip")
	_build_panel("regal")


func _chest_panel() -> void:
	_panel_title("Die Code-Truhe")
	if model.is_solved("truhe"):
		_panel_text("Offen! Darin lag ein Zauberspiegel." if not model.mirror_placed else "Offen und leer. Der Spiegel steht schon am Lichtfeld.")
		return
	_panel_text("Stell drei Zahlen ein. Tipp ▲ oder ▼.")
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 14)
	for dial in range(3):
		var column := VBoxContainer.new()
		column.add_theme_constant_override("separation", 6)
		var which := dial
		var up := KIT.button("▲", func(): _turn(which, 1), 72)
		up.name = "DialUp%d" % dial
		column.add_child(up)
		var number := KIT.label(str(model.chest_digits[dial]), 44)
		number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		number.custom_minimum_size = Vector2(72, 60)
		number.add_theme_color_override("font_color", GOLD)
		column.add_child(number)
		dial_labels.append(number)
		var down := KIT.button("▼", func(): _turn(which, -1), 72)
		down.name = "DialDown%d" % dial
		column.add_child(down)
		row.add_child(column)
	panel_box.add_child(row)
	var open := KIT.button("Truhe öffnen", try_open_chest, 200, Color(), "primary")
	open.name = "OpenChest"
	panel_box.add_child(open)


func _turn(dial: int, step: int) -> void:
	model.turn_dial(dial, step)
	AudioManager.play_sfx("count_tick")
	if dial < dial_labels.size():
		dial_labels[dial].text = str(model.chest_digits[dial])
	_refresh_chest_display()
	_save()


func try_open_chest() -> bool:
	if model.try_chest():
		AudioManager.play_sfx("treasure_found")
		if chest_open != null:
			chest_closed.visible = false
			chest_open.visible = true
		_lock_opened("Die Truhe ist offen! Da liegt ein Zauberspiegel. Den brauchen wir beim Lichtfeld.")
		_build_panel("truhe")
		return true
	AudioManager.play_sfx("answer_wrong")
	_baby_play("think")
	_shake(chest_closed)
	_say("Hm, noch nicht. Zähl die Sterne nochmal und schau auf die Fahne.", 4.5)
	return false


func _frame_panel() -> void:
	_panel_title("Der Zauberrahmen")
	if model.is_solved("rahmen"):
		_panel_text("Gelöst! Das fehlende Zeichen leuchtet jetzt im Rahmen.")
		return
	_panel_text("Welches Zeichen fehlt? Schau dir die Reihen und Spalten an.")
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	for i in range(model.matrix_options.size()):
		var option := i
		var button := Button.new()
		button.name = "MatrixOption%d" % i
		button.custom_minimum_size = Vector2(120, 86)
		button.add_theme_stylebox_override("normal", KIT.tinted_panel(Color("1a1838"), CYAN.darkened(0.3), 16))
		button.add_theme_stylebox_override("hover", KIT.tinted_panel(Color("27245a"), CYAN, 16))
		button.add_theme_stylebox_override("pressed", KIT.tinted_panel(Color("27245a"), GOLD, 16))
		var picture := TOKENS.Picture.new()
		picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		picture.offset_left = 12
		picture.offset_right = -12
		picture.offset_top = 10
		picture.offset_bottom = -10
		picture.set_cell(model.matrix_options[i])
		button.add_child(picture)
		button.pressed.connect(func(): choose_matrix(option))
		grid.add_child(button)
		option_buttons.append(button)
	panel_box.add_child(grid)


func choose_matrix(option: int) -> bool:
	if model.choose_matrix(option):
		AudioManager.play_sfx("puzzle_snap")
		_refresh_frame()
		_lock_opened("Richtig! Der Rahmen leuchtet. Das zweite Schloss ist offen.")
		_build_panel("rahmen")
		return true
	AudioManager.play_sfx("answer_wrong")
	_baby_play("think")
	if option < option_buttons.size():
		_shake(option_buttons[option])
	_say("Das passt noch nicht ganz. Was bleibt in jeder Reihe gleich?", 4.5)
	return false


func _light_panel() -> void:
	_panel_title("Das Lichtfeld")
	if model.is_solved("licht"):
		_panel_text("Das Licht erreicht den Kristall. Das dritte Schloss ist offen!")
		return
	if not model.mirror_placed:
		if model.inventory.has("spiegel"):
			_panel_text("Du hast den Zauberspiegel. Setz ihn in den leeren Halter!")
			var place := KIT.button("Spiegel einsetzen", place_mirror, 200, Color(), "primary")
			place.name = "PlaceMirror"
			panel_box.add_child(place)
		else:
			_panel_text("Ein Spiegelhalter ist leer. Irgendwo im Raum liegt bestimmt ein Spiegel …")
	else:
		_panel_text("Tipp die Spiegel an, damit sie sich drehen. Führe das Licht zum blauen Kristall!")


func place_mirror() -> bool:
	if not model.place_mirror():
		return false
	AudioManager.play_sfx("build_place")
	_refresh_light()
	_save()
	if model.is_solved("licht"):
		_lock_opened("Das Licht erreicht den Kristall! Das Schloss ist offen.")
	else:
		_say("Der Spiegel sitzt. Jetzt die Spiegel drehen, bis das Licht zum Kristall kommt!", 5.0)
	_build_panel("licht")
	return true


func tap_mirror(cell: Vector2i) -> bool:
	if cell == model.empty_holder and not model.mirror_placed:
		if model.inventory.has("spiegel"):
			return place_mirror()
		_say("Hier fehlt ein Spiegel. Vielleicht ist einer in der Truhe?", 4.0)
		return false
	if not model.rotate_mirror(cell):
		return false
	AudioManager.play_sfx("ui_click")
	_refresh_light()
	_save()
	if model.is_solved("licht"):
		AudioManager.play_sfx("puzzle_snap")
		_lock_opened("Das Licht erreicht den Kristall! Das dritte Schloss ist offen.")
		_build_panel("licht")
	return true


# ------------------------------------------------------------- Hinweise ---


func _flash_wrong_mirror() -> void:
	var cell: Vector2i = model.first_wrong_mirror()
	if not mirror_nodes.has(cell):
		return
	var node: Node3D = mirror_nodes[cell]
	var tween := create_tween().set_loops(3)
	tween.tween_property(node, "scale", Vector3.ONE * 1.25, 0.25)
	tween.tween_property(node, "scale", Vector3.ONE, 0.25)


# ------------------------------------------------------------- Anzeige ---


func _refresh_frame() -> void:
	for child in frame_cells.get_children():
		child.queue_free()
	for i in range(9):
		var row := i / 3
		var column := i % 3
		var at := Vector3((column - 1) * 0.5, (1 - row) * 0.5, 0)
		if i == model.matrix_missing and not model.is_solved("rahmen"):
			var mark := Label3D.new()
			mark.text = "?"
			mark.font_size = 96
			mark.outline_size = 16
			mark.modulate = CYAN
			mark.position = at
			frame_cells.add_child(mark)
			continue
		var item := TOKENS.cell(model.matrix_cells[i], 0.3)
		item.position = at
		frame_cells.add_child(item)


func _refresh_light() -> void:
	for cell in mirror_nodes:
		var node: Node3D = mirror_nodes[cell]
		var value := int(model.mirrors[cell])
		node.visible = true
		var body := node.get_node_or_null("MirrorBody") as Node3D
		if body != null:
			body.visible = value != STATE.MIRROR_EMPTY
		var marker := node.get_node_or_null("EmptyMarker") as Node3D
		if marker != null:
			marker.visible = value == STATE.MIRROR_EMPTY
		var yaw := 45.0 if value == STATE.MIRROR_SLASH else -45.0
		var tween := create_tween()
		tween.tween_property(node, "rotation_degrees:y", yaw, 0.25).set_trans(Tween.TRANS_BACK)
	for child in beam_root.get_children():
		child.queue_free()
	var result: Dictionary = model.trace()
	var points: Array[Vector3] = [cell_position(Vector2i(-1, model.lamp_row))]
	for cell in result["cells"]:
		points.append(cell_position(cell))
	points.append(cell_position(result["exit"]))
	var solved: bool = model.is_solved("licht")
	for i in range(points.size() - 1):
		_beam_segment(points[i], points[i + 1], solved)
	if receiver != null:
		receiver.scale = Vector3.ONE * (1.6 if solved else 1.0)


func _beam_segment(a: Vector3, b: Vector3, solved: bool) -> void:
	var height := 0.42
	var start := a + Vector3(0, height, 0)
	var end := b + Vector3(0, height, 0)
	var length := start.distance_to(end)
	if length < 0.01:
		return
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.035
	mesh.bottom_radius = 0.035
	mesh.height = length
	mesh.radial_segments = 10
	var beam := MeshInstance3D.new()
	beam.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color("fff3b0") if not solved else Color("bff6ff")
	mat.emission_enabled = true
	mat.emission = mat.albedo_color
	mat.emission_energy_multiplier = 2.2
	beam.material_override = mat
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam_root.add_child(beam)
	beam.global_position = (start + end) * 0.5
	var direction := (end - start).normalized()
	var axis := Vector3.UP.cross(direction)
	if axis.length() > 0.001:
		beam.global_basis = Basis(axis.normalized(), Vector3.UP.angle_to(direction))


# ------------------------------------------------------------ Speichern ---


# ------------------------------------------------------------ Bausteine ---


## Ein Buch- oder Fahnenbild: Farbe, Zeichen und optional Sterne zum Zählen.
class BookBadge extends Control:
	var color_index := 0
	var number := 0
	var stars := -1

	func setup(new_color: int, new_number: int, new_stars: int) -> void:
		color_index = new_color
		number = new_number
		stars = new_stars
		custom_minimum_size = Vector2(110, 96) if stars < 0 else Vector2(300, 150)
		queue_redraw()

	func _draw() -> void:
		var info: Dictionary = STATE.BOOK_COLORS[color_index]
		var color: Color = info["color"]
		var rect := Rect2(Vector2.ZERO, size)
		draw_rect(rect, Color("fdf2d8"))
		draw_rect(rect, color, false, 5.0)
		var font := get_theme_default_font()
		if stars < 0:
			draw_circle(Vector2(size.x * 0.5, size.y * 0.42), 26, color)
			draw_string(font, Vector2(0, size.y - 8), "%d · %s" % [number, info["symbol"]],
				HORIZONTAL_ALIGNMENT_CENTER, size.x, 18, Color("2a1846"))
			return
		var per_row := 5
		var radius := 16.0
		for i in range(stars):
			var row := i / per_row
			var column := i % per_row
			var in_row := mini(per_row, stars - row * per_row)
			var center := Vector2(
				size.x * 0.5 + (float(column) - float(in_row - 1) * 0.5) * radius * 2.6,
				size.y * 0.36 + row * radius * 2.6
			)
			_star(center, radius, color)
		draw_string(font, Vector2(0, size.y - 10), info["symbol"], HORIZONTAL_ALIGNMENT_CENTER,
			size.x, 18, color.darkened(0.3))

	func _star(center: Vector2, radius: float, color: Color) -> void:
		var points := PackedVector2Array()
		for i in range(10):
			var angle := deg_to_rad(-90.0 + 36.0 * i)
			var r := radius if i % 2 == 0 else radius * 0.45
			points.append(center + Vector2(cos(angle), sin(angle)) * r)
		draw_colored_polygon(points, Color("f5c542"))
		points.append(points[0])
		draw_polyline(points, color.darkened(0.2), 2.0, true)
