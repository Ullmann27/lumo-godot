extends "res://scripts/creative/escape/escape_room_base.gd"
## Lumos Escape Room – Raum 2: das Zauberlabor.
##
## Die Zauberblase mit Baby-Lumo ist mit durch die Tür geschwebt. Die Tür zur
## Sternwarte hat wieder drei Schlösser:
## - der Zaubertrank (Raum-Rätsel): die Rezeptkarte an der Labortafel finden,
##   dann zwei Flaschen in den Kessel gießen. Der fertige Trank gibt Zahnräder.
## - die Glasreihe (IQ-Rätsel): was gehört in das leere Glas?
## - die Zahnradwand (Logik zum Bauen): Zahnräder so aufstecken, dass sich das
##   Türrad in Pfeilrichtung dreht. Nachbarräder drehen sich gegeneinander.
##
## Keine Sterne, kein Lernfortschritt, keine Zeitnot, kein Verlieren: nur der
## eigene Spielstand (user://lumo_escape_lab_<Kind>.json).

const LAB = preload("res://scripts/creative/escape/escape_lab_state.gd")
const STATE = preload("res://scripts/creative/escape/escape_state.gd")
const TOKENS = preload("res://scripts/creative/escape/escape_tokens.gd")
const PEG_STEP := 0.4
const GEAR_ROOT := 0.165
const GEAR_TIP := 0.212
const GEAR_TEETH := 12
const GEAR_SPEED := 1.4
const BOARD_CENTER := Vector3(-0.95, 1.78, -2.95)
const DOOR_AT := Vector3(2.55, 0, -2.96)
const CAULDRON_AT := Vector3(-0.55, 0, 0.45)
const TABLE_AT := Vector3(1.3, 0, 0.55)
const SHELF_X := -4.28
const JAR_Z0 := -1.95
const JAR_STEP := 0.38
const BOARD_AT := Vector3(4.34, 1.15, -1.75)

## Kamera-Stationen: Position und Blickpunkt.
const STATIONS := {
	"raum": [Vector3(0.0, 2.55, 6.3), Vector3(0.0, 1.05, -0.4)],
	"kessel": [Vector3(0.45, 2.0, 3.0), Vector3(0.35, 0.55, 0.45)],
	"tafel": [Vector3(2.1, 1.7, -1.75), Vector3(4.34, 1.7, -1.75)],
	"reihe": [Vector3(-1.2, 1.75, -0.9), Vector3(-4.28, 1.3, -0.9)],
	"zahnrad": [Vector3(-0.95, 1.8, 0.6), Vector3(-0.95, 1.78, -2.95)],
}

var cauldron_liquid: MeshInstance3D
var cauldron_light: OmniLight3D
var fire_light: OmniLight3D
var cauldron_root: Node3D
var bubbles: Array[MeshInstance3D] = []
var bottle_nodes: Dictionary = {}  # Grundfarbe -> Node3D
var card_node: Node3D
var card_light: OmniLight3D
var jar_nodes: Array[Node3D] = []
var answer_jar: Node3D
var gear_board: Node3D
var peg_nodes: Dictionary = {}  # Vector2i -> Node3D (Stift)
var gear_nodes: Dictionary = {}  # Vector2i -> Node3D (Zahnrad)
var gear_turning: Dictionary = {}
var gear_jammed := false
var gear_pile: Node3D
var target_arrow: Node3D
var rod: MeshInstance3D
var gear_status_label: Label
var gear_mesh_cache: Mesh
var liquid_reset_clock := 0.0


func _init() -> void:
	model = LAB.new()


# --------------------------------------------------------- Haken der Grundlage ---


func _scene_id() -> String:
	return "escape_lab"


func _save_prefix() -> String:
	return "lumo_escape_lab_"


func _title() -> String:
	return "LUMOS ESCAPE ROOM · Das Zauberlabor"


func _new_game(grade: int) -> void:
	model.setup(int(Time.get_unix_time_from_system()) % 1000003 + 17, STATE.level_for_grade(grade))


func _stations() -> Dictionary:
	return STATIONS


func _puzzles() -> Array:
	return LAB.PUZZLES


func _next_scene() -> String:
	return "escape_tower"


func _welcome_text() -> String:
	if model.cage_open():
		return "Die Tür zur Sternwarte ist offen! Danke, dass du so gut hilfst."
	if model.locks_open() > 0:
		return "Schön, dass du wieder im Labor bist! Noch %d Schloss%s, dann ist die Tür offen." % [
			3 - model.locks_open(), "" if 3 - model.locks_open() == 1 else "er"
		]
	return "Wir sind im Zauberlabor! Die Tür zur Sternwarte hat wieder drei Schlösser. Tipp im Raum alles an, was leuchtet!"


func _finished_text() -> String:
	return "Alle drei Schlösser sind offen! Die Tür zur Sternwarte geht auf. Dort oben finden wir den letzten Zauber für meine Blase."


func _locked_door_text() -> String:
	return "Die Tür zur Sternwarte hat drei Schlösser: Zaubertrank, Glasreihe und Zahnradwand."


func _build_room() -> void:
	# Dieselbe Bretterwand wie im Spielzimmer, mit grünlichem Laborschimmer.
	_room_shell(Color(0.6, 0.72, 0.68), Color(0.4, 0.5, 0.47))
	_rug(Vector3(0.2, 0, 0.6), Vector2(4.2, 3.4))
	_furniture()
	_cage_and_baby(Vector3(2.7, 0.3, 2.35), -32.0)
	_cauldron()
	_bottle_table()
	_chalkboard()
	_jar_shelf()
	_gear_wall()
	_door(DOOR_AT)
	_door_rod()


func _tick(delta: float, t: float) -> void:
	if fire_light != null:
		fire_light.light_energy = 1.6 + 0.35 * sin(t * 9.0) + 0.2 * sin(t * 23.0)
	if cauldron_light != null:
		cauldron_light.light_energy = 0.9 + 0.25 * sin(t * 2.5)
	for i in range(bubbles.size()):
		var phase := fmod(t * 0.55 + float(i) / float(bubbles.size()), 1.0)
		var b := bubbles[i]
		var angle := float(i) * 2.4
		b.position = Vector3(cos(angle) * 0.18 * (1.0 - phase * 0.4), 0.52 + phase * 0.32, sin(angle) * 0.18)
		# kit.sphere legt die Größe in die Skalierung: Durchmesser 7 cm mal Faktor.
		b.scale = Vector3.ONE * 0.07 * (0.6 + phase * 0.6) * (1.0 - smoothstep(0.75, 1.0, phase))
	if card_light != null and card_node != null and card_node.visible:
		card_light.light_energy = 0.6 + 0.4 * sin(t * 3.0)
	if liquid_reset_clock > 0.0:
		liquid_reset_clock -= delta
		if liquid_reset_clock <= 0.0:
			_refresh_cauldron()
	# Zahnräder: der Motor dreht immer, die anderen nur ohne Klemmen.
	for peg in gear_nodes:
		var node: Node3D = gear_nodes[peg]
		var direction := int(gear_turning.get(peg, 0))
		if gear_jammed and peg == model.motor_peg:
			node.rotation.z = 0.05 * sin(t * 30.0)
			continue
		node.rotation.z -= float(direction) * GEAR_SPEED * delta


func _activate_room(data: Dictionary) -> void:
	match str(data["kind"]):
		"kessel":
			open_station("kessel")
		"flasche":
			if station != "kessel":
				open_station("kessel")
			else:
				pour(str(data["base"]))
		"tafel":
			open_station("tafel")
		"karte":
			if station != "tafel":
				open_station("tafel")
			take_card()
		"reihe":
			open_station("reihe")
		"zahnradwand":
			open_station("zahnrad")
		"stift":
			if station != "zahnrad":
				open_station("zahnrad")
			else:
				toggle_peg(data["peg"])


func _fill_panel(id: String) -> void:
	match id:
		"kessel":
			_kessel_panel()
		"tafel":
			_tafel_panel()
		"reihe":
			_reihe_panel()
		"zahnrad":
			_zahnrad_panel()


func _hint_target() -> String:
	match station:
		"kessel", "tafel":
			if not model.is_solved("trank"):
				return "trank"
		"reihe":
			if not model.is_solved("reihe"):
				return "reihe"
		"zahnrad":
			if not model.is_solved("zahnrad"):
				return "zahnrad"
	return super._hint_target()


func _after_hint(puzzle: String) -> void:
	if int(model.hints_used.get(puzzle, 0)) < 3:
		return
	if puzzle == "trank" and not model.card_found and card_node != null:
		_pulse(card_node)
	if puzzle == "zahnrad":
		var peg: Vector2i = model.hint_peg()
		if peg_nodes.has(peg):
			_pulse(peg_nodes[peg])


func _refresh_all() -> void:
	super._refresh_all()
	_refresh_cauldron()
	_refresh_card()
	_refresh_jars()
	_refresh_gears()


# ------------------------------------------------------------- Aufbau ---


func _furniture() -> void:
	_room_prop("shelf", Vector3(-4.18, 0, 1.75), 90.0)
	_room_prop("window", Vector3(4.28, 0.55, 2.15), -90.0, 0.9)
	_room_prop("clock", Vector3(-3.3, 3.35, -2.96), 0.0, 0.8)
	_room_prop("plant", Vector3(3.95, 0, -2.6), -40.0, 1.0)
	_room_prop("plant", Vector3(-3.9, 0, 3.0), 30.0, 1.1)
	_room_prop("chair", Vector3(2.1, 0, -1.6), -150.0)
	_hanging_lamp(Vector3(-1.9, 3.05, -0.4))
	_hanging_lamp(Vector3(1.9, 3.05, 0.2))


## Drehkörper aus einem Umriss (Radius, Höhe), von unten nach oben.
func _lathe(profile: PackedVector2Array, segments: int = 28) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count := profile.size()
	var normals: Array[Vector2] = []
	for i in range(count):
		var a := profile[maxi(i - 1, 0)]
		var b := profile[mini(i + 1, count - 1)]
		var tangent := (b - a).normalized()
		normals.append(Vector2(tangent.y, -tangent.x))
	for s in range(segments):
		var a0 := TAU * float(s) / float(segments)
		var a1 := TAU * float(s + 1) / float(segments)
		for i in range(count - 1):
			var quad := [
				[profile[i], normals[i], a0], [profile[i + 1], normals[i + 1], a0],
				[profile[i + 1], normals[i + 1], a1], [profile[i], normals[i], a1],
			]
			for index in [0, 1, 2, 0, 2, 3]:
				var p: Vector2 = quad[index][0]
				var n: Vector2 = quad[index][1]
				var angle: float = quad[index][2]
				st.set_normal(Vector3(n.x * cos(angle), n.y, n.x * sin(angle)).normalized())
				st.add_vertex(Vector3(p.x * cos(angle), p.y, p.x * sin(angle)))
	return st.commit()


func _double_sided(base: Material) -> StandardMaterial3D:
	var mat := (base as StandardMaterial3D).duplicate() as StandardMaterial3D
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat


func _glass_material(tint: Color = Color(0.82, 0.95, 1.0, 0.22)) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = tint
	mat.roughness = 0.18
	mat.metallic_specular = 0.35
	mat.cull_mode = BaseMaterial3D.CULL_BACK
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	return mat


func _liquid_material(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.15
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 0.55
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat


func _mesh(parent: Node3D, mesh: Mesh, at: Vector3, material: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = at
	node.material_override = material
	parent.add_child(node)
	return node


## Der Zauberkessel aus Gusseisen auf drei Füßen über einem kleinen Feuer.
func _cauldron() -> void:
	cauldron_root = Node3D.new()
	cauldron_root.name = "Cauldron"
	cauldron_root.position = CAULDRON_AT
	add_child(cauldron_root)
	var iron := _double_sided(ROOM.material("iron"))
	var pot := PackedVector2Array([
		Vector2(0.0, 0.12), Vector2(0.18, 0.13), Vector2(0.32, 0.2), Vector2(0.41, 0.33),
		Vector2(0.43, 0.46), Vector2(0.39, 0.58), Vector2(0.34, 0.64), Vector2(0.36, 0.68),
	])
	_mesh(cauldron_root, _lathe(pot, 36), Vector3.ZERO, iron)
	var rim := TorusMesh.new()
	rim.inner_radius = 0.32
	rim.outer_radius = 0.39
	rim.rings = 36
	rim.ring_segments = 10
	_mesh(cauldron_root, rim, Vector3(0, 0.68, 0), iron)
	for i in range(3):
		var angle := TAU * float(i) / 3.0 + 0.4
		var leg: MeshInstance3D = kit.cylinder(cauldron_root, Vector3(cos(angle) * 0.3, 0.08, sin(angle) * 0.3), 0.035, 0.18, Color.WHITE)
		leg.material_override = iron
	# Glut darunter.
	var embers := Node3D.new()
	embers.name = "Embers"
	cauldron_root.add_child(embers)
	for i in range(7):
		var angle := TAU * float(i) / 7.0
		_orb(embers, Vector3(cos(angle) * 0.14, 0.03, sin(angle) * 0.14), 0.045, Color("ff7a2a"))
	_orb(embers, Vector3(0, 0.05, 0), 0.06, Color("ffb347"))
	fire_light = OmniLight3D.new()
	fire_light.position = Vector3(0, 0.15, 0.25)
	fire_light.light_color = Color("ff8a3d")
	fire_light.omni_range = 2.2
	cauldron_root.add_child(fire_light)
	# Trank-Oberfläche und Blasen.
	var surface := CylinderMesh.new()
	surface.top_radius = 0.37
	surface.bottom_radius = 0.37
	surface.height = 0.02
	surface.radial_segments = 36
	cauldron_liquid = _mesh(cauldron_root, surface, Vector3(0, 0.56, 0), _liquid_material(Color("4a5a66")))
	cauldron_light = OmniLight3D.new()
	cauldron_light.position = Vector3(0, 0.85, 0)
	cauldron_light.omni_range = 1.6
	cauldron_root.add_child(cauldron_light)
	for i in range(6):
		var bubble_mesh := _orb(cauldron_root, Vector3.ZERO, 0.035, Color("d8f7ff"))
		bubbles.append(bubble_mesh)
	# Zahnräder, die nach dem fertigen Trank im Kessel liegen.
	gear_pile = Node3D.new()
	gear_pile.name = "GearPile"
	gear_pile.position = Vector3(0, 0.6, 0)
	gear_pile.visible = false
	cauldron_root.add_child(gear_pile)
	for i in range(3):
		var gear := _gear(gear_pile, Vector3(-0.12 + 0.12 * i, 0.03 * i, 0.04 * (i % 2)), 0.55)
		gear.rotation_degrees = Vector3(-70 + 15 * i, 20 * i, 0)
	_hotspot(cauldron_root, Vector3(0, 0.4, 0), Vector3(0.95, 0.8, 0.95), {"kind": "kessel"})


## Tisch aus dem Spielzimmer mit den Farbflaschen.
func _bottle_table() -> void:
	var table := _room_prop("table", TABLE_AT, 0.0, 0.62)
	var top := 0.78
	if table != null:
		var box := _local_aabb(table)
		top = (box.position.y + box.size.y) * 0.62
	var holder := Node3D.new()
	holder.name = "Bottles"
	holder.position = TABLE_AT + Vector3(0, top, 0)
	add_child(holder)
	var bottle := PackedVector2Array([
		Vector2(0.0, 0.0), Vector2(0.075, 0.0), Vector2(0.088, 0.02), Vector2(0.09, 0.12),
		Vector2(0.082, 0.17), Vector2(0.048, 0.21), Vector2(0.03, 0.24), Vector2(0.03, 0.3),
	])
	var liquid := PackedVector2Array([
		Vector2(0.0, 0.006), Vector2(0.07, 0.006), Vector2(0.08, 0.025), Vector2(0.081, 0.13), Vector2(0.0, 0.13),
	])
	var bottle_mesh := _lathe(bottle, 24)
	var liquid_mesh := _lathe(liquid, 24)
	var names: Array = ["rot", "gelb", "blau", "weiss"]
	for i in range(names.size()):
		var base: String = names[i]
		var spot := Node3D.new()
		spot.name = "Bottle_" + base
		spot.position = Vector3(-0.42 + 0.28 * i, 0, 0.05 * (i % 2))
		holder.add_child(spot)
		bottle_nodes[base] = spot
		var color: Color = LAB.BASES[base]["color"]
		_mesh(spot, liquid_mesh, Vector3.ZERO, _liquid_material(color))
		_mesh(spot, bottle_mesh, Vector3.ZERO, _glass_material())
		var cork: MeshInstance3D = kit.cylinder(spot, Vector3(0, 0.315, 0), 0.034, 0.05, Color.WHITE)
		cork.material_override = ROOM.material("oak")
		_hotspot(spot, Vector3(0, 0.15, 0), Vector3(0.2, 0.34, 0.2), {"kind": "flasche", "base": base})


## Die Labortafel (Kreidetafel aus dem Spielzimmer) mit der Rezeptkarte.
func _chalkboard() -> void:
	var board := _room_prop("scoreboard", BOARD_AT, -90.0, 1.0)
	var holder := Node3D.new()
	holder.name = "LabBoard"
	holder.position = BOARD_AT
	holder.rotation_degrees.y = -90.0
	add_child(holder)
	var size := Vector3(1.0, 0.8, 0.05)
	if board != null:
		size = _local_aabb(board).size
	var middle_y := size.y * 0.5 if board != null else 0.6
	var chalk := Color("eef3e6")
	var words := Label3D.new()
	words.text = "Zauberlabor"
	words.font_size = 64
	words.pixel_size = 0.0022
	words.modulate = chalk
	words.outline_size = 0
	words.position = Vector3(0, middle_y + size.y * 0.3, 0.06)
	holder.add_child(words)
	var doodle := Label3D.new()
	doodle.text = "●  +  ●  =  ?"
	doodle.font_size = 64
	doodle.pixel_size = 0.0024
	doodle.modulate = chalk
	doodle.outline_size = 0
	doodle.position = Vector3(-0.12, middle_y - size.y * 0.05, 0.06)
	holder.add_child(doodle)
	# Die Rezeptkarte steckt mit einer Nadel unten rechts an der Tafel.
	card_node = Node3D.new()
	card_node.name = "RecipeCard"
	card_node.position = Vector3(size.x * 0.28, middle_y - size.y * 0.28, 0.07)
	card_node.rotation_degrees.z = -8.0
	holder.add_child(card_node)
	var paper: MeshInstance3D = kit.box(card_node, Vector3.ZERO, Vector3(0.24, 0.17, 0.01), Color("fbf1d6"))
	paper.material_override = ROOM.material("ceramic")
	var blot := _orb(card_node, Vector3(-0.05, 0.0, 0.012), 0.035, Color("a46ef0"))
	blot.scale = Vector3(0.07, 0.07, 0.014)
	var plus := Label3D.new()
	plus.text = "?"
	plus.font_size = 48
	plus.pixel_size = 0.002
	plus.modulate = Color("5a3a20")
	plus.outline_size = 0
	plus.position = Vector3(0.05, 0, 0.012)
	card_node.add_child(plus)
	_orb(card_node, Vector3(0, 0.07, 0.015), 0.014, Color("e5484d"))
	card_light = OmniLight3D.new()
	card_light.light_color = Color("fff2c4")
	card_light.omni_range = 0.6
	card_light.position = Vector3(0, 0, 0.2)
	card_node.add_child(card_light)
	_hotspot(card_node, Vector3.ZERO, Vector3(0.3, 0.24, 0.08), {"kind": "karte"})
	_hotspot(holder, Vector3(0, middle_y, 0.02), Vector3(size.x, size.y, 0.04), {"kind": "tafel"})


## Wandbrett mit sechs Gläsern: fünf zeigen die Reihe, das sechste ist leer.
func _jar_shelf() -> void:
	var shelf := Node3D.new()
	shelf.name = "JarShelf"
	shelf.position = Vector3(SHELF_X, 1.12, 0)
	add_child(shelf)
	var middle_z := JAR_Z0 + JAR_STEP * 2.5
	var plank: MeshInstance3D = kit.box(shelf, Vector3(0.02, 0, middle_z), Vector3(0.34, 0.05, JAR_STEP * 6 + 0.2), Color.WHITE)
	plank.material_override = ROOM.material("walnut")
	for z in [JAR_Z0 - 0.1, JAR_Z0 + JAR_STEP * 5 + 0.1]:
		var bracket: MeshInstance3D = kit.box(shelf, Vector3(-0.1, -0.12, z), Vector3(0.12, 0.22, 0.04), Color.WHITE)
		bracket.material_override = ROOM.material("brass")
	var jar := PackedVector2Array([
		Vector2(0.0, 0.0), Vector2(0.12, 0.0), Vector2(0.135, 0.02), Vector2(0.135, 0.27),
		Vector2(0.12, 0.3), Vector2(0.1, 0.31),
	])
	var jar_mesh := _lathe(jar, 28)
	var water := CylinderMesh.new()
	water.top_radius = 0.125
	water.bottom_radius = 0.125
	water.height = 0.22
	water.radial_segments = 24
	for i in range(6):
		var spot := Node3D.new()
		spot.name = "Jar%d" % i
		spot.position = Vector3(0.02, 0.025, JAR_Z0 + JAR_STEP * (5 - i))
		shelf.add_child(spot)
		var tint := Color(0.55, 0.9, 0.95, 0.12) if i < 5 else Color(0.85, 0.8, 1.0, 0.08)
		_mesh(spot, water, Vector3(0, 0.125, 0), _glass_material(tint))
		_mesh(spot, jar_mesh, Vector3.ZERO, _glass_material())
		var lid: MeshInstance3D = kit.cylinder(spot, Vector3(0, 0.33, 0), 0.11, 0.04, Color.WHITE)
		lid.material_override = ROOM.material("oak")
		var contents := Node3D.new()
		contents.name = "Contents"
		contents.position = Vector3(0.0, 0.15, 0)
		# Die Zeichen schauen in den Raum (das Brett hängt an der linken Wand).
		contents.rotation_degrees.y = 90.0
		spot.add_child(contents)
		jar_nodes.append(spot)
	answer_jar = jar_nodes[5]
	var mark := Label3D.new()
	mark.name = "Question"
	mark.text = "?"
	mark.font_size = 96
	mark.pixel_size = 0.0022
	mark.modulate = GOLD
	mark.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	mark.position = Vector3(0, 0.15, 0)
	answer_jar.add_child(mark)
	_hotspot(shelf, Vector3(0.02, 0.18, middle_z), Vector3(0.4, 0.42, JAR_STEP * 6), {"kind": "reihe"})


func _jar_fill(jar: Node3D, data: Dictionary) -> void:
	var contents := jar.get_node("Contents") as Node3D
	for child in contents.get_children():
		child.queue_free()
	if data.is_empty():
		return
	var cell := TOKENS.cell(data, 0.15)
	contents.add_child(cell)


## Ein Zahnrad aus Messing (eigene Form, flach in XY, Achse Z).
func _gear_mesh() -> Mesh:
	if gear_mesh_cache != null:
		return gear_mesh_cache
	var outline := PackedVector2Array()
	for i in range(GEAR_TEETH):
		var base := TAU * float(i) / float(GEAR_TEETH)
		var step := TAU / float(GEAR_TEETH)
		outline.append(Vector2(cos(base), sin(base)) * GEAR_ROOT)
		outline.append(Vector2(cos(base + step * 0.18), sin(base + step * 0.18)) * GEAR_TIP)
		outline.append(Vector2(cos(base + step * 0.5), sin(base + step * 0.5)) * GEAR_TIP)
		outline.append(Vector2(cos(base + step * 0.68), sin(base + step * 0.68)) * GEAR_ROOT)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half := 0.025
	var n := outline.size()
	for side in [1.0, -1.0]:
		st.set_normal(Vector3(0, 0, side))
		for i in range(n):
			var a := outline[i]
			var b := outline[(i + 1) % n]
			st.add_vertex(Vector3(0, 0, side * half))
			st.add_vertex(Vector3(a.x, a.y, side * half))
			st.add_vertex(Vector3(b.x, b.y, side * half))
	for i in range(n):
		var a := outline[i]
		var b := outline[(i + 1) % n]
		var edge := b - a
		st.set_normal(Vector3(edge.y, -edge.x, 0).normalized())
		for p in [Vector3(a.x, a.y, half), Vector3(a.x, a.y, -half), Vector3(b.x, b.y, -half),
				Vector3(a.x, a.y, half), Vector3(b.x, b.y, -half), Vector3(b.x, b.y, half)]:
			st.add_vertex(p)
	gear_mesh_cache = st.commit()
	return gear_mesh_cache


func _gear(parent: Node3D, at: Vector3, size: float = 1.0, special: Color = Color(0, 0, 0, 0)) -> Node3D:
	var gear := Node3D.new()
	gear.position = at
	gear.scale = Vector3.ONE * size
	parent.add_child(gear)
	# Messing ohne Metall-Spiegelung: im Raum gibt es keine Umgebung, die ein
	# Metall spiegeln könnte, es würde fast schwarz aussehen.
	var tone := special if special.a > 0.0 else Color("d9aa55")
	var brass := StandardMaterial3D.new()
	brass.albedo_color = tone
	brass.metallic = 0.25
	brass.roughness = 0.38
	brass.emission_enabled = true
	brass.emission = tone
	brass.emission_energy_multiplier = 0.35 if special.a > 0.0 else 0.12
	brass.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mesh(gear, _gear_mesh(), Vector3.ZERO, brass)
	var hub: MeshInstance3D = kit.cylinder(gear, Vector3(0, 0, 0.02), 0.05, 0.06, Color.WHITE)
	hub.rotation_degrees.x = 90.0
	hub.material_override = ROOM.material("walnut")
	# Zwei Speichenlöcher als dunkle Punkte, damit man das Drehen sieht.
	for k in range(3):
		var angle := TAU * float(k) / 3.0
		var dot := _orb(gear, Vector3(cos(angle) * 0.1, sin(angle) * 0.1, 0.026), 0.022, Color("3b2a18"))
		dot.scale = Vector3(0.044, 0.044, 0.011)
	return gear


func peg_world(peg: Vector2i) -> Vector3:
	var p: Vector2 = LAB.peg_position(peg)
	var size := Vector2(float(model.lattice.x - 1) + 0.5, float(model.lattice.y - 1) * 0.866)
	return BOARD_CENTER + Vector3((p.x - size.x * 0.5) * PEG_STEP, (size.y * 0.5 - p.y) * PEG_STEP, 0.07)


## Die Zahnradwand: Holzbrett mit Messingstiften, links der Motor, rechts das
## Türrad mit dem Pfeil, in welche Richtung es sich drehen soll.
func _gear_wall() -> void:
	gear_board = Node3D.new()
	gear_board.name = "GearWall"
	add_child(gear_board)
	var width := (float(model.lattice.x - 1) + 0.5) * PEG_STEP + 0.75
	var height := float(model.lattice.y - 1) * 0.866 * PEG_STEP + 0.75
	var board: MeshInstance3D = kit.box(gear_board, BOARD_CENTER, Vector3(width, height, 0.06), Color.WHITE)
	board.material_override = ROOM.material("walnut")
	for spec in [
		[Vector3(0, height * 0.5, 0), Vector3(width + 0.1, 0.08, 0.1)],
		[Vector3(0, -height * 0.5, 0), Vector3(width + 0.1, 0.08, 0.1)],
		[Vector3(width * 0.5, 0, 0), Vector3(0.08, height, 0.1)],
		[Vector3(-width * 0.5, 0, 0), Vector3(0.08, height, 0.1)],
	]:
		var trim: MeshInstance3D = kit.box(gear_board, BOARD_CENTER + spec[0], spec[1], Color.WHITE)
		trim.material_override = ROOM.material("oak")
	_hotspot(gear_board, BOARD_CENTER + Vector3(0, 0, 0.02), Vector3(width, height, 0.06), {"kind": "zahnradwand"})
	for peg in model.pegs:
		var at := peg_world(peg)
		var pin := Node3D.new()
		pin.position = at
		gear_board.add_child(pin)
		var stem: MeshInstance3D = kit.cylinder(pin, Vector3(0, 0, -0.01), 0.022, 0.09, Color.WHITE)
		stem.rotation_degrees.x = 90.0
		stem.material_override = ROOM.material("brass")
		var ring := TorusMesh.new()
		ring.inner_radius = 0.045
		ring.outer_radius = 0.06
		var marker := _mesh(pin, ring, Vector3(0, 0, -0.03), ROOM.material("gold"))
		marker.name = "Marker"
		marker.rotation_degrees.x = 90.0
		peg_nodes[peg] = pin
		if peg != model.motor_peg and peg != model.target_peg:
			_hotspot(pin, Vector3(0, 0, 0.05), Vector3(0.3, 0.3, 0.14), {"kind": "stift", "peg": peg})
	# Motor (Kristall gibt Kraft) und Türrad (rot umrandet, mit Pfeil).
	var motor := _gear(gear_board, peg_world(model.motor_peg) + Vector3(0, 0, 0.02), 1.0, Color("7aebff"))
	gear_nodes[model.motor_peg] = motor
	_orb(gear_board, peg_world(model.motor_peg) + Vector3(0, 0, 0.09), 0.05, CYAN)
	_arc_arrow(gear_board, peg_world(model.motor_peg) + Vector3(0, 0, 0.08), 0.27, LAB.CLOCKWISE, CYAN)
	var door_gear := _gear(gear_board, peg_world(model.target_peg) + Vector3(0, 0, 0.02), 1.0, Color("f2875a"))
	gear_nodes[model.target_peg] = door_gear
	target_arrow = _arc_arrow(gear_board, peg_world(model.target_peg) + Vector3(0, 0, 0.08), 0.27, model.target_direction, GOLD)
	var label_motor := Label3D.new()
	label_motor.text = "Motor"
	label_motor.font_size = 40
	label_motor.pixel_size = 0.0024
	label_motor.position = peg_world(model.motor_peg) + Vector3(0, -0.3, 0.06)
	label_motor.modulate = CYAN
	gear_board.add_child(label_motor)
	var label_door := Label3D.new()
	label_door.text = "Türrad"
	label_door.font_size = 40
	label_door.pixel_size = 0.0024
	label_door.position = peg_world(model.target_peg) + Vector3(0, -0.3, 0.06)
	label_door.modulate = GOLD
	gear_board.add_child(label_door)


## Gebogener Pfeil um ein Zahnrad: im Uhrzeigersinn (1) oder dagegen (-1).
func _arc_arrow(parent: Node3D, center: Vector3, radius: float, direction: int, color: Color) -> Node3D:
	var arrow := Node3D.new()
	arrow.position = center
	parent.add_child(arrow)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var width := 0.022
	var start := deg_to_rad(110.0)
	var sweep := deg_to_rad(250.0)
	var steps := 30
	# Im Uhrzeigersinn heißt (von vorne gesehen) fallender Winkel.
	var sign := -1.0 if direction == LAB.CLOCKWISE else 1.0
	for i in range(steps):
		var a0 := start + sign * sweep * float(i) / float(steps)
		var a1 := start + sign * sweep * float(i + 1) / float(steps)
		var p0i := Vector3(cos(a0), sin(a0), 0) * (radius - width)
		var p0o := Vector3(cos(a0), sin(a0), 0) * (radius + width)
		var p1i := Vector3(cos(a1), sin(a1), 0) * (radius - width)
		var p1o := Vector3(cos(a1), sin(a1), 0) * (radius + width)
		for p in [p0i, p0o, p1o, p0i, p1o, p1i]:
			st.set_normal(Vector3(0, 0, 1))
			st.add_vertex(p)
	var end := start + sign * sweep
	var tip_dir := Vector3(-sin(end), cos(end), 0) * sign
	var base := Vector3(cos(end), sin(end), 0) * radius
	var outward := Vector3(cos(end), sin(end), 0)
	for p in [base + outward * 0.06, base - outward * 0.06, base + tip_dir * 0.09]:
		st.set_normal(Vector3(0, 0, 1))
		st.add_vertex(p)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mesh(arrow, st.commit(), Vector3.ZERO, mat)
	return arrow


## Messingstange vom Türrad zum Türschloss.
func _door_rod() -> void:
	var from := peg_world(model.target_peg) + Vector3(0, 0, -0.02)
	var to := DOOR_AT + Vector3(-0.7, from.y, 0.1)
	var length := to.x - from.x
	rod = kit.cylinder(self, Vector3((from.x + to.x) * 0.5, from.y, from.z), 0.018, length, Color.WHITE)
	rod.rotation_degrees.z = 90.0
	rod.material_override = ROOM.material("brass")
	var lock: MeshInstance3D = kit.box(self, to + Vector3(0.05, 0, 0), Vector3(0.12, 0.16, 0.08), Color.WHITE)
	lock.material_override = ROOM.material("iron")


func _pulse(node: Node3D) -> void:
	var base := node.scale
	var tween := create_tween().set_loops(3)
	tween.tween_property(node, "scale", base * 1.35, 0.25)
	tween.tween_property(node, "scale", base, 0.25)


# ------------------------------------------------------------- Tafeln ---


func _kessel_panel() -> void:
	_panel_title("Der Zauberkessel")
	if model.is_solved("trank"):
		_panel_text("Der Trank ist fertig! Im Kessel lagen %d Zahnräder. Sie gehören an die Zahnradwand." % model.gears_needed)
		return
	if not model.card_found:
		_panel_text("Welcher Trank soll es werden? Ohne Rezept weiß das niemand. Irgendwo im Labor steckt eine Rezeptkarte.")
		return
	panel_box.add_child(_recipe_row())
	var target: Dictionary = model.current_target()
	var count: int = model.potion_targets.size()
	var line := "Brau den Trank %s." % str(target.get("name", ""))
	if count > 1:
		line = "Trank %d von %d: %s." % [model.potion_index + 1, count, str(target.get("name", ""))]
	_panel_text(line + " Gieß zwei Flaschen in den Kessel.")
	if model.cauldron.size() == 1:
		_panel_text("Im Kessel ist schon %s. Jetzt die zweite Flasche." % LAB.BASES[model.cauldron[0]]["name"])
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	panel_box.add_child(grid)
	for base in model.bases():
		var color: Color = LAB.BASES[base]["color"]
		var button := KIT.button(_bottle_name(base), func(): pour(base), 170, color.darkened(0.15))
		button.custom_minimum_size.y = 56
		if base == "weiss" or base == "gelb":
			button.add_theme_color_override("font_color", Color("2a1846"))
		grid.add_child(button)
		option_buttons.append(button)


func _bottle_name(base: String) -> String:
	return {"rot": "Rote Flasche", "gelb": "Gelbe Flasche", "blau": "Blaue Flasche", "weiss": "Weiße Flasche"}[base]


func _recipe_row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	for i in range(model.potion_targets.size()):
		var badge := PotionBadge.new()
		var info: Dictionary = LAB.MIXES[model.potion_targets[i]]
		badge.setup(info["color"], str(info["name"]), i < model.potion_index or model.is_solved("trank"), i == model.potion_index)
		row.add_child(badge)
	return row


func _tafel_panel() -> void:
	_panel_title("Die Labortafel")
	if not model.card_found:
		_panel_text("Lauter Kreidezeichnungen ... und unten rechts steckt eine kleine Karte!")
		var take := KIT.button("Rezeptkarte nehmen", take_card, 240, Color("a46ef0"))
		take.custom_minimum_size.y = 56
		panel_box.add_child(take)
		return
	_panel_text("Die Rezeptkarte zeigt, welche Tränke wir brauen müssen:")
	panel_box.add_child(_recipe_row())
	_panel_text("Welche Farben dafür in den Kessel gehören, steht nicht drauf. Das finden wir selbst heraus!")


func _reihe_panel() -> void:
	_panel_title("Die Glasreihe")
	if model.is_solved("reihe"):
		_panel_text("Das letzte Glas leuchtet. Die Reihe ist vollständig!")
	else:
		_panel_text("In den Gläsern schwimmen Zauberzeichen. Was gehört in das leere Glas am Ende?")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	var cell_width := floorf((panel_inner_width - 5.0 * 4.0) / 6.0) - 8.0
	for i in range(6):
		var cell := PanelContainer.new()
		var style := KIT.tinted_panel(Color(0.1, 0.14, 0.22, 0.9), Color("7aebff") if i < 5 else GOLD, 8)
		style.set_content_margin_all(4)
		cell.add_theme_stylebox_override("panel", style)
		var picture := TOKENS.Picture.new()
		picture.custom_minimum_size = Vector2(maxf(32.0, cell_width), 52)
		if i < 5 or model.is_solved("reihe"):
			picture.set_cell(model.row_cells[i])
		cell.add_child(picture)
		row.add_child(cell)
	panel_box.add_child(row)
	if model.is_solved("reihe"):
		return
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	panel_box.add_child(grid)
	for i in range(model.row_options.size()):
		var button := Button.new()
		button.custom_minimum_size = Vector2(150, 72)
		# Dunkler Grund wie bei den Gläsern: Gold und Weiß bleiben gut sichtbar.
		button.add_theme_stylebox_override("normal", KIT.tinted_panel(Color(0.1, 0.14, 0.22, 0.95), Color("a46ef0"), 12))
		button.add_theme_stylebox_override("hover", KIT.tinted_panel(Color(0.14, 0.18, 0.3, 0.95), GOLD, 12))
		button.add_theme_stylebox_override("pressed", KIT.tinted_panel(Color(0.18, 0.2, 0.34, 0.95), GOLD, 12))
		var picture := TOKENS.Picture.new()
		picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		picture.offset_left = 10
		picture.offset_right = -10
		picture.offset_top = 8
		picture.offset_bottom = -8
		picture.set_cell(model.row_options[i])
		button.add_child(picture)
		var index := i
		button.pressed.connect(func(): choose_row(index))
		grid.add_child(button)
		option_buttons.append(button)


func _zahnrad_panel() -> void:
	_panel_title("Die Zahnradwand")
	if model.is_solved("zahnrad"):
		_panel_text("Das Türrad dreht sich richtig herum und schiebt den Riegel auf!")
		return
	if model.gears_left() == 0 and model.placed.is_empty():
		_panel_text("Der Motor dreht sich schon, aber bis zum Türrad fehlen Zahnräder. Vielleicht findet man welche im Zauberkessel?")
		return
	_panel_text("Tipp auf einen Stift: Zahnrad drauf oder wieder runter. Jedes Zahnrad dreht sich andersherum als sein Nachbar.")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	var motor := TurnBadge.new()
	motor.setup("Motor", LAB.CLOCKWISE, CYAN)
	row.add_child(motor)
	var door := TurnBadge.new()
	door.setup("Türrad soll", model.target_direction, GOLD)
	row.add_child(door)
	panel_box.add_child(row)
	gear_status_label = _panel_text("")
	_update_gear_status()
	var clear := KIT.button("Alle Zahnräder abnehmen", clear_gears, 260)
	clear.custom_minimum_size.y = 52
	panel_box.add_child(clear)


func _update_gear_status() -> void:
	if gear_status_label == null or not is_instance_valid(gear_status_label):
		return
	var text := "Zahnräder übrig: %d" % model.gears_left()
	var state: Dictionary = model.gear_state()
	if bool(state["jammed"]):
		text += "\nDie Räder klemmen! Drei Räder, die sich alle berühren, können sich nicht drehen."
	elif int(state["target"]) != 0 and int(state["target"]) != model.target_direction:
		text += "\nDas Türrad dreht sich falsch herum. Probier einen anderen Weg!"
	gear_status_label.text = text


# ------------------------------------------------------------- Rätsel ---


func take_card() -> bool:
	if model.card_found:
		return false
	model.find_card()
	AudioManager.play_sfx("card_flip")
	_save()
	_refresh_card()
	_baby_play("agree")
	var first: Dictionary = model.current_target()
	_say("Ein Rezept! Wir brauchen einen Trank in %s. Komm, wir mischen ihn im Kessel!" % str(first.get("name", "")), 7.0)
	if station == "tafel":
		_build_panel("tafel")
	return true


## Eine Flasche in den Kessel gießen (Knopf oder Antippen der Flasche).
func pour(base: String) -> String:
	if not model.card_found:
		_say("Erst brauchen wir das Rezept. Es steckt irgendwo im Labor.")
		return ""
	if model.is_solved("trank"):
		return ""
	var result: String = model.pour(base)
	_tilt_bottle(base)
	AudioManager.play_sfx("count_tick")
	match result:
		"":
			_set_liquid(LAB.BASES[base]["color"])
			_say("Blubb! Jetzt noch eine zweite Farbe dazu.", 4.0)
		"falsch":
			AudioManager.play_sfx("answer_wrong")
			_baby_play("think")
			_shake(cauldron_root)
			var made := "eine trübe Brühe"
			if not model.last_mix.is_empty():
				made = str(LAB.MIXES[model.last_mix]["name"])
			_set_liquid(LAB.MIXES[model.last_mix]["color"] if not model.last_mix.is_empty() else Color("6b5a4a"))
			liquid_reset_clock = 1.4
			_say("Das wurde %s, wir brauchen %s. Der Kessel ist wieder leer, probier es nochmal." % [
				made, str(model.current_target().get("name", ""))
			], 7.0)
		"richtig":
			AudioManager.play_sfx("puzzle_snap")
			_baby_play("cheer")
			_set_liquid(LAB.MIXES[model.last_mix]["color"])
			liquid_reset_clock = 1.6
			_say("Richtig! Jetzt der nächste Trank: %s." % str(model.current_target().get("name", "")), 6.0)
		"fertig":
			AudioManager.play_sfx("treasure_found")
			_set_liquid(LAB.MIXES[model.last_mix]["color"])
			gear_pile.visible = true
			_lock_opened("Der Trank ist fertig! Im Kessel glitzern Zahnräder. Die gehören an die Zahnradwand.")
	_save()
	if station == "kessel":
		_build_panel("kessel")
	return result


func choose_row(option: int) -> bool:
	if model.is_solved("reihe"):
		return false
	if not model.choose_row(option):
		AudioManager.play_sfx("answer_wrong")
		_baby_play("think")
		if option >= 0 and option < option_buttons.size():
			_shake(option_buttons[option])
		_say("Hmm, das passt nicht. Schau, was sich in der Reihe wiederholt.", 5.0)
		return false
	AudioManager.play_sfx("puzzle_snap")
	_refresh_jars()
	_lock_opened("Genau! Das letzte Glas leuchtet auf. Das zweite Schloss ist offen.")
	if station == "reihe":
		_build_panel("reihe")
	return true


## Antippen eines Stifts an der Zahnradwand.
func toggle_peg(peg: Vector2i) -> bool:
	if model.is_solved("zahnrad"):
		return false
	if model.gears_left() == 0 and model.placed.is_empty():
		_say("Wir haben noch keine Zahnräder. Vielleicht gibt es welche im Zauberkessel?", 6.0)
		return false
	var had: bool = model.placed.has(peg)
	if not had and model.gears_left() == 0:
		_say("Alle Zahnräder stecken schon. Nimm eins ab und probier einen anderen Stift.", 6.0)
		return false
	if not model.toggle_gear(peg):
		return false
	AudioManager.play_sfx("build_place" if not had else "ui_click")
	_refresh_gears()
	_save()
	var state: Dictionary = model.gear_state()
	if model.is_solved("zahnrad"):
		_lock_opened("Das Türrad dreht sich richtig herum! Der Riegel geht auf.")
		if station == "zahnrad":
			_build_panel("zahnrad")
		return true
	if bool(state["jammed"]):
		AudioManager.play_sfx("answer_wrong")
		_baby_play("think")
		_say("Knirsch! Die Räder klemmen. Drei Räder, die sich alle berühren, gehen nicht.", 6.0)
	elif int(state["target"]) != 0:
		_baby_play("think")
		_say("Das Türrad dreht sich, aber falsch herum! Schau auf den Pfeil und probier einen Umweg.", 7.0)
	_update_gear_status()
	return true


func clear_gears() -> void:
	for peg in model.placed.duplicate():
		model.toggle_gear(peg)
	AudioManager.play_sfx("ui_click")
	_refresh_gears()
	_save()
	_update_gear_status()


# ------------------------------------------------------------- Anzeige ---


func _set_liquid(color: Color) -> void:
	if cauldron_liquid == null:
		return
	cauldron_liquid.material_override = _liquid_material(color)
	cauldron_light.light_color = color


func _refresh_cauldron() -> void:
	if cauldron_liquid == null:
		return
	if model.is_solved("trank"):
		_set_liquid(LAB.MIXES[model.potion_targets[model.potion_targets.size() - 1]]["color"])
	elif model.cauldron.size() == 1:
		_set_liquid(LAB.BASES[model.cauldron[0]]["color"])
	else:
		_set_liquid(Color("5a7a86"))
	gear_pile.visible = model.is_solved("trank") and model.gears_left() > 0


func _tilt_bottle(base: String) -> void:
	if not bottle_nodes.has(base):
		return
	var node: Node3D = bottle_nodes[base]
	var tween := create_tween()
	tween.tween_property(node, "rotation_degrees:z", 35.0, 0.18)
	tween.tween_property(node, "rotation_degrees:z", 0.0, 0.3)


func _refresh_card() -> void:
	if card_node != null:
		card_node.visible = not model.card_found


func _refresh_jars() -> void:
	for i in range(jar_nodes.size()):
		if i < 5:
			_jar_fill(jar_nodes[i], model.row_cells[i])
	var solved: bool = model.is_solved("reihe")
	_jar_fill(answer_jar, model.row_cells[5] if solved else {})
	var mark := answer_jar.get_node_or_null("Question")
	if mark != null:
		mark.visible = not solved


func _refresh_gears() -> void:
	for peg in gear_nodes.keys():
		if peg == model.motor_peg or peg == model.target_peg:
			continue
		if not model.placed.has(peg):
			(gear_nodes[peg] as Node3D).queue_free()
			gear_nodes.erase(peg)
	for peg in model.placed:
		if not gear_nodes.has(peg):
			var gear := _gear(gear_board, peg_world(peg) + Vector3(0, 0, 0.02))
			# Halbe Zahnteilung versetzt, damit die Zähne ineinander greifen.
			gear.rotation.z = PI / float(GEAR_TEETH) * float((peg.x + peg.y) % 2)
			gear_nodes[peg] = gear
	for peg in peg_nodes:
		var marker := (peg_nodes[peg] as Node3D).get_node_or_null("Marker")
		if marker != null:
			marker.visible = not gear_nodes.has(peg)
	var state: Dictionary = model.gear_state()
	gear_jammed = bool(state["jammed"])
	gear_turning = state["turning"]
	if model.is_solved("zahnrad"):
		gear_turning = {}
		# Gelöst: der ganze Weg dreht sich weiter, das Türrad richtig herum.
		var turning := {model.motor_peg: LAB.CLOCKWISE}
		var direction := LAB.CLOCKWISE
		for peg in model.gear_solution:
			direction = -direction
			turning[peg] = direction
		turning[model.target_peg] = model.target_direction
		gear_turning = turning
	if gear_pile != null:
		gear_pile.visible = model.is_solved("trank") and model.gears_left() > 0


# ------------------------------------------------------------ Bausteine ---


## Trank auf der Rezeptkarte: Farbkleks, Name, Haken wenn gebraut.
class PotionBadge extends Control:
	var color := Color.WHITE
	var title := ""
	var done := false
	var current := false

	func setup(new_color: Color, new_title: String, is_done: bool, is_current: bool) -> void:
		color = new_color
		title = new_title
		done = is_done
		current = is_current
		custom_minimum_size = Vector2(120, 96)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		queue_redraw()

	func _draw() -> void:
		var rect := Rect2(Vector2.ZERO, size)
		draw_rect(rect, Color("fdf2d8"))
		draw_rect(rect, Color("f2c25a") if current else Color("b9a37a"), false, 4.0 if current else 2.0)
		var center := Vector2(size.x * 0.5, size.y * 0.4)
		# Kolben: runder Bauch mit Hals.
		draw_rect(Rect2(center + Vector2(-7, -34), Vector2(14, 16)), Color("cfe8f0"))
		draw_circle(center, 22, Color("cfe8f0"))
		draw_circle(center + Vector2(0, 3), 18, color)
		if done:
			draw_polyline(PackedVector2Array([center + Vector2(14, 6), center + Vector2(22, 16), center + Vector2(38, -8)]),
				Color("2f8f4e"), 5.0, true)
		draw_string(get_theme_default_font(), Vector2(0, size.y - 10), title, HORIZONTAL_ALIGNMENT_CENTER,
			size.x, 18, Color("2a1846"))


## Drehrichtung als Bild: Kreis mit Pfeil, darunter der Name.
class TurnBadge extends Control:
	var title := ""
	var direction := 1
	var color := Color.WHITE

	func setup(new_title: String, new_direction: int, new_color: Color) -> void:
		title = new_title
		direction = new_direction
		color = new_color
		custom_minimum_size = Vector2(130, 110)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		queue_redraw()

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.1, 0.14, 0.22, 0.9))
		var center := Vector2(size.x * 0.5, 46)
		var radius := 28.0
		# Bildschirm-y zeigt nach unten: im Uhrzeigersinn heißt steigender Winkel.
		var start := deg_to_rad(-200.0)
		var sweep := deg_to_rad(250.0) * (1.0 if direction == 1 else -1.0)
		draw_arc(center, radius, start, start + sweep, 32, color, 5.0, true)
		var end := start + sweep
		var tip := center + Vector2(cos(end), sin(end)) * radius
		var forward := Vector2(-sin(end), cos(end)) * (1.0 if direction == 1 else -1.0)
		var side := Vector2(cos(end), sin(end))
		draw_colored_polygon(PackedVector2Array([tip + side * 9, tip - side * 9, tip + forward * 13]), color)
		draw_string(get_theme_default_font(), Vector2(0, size.y - 10), title, HORIZONTAL_ALIGNMENT_CENTER,
			size.x, 17, Color("f4f1ea"))
