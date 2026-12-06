extends "res://scripts/creative/escape/escape_room_base.gd"
## Lumos Escape Room – Raum 3: die Sternwarte, das Finale.
##
## Die Zauberblase mit Baby-Lumo ist mit hinaufgeschwebt. Hier oben hängen die
## letzten drei Schlösser am Himmelsfenster:
## - das Sternbild (Raum-Rätsel): die zerrissene Sternkarte im Raum
##   zusammensuchen, dann genau ihr Sternbild am Himmelsfenster antippen.
## - die Planetenuhr (IQ-Rätsel): wie sieht das nächste Bild der Planeten aus?
## - die Sternenringe (Logik zum Bauen): den Ringturm auf den rechten Stab
##   umsetzen, nie einen großen Ring auf einen kleineren.
## Sind alle drei offen, richtet sich das Fernrohr auf die Blase, das
## Sternenlicht lässt sie platzen und Baby-Lumo ist frei.
##
## Keine Sterne als Belohnung, kein Lernfortschritt, keine Zeitnot, kein
## Verlieren: nur der eigene Spielstand (user://lumo_escape_tower_<Kind>.json).

const TOWER = preload("res://scripts/creative/escape/escape_tower_state.gd")
const STATE = preload("res://scripts/creative/escape/escape_state.gd")
const SAVE_PREFIXES := ["lumo_escape_", "lumo_escape_lab_", "lumo_escape_tower_"]
const SKY_CENTER := Vector3(-0.9, 2.15, -2.98)
const SKY_SIZE := Vector2(3.0, 1.95)
const STAR_STEP := 0.36
const STAR_RADIUS := 0.05
const ORRERY_AT := Vector3(0.0, 0, 0.5)
const RINGS_AT := Vector3(3.0, 0, -0.9)
const RING_PEG_STEP := 0.52
const RING_TOP := 0.77
const RING_STEP := 0.055
const RING_LIFT := 0.62
const CAGE_AT := Vector3(2.75, 0.3, 2.3)
const GLOBE_AT := Vector3(-2.6, 0, 1.9)
const CRATE_AT := Vector3(-3.2, 0, -2.0)
const SHELF_AT := Vector3(-4.18, 0, -0.35)
const TELESCOPE_AT := Vector3(1.45, 0, -2.2)
const PLANET_COLORS := [Color("e5484d"), Color("4c8dff"), Color("4cc38a")]
const RING_COLORS := [Color("ffd84d"), Color("3fc47a"), Color("4c8dff"), Color("e5484d")]
const RING_NAMES := ["gelbe", "grüne", "blaue", "rote"]
const PAPER := Color("fbf1d6")

var sky_root: Node3D
var star_nodes: Dictionary = {}  # Vector2i -> Node3D
var star_glows: Dictionary = {}  # Vector2i -> MeshInstance3D
var line_root: Node3D
var star_white: StandardMaterial3D
var star_gold: StandardMaterial3D
var sky_status_label: Label
var piece_nodes: Dictionary = {}  # Versteck -> Node3D (Papierecke)
var spot_nodes: Dictionary = {}  # Versteck -> Node3D (Globus, Kiste, Regal)
var globe_spin: Node3D
var crate_lid: Node3D
var orrery_root: Node3D
var orrery_top := 0.78
var planet_nodes: Array[Node3D] = []
var ring_root: Node3D
var ring_nodes: Dictionary = {}  # Größe -> Node3D
var ring_status_label: Label
var peg_buttons: Array[Button] = []
var telescope_pivot: Node3D
var telescope_lens: Node3D
var beam: MeshInstance3D
var freed := false


func _init() -> void:
	model = TOWER.new()


# --------------------------------------------------------- Haken der Grundlage ---


func _scene_id() -> String:
	return "escape_tower"


func _save_prefix() -> String:
	return "lumo_escape_tower_"


func _title() -> String:
	return "LUMOS ESCAPE ROOM · Die Sternwarte"


func _new_game(grade: int) -> void:
	model.setup(int(Time.get_unix_time_from_system()) % 1000003 + 29, STATE.level_for_grade(grade))


func _stations() -> Dictionary:
	return {"raum": [], "himmel": [], "planeten": [], "ringe": [], "finale": []}


func _station_pose(id: String) -> Array:
	match id:
		"himmel":
			return [Vector3(SKY_CENTER.x, 2.0, 1.4), SKY_CENTER]
		"planeten":
			var center := ORRERY_AT + Vector3(0, orrery_top + 0.12, 0)
			return [center + Vector3(0.1, 1.15, 2.2), center]
		"ringe":
			return [Vector3(2.35, 1.85, 1.45), RINGS_AT + Vector3(0, 0.95, 0)]
	return [Vector3(0.0, 2.55, 6.3), Vector3(0.0, 1.05, -0.4)]


func _puzzles() -> Array:
	return TOWER.PUZZLES


func _welcome_text() -> String:
	if model.cage_open():
		return "Ich bin frei! Danke, dass du mir geholfen hast. Willst du noch ein Abenteuer erleben?"
	if model.locks_open() > 0:
		var left: int = 3 - model.locks_open()
		return "Schön, dass du wieder in der Sternwarte bist! Noch %d Schloss%s, dann platzt meine Blase." % [
			left, "" if left == 1 else "er"
		]
	return "Wir sind oben in der Sternwarte! Am Himmelsfenster hängen die letzten drei Schlösser. Wenn alle offen sind, platzt meine Blase."


func _finished_text() -> String:
	return "Alle drei Schlösser sind offen! Schau, das Fernrohr dreht sich zu mir ..."


func _build_room() -> void:
	# Dieselbe Bretterwand wie im Spielzimmer, hier oben im Nachtblau.
	_room_shell(Color(0.42, 0.5, 0.86), Color(0.26, 0.3, 0.55))
	_rug(Vector3(0.1, 0, 0.7), Vector2(4.0, 3.2))
	_furniture()
	_cage_and_baby(CAGE_AT, -32.0)
	_sky_window()
	_telescope()
	_orrery()
	_ring_tower()
	_globe()
	_crate()
	_shelf_spot()


func _tick(_delta: float, t: float) -> void:
	# Sterne funkeln leicht, jeder in seinem eigenen Takt.
	var index := 0
	for cell in star_glows:
		var glow: MeshInstance3D = star_glows[cell]
		glow.scale = Vector3.ONE * (1.0 + 0.1 * sin(t * 2.6 + float(index) * 1.7))
		index += 1
	_tick_orrery(t)
	if beam != null and beam.visible:
		(beam.material_override as StandardMaterial3D).albedo_color.a = 0.55 + 0.25 * sin(t * 18.0)


func activate(data: Dictionary) -> void:
	if str(data.get("kind", "")) == "baby" and freed:
		_baby_play("agree")
		_say(_welcome_text())
		open_station("finale")
		return
	super.activate(data)


func _activate_room(data: Dictionary) -> void:
	match str(data["kind"]):
		"himmel":
			open_station("himmel")
		"stern":
			if station != "himmel":
				open_station("himmel")
			else:
				tap_star(data["cell"])
		"versteck":
			search_spot(str(data["spot"]))
		"planetenuhr":
			open_station("planeten")
		"ringturm":
			open_station("ringe")
		"stab":
			if station != "ringe":
				open_station("ringe")
			else:
				tap_peg(int(data["peg"]))
		"fernrohr":
			if freed:
				_say("Das Fernrohr hat mit Sternenlicht meine Blase zum Platzen gebracht!")
			else:
				_say("Ein Fernrohr! Es zeigt aufs Himmelsfenster. Sein Sternenlicht ist bestimmt ganz stark.")


func open_station(id: String) -> void:
	super.open_station(id)
	# Das Finale zeigt seine Tafel in der Raumansicht, ohne Seitenversatz:
	# Baby-Lumo steht vorne rechts unterhalb der Tafel.
	if id == "finale" and not paused:
		_place_camera("raum")
		station = "finale"
		back_button.visible = false
		_layout()


func _fill_panel(id: String) -> void:
	match id:
		"himmel":
			_himmel_panel()
		"planeten":
			_planeten_panel()
		"ringe":
			_ringe_panel()
		"finale":
			_finale_panel()


func _hint_target() -> String:
	match station:
		"himmel":
			if not model.is_solved("sternbild"):
				return "sternbild"
		"planeten":
			if not model.is_solved("planeten"):
				return "planeten"
		"ringe":
			if not model.is_solved("ringe"):
				return "ringe"
	return super._hint_target()


func _after_hint(puzzle: String) -> void:
	if int(model.hints_used.get(puzzle, 0)) < 3:
		return
	match puzzle:
		"sternbild":
			if not model.card_complete():
				for spot in model.pieces_needed:
					if not model.pieces_found.has(spot):
						if spot_nodes.has(spot):
							_pulse(spot_nodes[spot])
						break
			else:
				var cell: Vector2i = model.hint_star()
				if star_nodes.has(cell):
					_pulse(star_nodes[cell])
		"ringe":
			var next: Vector2i = model.best_move()
			if next.x >= 0 and ring_nodes.has(model.top(next.x)):
				_pulse(ring_nodes[model.top(next.x)])


func _panel_cleared() -> void:
	sky_status_label = null
	ring_status_label = null
	peg_buttons.clear()


func _leaving_station() -> void:
	# Einen schwebenden Ring beim Verlassen wieder ablegen.
	if model.lifted >= 0:
		model.lifted = -1
		_refresh_rings()


func _refresh_all() -> void:
	super._refresh_all()
	_refresh_sky()
	_refresh_pieces()
	_refresh_rings()
	if model.cage_open():
		celebrated = true
		model.finished = true
		_free_baby(false)
		open_station("finale")


# ------------------------------------------------------------- Aufbau ---


func _furniture() -> void:
	_room_prop("window", Vector3(4.28, 0.55, 1.0), -90.0, 0.9)
	_room_prop("plant", Vector3(-3.9, 0, 3.05), 30.0, 1.1)
	_room_prop("chair", Vector3(0.85, 0, -1.75), -160.0)
	_hanging_lamp(Vector3(-1.6, 3.05, 0.9), Color("ffd7a0"))
	_hanging_lamp(Vector3(1.8, 3.05, 0.9), Color("ffd7a0"))


## Zylinder zwischen zwei Punkten (im Raum des Elternknotens).
func _bar(parent: Node3D, from: Vector3, to: Vector3, radius: float, material: Material) -> MeshInstance3D:
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = radius
	cylinder.bottom_radius = radius
	cylinder.height = maxf(from.distance_to(to), 0.001)
	cylinder.radial_segments = 10
	cylinder.rings = 1
	var node := _mesh(parent, cylinder, (from + to) * 0.5, material)
	node.basis = _axis_basis(to - from)
	return node


static func _axis_basis(direction: Vector3) -> Basis:
	var y := direction.normalized()
	var helper := Vector3.FORWARD if absf(y.dot(Vector3.FORWARD)) < 0.95 else Vector3.RIGHT
	var x := y.cross(helper).normalized()
	var z := x.cross(y).normalized()
	return Basis(x, y, z)


func _glow_material(color: Color, energy: float = 1.4) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = energy
	mat.roughness = 0.4
	return mat


## Das Himmelsfenster: Nachthimmel im Holzrahmen, darin die Sterne zum
## Antippen; oben im Rahmen die drei Schloss-Steine.
func _sky_window() -> void:
	sky_root = Node3D.new()
	sky_root.name = "SkyWindow"
	sky_root.position = SKY_CENTER
	add_child(sky_root)
	var walnut := ROOM.material("walnut")
	var half := SKY_SIZE * 0.5
	for spec in [
		[Vector3(0, half.y + 0.07, 0.05), Vector3(SKY_SIZE.x + 0.28, 0.14, 0.14)],
		[Vector3(0, -half.y - 0.07, 0.05), Vector3(SKY_SIZE.x + 0.28, 0.14, 0.14)],
		[Vector3(-half.x - 0.07, 0, 0.05), Vector3(0.14, SKY_SIZE.y, 0.14)],
		[Vector3(half.x + 0.07, 0, 0.05), Vector3(0.14, SKY_SIZE.y, 0.14)],
	]:
		var part: MeshInstance3D = kit.box(sky_root, spec[0], spec[1], Color.WHITE)
		part.material_override = walnut
	var sill: MeshInstance3D = kit.box(sky_root, Vector3(0, -half.y - 0.17, 0.12), Vector3(SKY_SIZE.x + 0.5, 0.07, 0.28), Color.WHITE)
	sill.material_override = ROOM.material("oak")
	# Nachthimmel als Farbverlauf, ohne Licht: er leuchtet von selbst.
	var gradient := Gradient.new()
	gradient.set_color(0, Color("2b2463"))
	gradient.set_color(1, Color("0a1030"))
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill_from = Vector2(0.5, 1.0)
	texture.fill_to = Vector2(0.5, 0.0)
	var sky_material := StandardMaterial3D.new()
	sky_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sky_material.albedo_texture = texture
	var quad := QuadMesh.new()
	quad.size = SKY_SIZE
	var sky := _mesh(sky_root, quad, Vector3.ZERO, sky_material)
	sky.name = "NightSky"
	sky.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Ganz feine, blasse Hintergrundsterne: deutlich kleiner als die Rätselsterne.
	var rng := RandomNumberGenerator.new()
	rng.seed = 4711
	var faint := _glow_material(Color(0.55, 0.65, 1.0), 0.6)
	var dot_mesh := SphereMesh.new()
	dot_mesh.radius = 0.009
	dot_mesh.height = 0.018
	dot_mesh.radial_segments = 6
	dot_mesh.rings = 3
	var placed := 0
	var guard := 0
	while placed < 26 and guard < 400:
		guard += 1
		var spot := Vector3(rng.randf_range(-half.x + 0.08, half.x - 0.08), rng.randf_range(-half.y + 0.08, half.y - 0.08), 0.012)
		var free := true
		for y in range(TOWER.SKY.y):
			for x in range(TOWER.SKY.x):
				if Vector2(spot.x, spot.y).distance_to(_star_plane(Vector2i(x, y))) < 0.12:
					free = false
		if free:
			_mesh(sky_root, dot_mesh, spot, faint)
			placed += 1
	star_white = _glow_material(Color("fff3cf"), 1.6)
	star_gold = _glow_material(GOLD, 2.6)
	var star_mesh := SphereMesh.new()
	star_mesh.radius = STAR_RADIUS
	star_mesh.height = STAR_RADIUS * 2.0
	star_mesh.radial_segments = 14
	star_mesh.rings = 7
	for cell in model.sky_stars:
		var star := Node3D.new()
		star.name = "Star_%d_%d" % [cell.x, cell.y]
		var plane := _star_plane(cell)
		star.position = Vector3(plane.x, plane.y, 0.04)
		sky_root.add_child(star)
		var glow := _mesh(star, star_mesh, Vector3.ZERO, star_white)
		glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		star_nodes[cell] = star
		star_glows[cell] = glow
		_hotspot(star, Vector3.ZERO, Vector3(0.3, 0.3, 0.1), {"kind": "stern", "cell": cell})
	# Die Linien des Sternbilds erscheinen, sobald es gefunden ist.
	line_root = Node3D.new()
	line_root.name = "ConstellationLines"
	sky_root.add_child(line_root)
	var line_material := _glow_material(GOLD, 1.8)
	var lines: Array = TOWER.SHAPE_LINES.get(model.shape_name, [])
	for pair in lines:
		var a: Vector2 = _star_plane(model.target_stars[int(pair[0])])
		var b: Vector2 = _star_plane(model.target_stars[int(pair[1])])
		var bar := _bar(line_root, Vector3(a.x, a.y, 0.03), Vector3(b.x, b.y, 0.03), 0.008, line_material)
		bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	line_root.visible = false
	_hotspot(sky_root, Vector3(0, 0, 0.0), Vector3(SKY_SIZE.x, SKY_SIZE.y, 0.04), {"kind": "himmel"})
	for i in range(3):
		var gem := _orb(sky_root, Vector3(-0.36 + 0.36 * i, half.y + 0.08, 0.16), 0.085, Color("39324f"))
		door_gems.append(gem)
	var sky_light := OmniLight3D.new()
	sky_light.light_color = Color("8fa8ff")
	sky_light.light_energy = 0.9
	sky_light.omni_range = 4.5
	sky_light.position = Vector3(0, 0, 0.8)
	sky_root.add_child(sky_light)


## Lage eines Rasterpunkts im Fenster (Reihe 0 oben).
func _star_plane(cell: Vector2i) -> Vector2:
	return Vector2(
		(float(cell.x) - float(TOWER.SKY.x - 1) * 0.5) * STAR_STEP,
		(float(TOWER.SKY.y - 1) * 0.5 - float(cell.y)) * STAR_STEP
	)


## Messingfernrohr auf einem Holzdreibein; es zeigt aufs Himmelsfenster.
func _telescope() -> void:
	var root := Node3D.new()
	root.name = "Telescope"
	root.position = TELESCOPE_AT
	add_child(root)
	var walnut := ROOM.material("walnut")
	var top := Vector3(0, 1.12, 0)
	for i in range(3):
		var angle := TAU * float(i) / 3.0 + 0.5
		_bar(root, top, Vector3(cos(angle) * 0.42, 0.0, sin(angle) * 0.42), 0.025, walnut)
	var brass := _soft_brass()
	var head := _orb(root, top, 0.06, Color.WHITE)
	head.material_override = brass
	telescope_pivot = Node3D.new()
	telescope_pivot.name = "Pivot"
	telescope_pivot.position = top + Vector3(0, 0.05, 0)
	root.add_child(telescope_pivot)
	var tube: MeshInstance3D = kit.cylinder(telescope_pivot, Vector3(0, 0, -0.2), 0.065, 0.95, Color.WHITE, 0.085)
	tube.rotation_degrees.x = -90.0
	tube.material_override = brass
	for z in [-0.6, 0.05]:
		var band := TorusMesh.new()
		band.inner_radius = 0.07 if z > -0.3 else 0.082
		band.outer_radius = band.inner_radius + 0.022
		band.rings = 24
		band.ring_segments = 8
		var ring := _mesh(telescope_pivot, band, Vector3(0, 0, z), ROOM.material("walnut"))
		ring.rotation_degrees.x = 90.0
	var eyepiece: MeshInstance3D = kit.cylinder(telescope_pivot, Vector3(0, 0, 0.35), 0.03, 0.12, Color.WHITE)
	eyepiece.rotation_degrees.x = -90.0
	eyepiece.material_override = ROOM.material("iron")
	telescope_lens = Node3D.new()
	telescope_lens.position = Vector3(0, 0, -0.68)
	telescope_pivot.add_child(telescope_lens)
	var lens := _orb(telescope_lens, Vector3.ZERO, 0.075, Color.WHITE)
	lens.scale = Vector3(0.15, 0.15, 0.03)
	lens.material_override = _glow_material(CYAN, 0.9)
	telescope_pivot.look_at(SKY_CENTER + Vector3(0.6, 0.5, 0), Vector3.UP)
	_hotspot(root, Vector3(0, 0.8, 0), Vector3(0.8, 1.6, 0.8), {"kind": "fernrohr"})


## Die Planetenuhr aus Messing auf dem runden Sternentisch.
func _orrery() -> void:
	var table := _room_prop("table", ORRERY_AT, 0.0, 0.9)
	if table != null:
		var box := _local_aabb(table)
		orrery_top = (box.position.y + box.size.y) * 0.9
	orrery_root = Node3D.new()
	orrery_root.name = "Orrery"
	orrery_root.position = ORRERY_AT + Vector3(0, orrery_top, 0)
	add_child(orrery_root)
	var brass := _soft_brass()
	var foot: MeshInstance3D = kit.cylinder(orrery_root, Vector3(0, 0.03, 0), 0.52, 0.06, Color.WHITE)
	foot.material_override = ROOM.material("walnut")
	var rim := TorusMesh.new()
	rim.inner_radius = 0.5
	rim.outer_radius = 0.53
	rim.rings = 64
	rim.ring_segments = 8
	_mesh(orrery_root, rim, Vector3(0, 0.06, 0), brass)
	var column: MeshInstance3D = kit.cylinder(orrery_root, Vector3(0, 0.14, 0), 0.02, 0.16, Color.WHITE)
	column.material_override = brass
	var sun := _orb(orrery_root, Vector3(0, 0.25, 0), 0.075, Color.WHITE)
	sun.material_override = _glow_material(Color("ffc94d"), 1.6)
	var sun_light := OmniLight3D.new()
	sun_light.light_color = Color("ffd27a")
	sun_light.light_energy = 0.35
	sun_light.omni_range = 0.9
	sun_light.position = Vector3(0, 0.32, 0)
	orrery_root.add_child(sun_light)
	var tick_mesh := SphereMesh.new()
	tick_mesh.radius = 0.014
	tick_mesh.height = 0.028
	tick_mesh.radial_segments = 6
	tick_mesh.rings = 3
	for i in range(model.orbit_start.size()):
		var radius := _orbit_radius(i)
		var track := TorusMesh.new()
		track.inner_radius = radius - 0.008
		track.outer_radius = radius + 0.008
		track.rings = 48
		track.ring_segments = 6
		_mesh(orrery_root, track, Vector3(0, 0.22, 0), brass)
		for slot in range(TOWER.ORBIT_SLOTS):
			_mesh(orrery_root, tick_mesh, _orbit_point(i, float(slot)) + Vector3(0, 0.012, 0), brass)
		var planet := Node3D.new()
		planet.name = "Planet_%d" % i
		orrery_root.add_child(planet)
		var ball := _orb(planet, Vector3.ZERO, 0.055, Color.WHITE)
		ball.material_override = _glow_material(PLANET_COLORS[i], 0.3)
		planet_nodes.append(planet)
	_tick_orrery(0.0)
	_hotspot(orrery_root, Vector3(0, 0.2, 0), Vector3(1.1, 0.45, 1.1), {"kind": "planetenuhr"})


func _orbit_radius(i: int) -> float:
	return 0.2 + 0.11 * float(i)


## Punkt auf Bahn i: Platz 0 hinten (oben auf der Tafel), im Uhrzeigersinn.
func _orbit_point(i: int, slot: float) -> Vector3:
	var angle := slot * TAU / float(TOWER.ORBIT_SLOTS)
	var radius := _orbit_radius(i)
	return Vector3(sin(angle) * radius, 0.22, -cos(angle) * radius)


## Die Planeten zeigen Bild 0, 1, 2 nacheinander, dann wieder von vorn;
## gelöst laufen sie gleichmäßig weiter.
func _tick_orrery(t: float) -> void:
	var k := 0.0
	if model.is_solved("planeten"):
		k = 3.0 + t * 0.6
	else:
		var phase := fmod(t, 5.2)
		if phase < 1.2:
			k = 0.0
		elif phase < 1.8:
			k = smoothstep(1.2, 1.8, phase)
		elif phase < 3.0:
			k = 1.0
		elif phase < 3.6:
			k = 1.0 + smoothstep(3.0, 3.6, phase)
		else:
			k = 2.0
	for i in range(planet_nodes.size()):
		var slot := float(model.orbit_start[i]) + float(model.orbit_steps[i]) * k
		planet_nodes[i].position = _orbit_point(i, slot) + Vector3(0, 0.05, 0)


## Holzsockel mit drei Messingstäben und leuchtenden Ringen.
func _ring_tower() -> void:
	ring_root = Node3D.new()
	ring_root.name = "RingTower"
	ring_root.position = RINGS_AT
	add_child(ring_root)
	var plinth: MeshInstance3D = kit.box(ring_root, Vector3(0, 0.36, 0), Vector3(1.6, 0.72, 0.6), Color.WHITE)
	plinth.material_override = ROOM.material("walnut")
	var lid: MeshInstance3D = kit.box(ring_root, Vector3(0, 0.745, 0), Vector3(1.7, 0.05, 0.68), Color.WHITE)
	lid.material_override = ROOM.material("oak")
	var brass := _soft_brass()
	for peg in range(3):
		var x := float(peg - 1) * RING_PEG_STEP
		var rod: MeshInstance3D = kit.cylinder(ring_root, Vector3(x, RING_TOP + 0.25, 0), 0.022, 0.5, Color.WHITE)
		rod.material_override = brass
		var knob := _orb(ring_root, Vector3(x, RING_TOP + 0.5, 0), 0.03, Color.WHITE)
		knob.material_override = brass
		_hotspot(ring_root, Vector3(x, RING_TOP + 0.3, 0), Vector3(0.5, 0.75, 0.62), {"kind": "stab", "peg": peg})
	for spec in [[-1, "Start"], [1, "Ziel"]]:
		var word := Label3D.new()
		word.text = str(spec[1])
		word.font_size = 64
		word.pixel_size = 0.0022
		word.modulate = Color("f4e3b5")
		word.outline_size = 8
		word.outline_modulate = Color("2a1808")
		word.position = Vector3(float(spec[0]) * RING_PEG_STEP, 0.55, 0.305)
		ring_root.add_child(word)
	_hotspot(ring_root, Vector3(0, 0.36, 0), Vector3(1.6, 0.72, 0.62), {"kind": "ringturm"})
	var goal := _orb(ring_root, Vector3(RING_PEG_STEP, RING_TOP + 0.56, 0), 0.03, Color.WHITE)
	goal.material_override = _glow_material(GOLD, 1.6)
	for size in range(1, model.ring_count + 1):
		var torus := TorusMesh.new()
		torus.outer_radius = 0.07 + 0.04 * float(size)
		torus.inner_radius = torus.outer_radius - 0.042
		torus.rings = 40
		torus.ring_segments = 12
		var ring := Node3D.new()
		ring.name = "Ring_%d" % size
		ring_root.add_child(ring)
		var mat := _glow_material(RING_COLORS[size - 1], 0.35)
		mat.roughness = 0.3
		_mesh(ring, torus, Vector3.ZERO, mat)
		ring_nodes[size] = ring


func _ring_spot(size: int) -> Vector3:
	var peg: int = model.peg_of(size)
	var level: int = (model.pegs[peg] as Array).find(size)
	var spot := Vector3(float(peg - 1) * RING_PEG_STEP, RING_TOP + 0.03 + float(level) * RING_STEP, 0)
	if peg == model.lifted and size == model.top(peg):
		spot.y = RING_TOP + RING_LIFT
	return spot


## Stehender Globus auf einem Holzfuß; manchmal steckt darunter ein Kartenteil.
func _globe() -> void:
	var root := Node3D.new()
	root.name = "Globe"
	root.position = GLOBE_AT
	add_child(root)
	spot_nodes["globus"] = root
	var walnut := ROOM.material("walnut")
	var foot: MeshInstance3D = kit.cylinder(root, Vector3(0, 0.03, 0), 0.24, 0.06, Color.WHITE, 0.2)
	foot.material_override = walnut
	var column: MeshInstance3D = kit.cylinder(root, Vector3(0, 0.36, 0), 0.035, 0.62, Color.WHITE, 0.028)
	column.material_override = walnut
	var brass := _soft_brass()
	var tilt := Node3D.new()
	tilt.position = Vector3(0, 0.98, 0)
	tilt.rotation_degrees.z = 23.0
	root.add_child(tilt)
	var meridian := TorusMesh.new()
	meridian.inner_radius = 0.3
	meridian.outer_radius = 0.322
	meridian.rings = 40
	meridian.ring_segments = 8
	var ring := _mesh(tilt, meridian, Vector3.ZERO, brass)
	ring.rotation_degrees.x = 90.0
	globe_spin = Node3D.new()
	tilt.add_child(globe_spin)
	# Meer und Länder als Rauschmuster in der Globusfarbe des Spielzimmers.
	var noise := FastNoiseLite.new()
	noise.seed = 7
	noise.frequency = 0.014
	noise.fractal_octaves = 4
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.54, 0.58, 1.0])
	ramp.colors = PackedColorArray([Color("2f6fb5"), Color("3a7bbf"), Color("5aa25f"), Color("86b866")])
	var map := NoiseTexture2D.new()
	map.width = 256
	map.height = 128
	map.seamless = true
	map.noise = noise
	map.color_ramp = ramp
	var globe_material := StandardMaterial3D.new()
	globe_material.albedo_texture = map
	globe_material.roughness = 0.45
	var sphere := SphereMesh.new()
	sphere.radius = 0.28
	sphere.height = 0.56
	sphere.radial_segments = 40
	sphere.rings = 20
	_mesh(globe_spin, sphere, Vector3.ZERO, globe_material)
	_hotspot(root, Vector3(0, 0.65, 0), Vector3(0.75, 1.35, 0.75), {"kind": "versteck", "spot": "globus"})
	piece_nodes["globus"] = _paper(root, Vector3(0.24, 0.006, 0.12), Vector3(0.0, 35.0, 0.0), Vector3(0.18, 0.004, 0.13))


## Holzkiste aus Brettern mit Eckleisten und Klappdeckel.
func _crate() -> void:
	var root := Node3D.new()
	root.name = "Crate"
	root.position = CRATE_AT
	root.rotation_degrees.y = 18.0
	add_child(root)
	spot_nodes["kiste"] = root
	var oak := ROOM.material("oak")
	var walnut := ROOM.material("walnut")
	var body: MeshInstance3D = kit.box(root, Vector3(0, 0.25, 0), Vector3(0.84, 0.5, 0.56), Color.WHITE)
	body.material_override = oak
	var inside: MeshInstance3D = kit.box(root, Vector3(0, 0.502, 0), Vector3(0.74, 0.006, 0.46), Color("2a1a10"))
	inside.name = "Inside"
	# Brettfugen vorne und an den Seiten.
	for y in [0.17, 0.34]:
		var seam: MeshInstance3D = kit.box(root, Vector3(0, y, 0.282), Vector3(0.8, 0.012, 0.006), Color("3b2414"))
		seam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for x in [-0.422, 0.422]:
			var side: MeshInstance3D = kit.box(root, Vector3(x, y, 0), Vector3(0.006, 0.012, 0.52), Color("3b2414"))
			side.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for x in [-0.4, 0.4]:
		for z in [-0.26, 0.26]:
			var post: MeshInstance3D = kit.box(root, Vector3(x, 0.25, z), Vector3(0.07, 0.5, 0.07), Color.WHITE)
			post.material_override = walnut
	crate_lid = Node3D.new()
	crate_lid.name = "Lid"
	crate_lid.position = Vector3(0, 0.5, -0.29)
	root.add_child(crate_lid)
	var lid: MeshInstance3D = kit.box(crate_lid, Vector3(0, 0.03, 0.3), Vector3(0.9, 0.06, 0.62), Color.WHITE)
	lid.material_override = walnut
	for x in [-0.28, 0.28]:
		var batten: MeshInstance3D = kit.box(crate_lid, Vector3(x, 0.075, 0.3), Vector3(0.08, 0.03, 0.6), Color.WHITE)
		batten.material_override = oak
	var latch: MeshInstance3D = kit.box(crate_lid, Vector3(0, -0.03, 0.615), Vector3(0.1, 0.1, 0.02), Color.WHITE)
	latch.material_override = _soft_brass()
	_hotspot(root, Vector3(0, 0.3, 0), Vector3(1.0, 0.7, 0.72), {"kind": "versteck", "spot": "kiste"})
	piece_nodes["kiste"] = _paper(root, Vector3(-0.17, 0.47, 0.29), Vector3(0.0, 0.0, 12.0), Vector3(0.16, 0.1, 0.004))


## Das Bücherregal an der linken Wand; zwischen den Büchern kann ein Teil stecken.
func _shelf_spot() -> void:
	var shelf := _room_prop("shelf", SHELF_AT, 90.0)
	var root := Node3D.new()
	root.name = "ShelfSpot"
	root.position = SHELF_AT
	add_child(root)
	spot_nodes["regal"] = shelf if shelf != null else root
	var box := AABB(Vector3(-0.6, 0, -0.2), Vector3(1.2, 1.8, 0.4))
	if shelf != null:
		box = _local_aabb(shelf)
	# Um 90 Grad gedreht: lokales (x, y, z) liegt im Raum bei (z, y, -x),
	# die Vorderseite (lokal +z) zeigt in den Raum (+x).
	var center := box.get_center()
	var middle := Vector3(center.z, center.y, -center.x)
	var size := Vector3(box.size.z, box.size.y, box.size.x)
	_hotspot(root, middle, size + Vector3(0.1, 0.0, 0.0), {"kind": "versteck", "spot": "regal"})
	var front := middle.x + size.x * 0.5
	piece_nodes["regal"] = _paper(root, Vector3(front - 0.02, middle.y + 0.12, middle.z + 0.12), Vector3(0.0, 0.0, -8.0), Vector3(0.14, 0.16, 0.004))


## Ein Stück der Sternkarte: Papier mit zwei goldenen Punkten.
func _paper(parent: Node3D, at: Vector3, angles: Vector3, size: Vector3) -> Node3D:
	var piece := Node3D.new()
	piece.name = "CardPiece"
	piece.position = at
	piece.rotation_degrees = angles
	parent.add_child(piece)
	var sheet: MeshInstance3D = kit.box(piece, Vector3.ZERO, size, PAPER)
	sheet.material_override = _glow_material(PAPER, 0.25)
	var thin := 0 if size.x <= size.y and size.x <= size.z else (1 if size.y <= size.z else 2)
	var offset := Vector3.ZERO
	offset[thin] = size[thin] * 0.5 + 0.002
	for k in [-1.0, 1.0]:
		var spot := offset
		var along := 2 if thin == 0 else 0
		spot[along] = k * size[along] * 0.2
		var dot := _orb(piece, spot, 0.012, Color.WHITE)
		dot.material_override = _glow_material(GOLD, 1.2)
	return piece


# ------------------------------------------------------------- Tafeln ---


func _himmel_panel() -> void:
	_panel_title("Das Himmelsfenster")
	if model.is_solved("sternbild"):
		_panel_text("Das Sternbild %s leuchtet am Himmel. Das erste Schloss ist offen!" % model.shape_name)
		panel_box.add_child(_star_card())
		return
	if not model.card_complete():
		_panel_text("So viele Sterne! Welches Sternbild suchen wir? Die Sternkarte ist zerrissen. Ihre Teile sind hier in der Sternwarte versteckt.")
		panel_box.add_child(_star_card())
		sky_status_label = _panel_text("")
		_update_sky_status()
		return
	_panel_text("Tipp am Himmel genau die %d Sterne an, die wie auf der Karte aussehen: gleicher Abstand, gleiche Richtung." % model.shape.size())
	panel_box.add_child(_star_card())
	sky_status_label = _panel_text("")
	_update_sky_status()
	var clear := KIT.button("Auswahl löschen", clear_stars, 220)
	clear.custom_minimum_size.y = 52
	panel_box.add_child(clear)


func _star_card() -> Control:
	var card := StarCard.new()
	card.setup(model.shape, TOWER.SHAPE_LINES.get(model.shape_name, []), model.pieces_needed.size(),
		model.pieces_found.size(), model.shape_name if model.card_complete() else "")
	card.custom_minimum_size = Vector2(minf(panel_inner_width, 320.0), 150)
	return card


func _update_sky_status() -> void:
	if sky_status_label == null or not is_instance_valid(sky_status_label):
		return
	if not model.card_complete():
		sky_status_label.text = "Kartenteile gefunden: %d von %d" % [model.pieces_found.size(), model.pieces_needed.size()]
	else:
		sky_status_label.text = "Angetippt: %d von %d Sternen" % [model.selected.size(), model.shape.size()]


func _planeten_panel() -> void:
	_panel_title("Die Planetenuhr")
	var solved: bool = model.is_solved("planeten")
	if solved:
		_panel_text("Die Planetenuhr tickt wieder. Das zweite Schloss ist offen!")
	else:
		_panel_text("Jedes Bild zeigt die Planeten ein bisschen später. Wie sieht das nächste Bild aus?")
	var count: int = model.orbit_start.size()
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 6)
	var cell := clampf(floorf((panel_inner_width - 18.0) / 4.0) - 2.0, 64.0, 104.0)
	for k in range(4):
		var picture := OrbitPicture.new()
		var places: Array = model.orbit_frame(k) if k < 3 or solved else []
		picture.setup(places, count, k == 3)
		picture.custom_minimum_size = Vector2(cell, cell)
		row.add_child(picture)
	panel_box.add_child(row)
	if solved:
		return
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	var centered := CenterContainer.new()
	centered.add_child(grid)
	panel_box.add_child(centered)
	var size := clampf(floorf((panel_inner_width - 10.0) / 2.0), 120.0, 170.0)
	for i in range(model.orbit_options.size()):
		var button := Button.new()
		button.custom_minimum_size = Vector2(size, minf(size * 0.72, 112.0))
		button.add_theme_stylebox_override("normal", KIT.tinted_panel(Color(0.08, 0.1, 0.22, 0.95), Color("a46ef0"), 12))
		button.add_theme_stylebox_override("hover", KIT.tinted_panel(Color(0.12, 0.15, 0.3, 0.95), GOLD, 12))
		button.add_theme_stylebox_override("pressed", KIT.tinted_panel(Color(0.16, 0.18, 0.34, 0.95), GOLD, 12))
		var picture := OrbitPicture.new()
		picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		picture.offset_left = 8
		picture.offset_right = -8
		picture.offset_top = 6
		picture.offset_bottom = -6
		picture.setup(model.orbit_options[i], count, false)
		picture.framed = false
		button.add_child(picture)
		var index := i
		button.pressed.connect(func(): choose_orbit(index))
		grid.add_child(button)
		option_buttons.append(button)


func _ringe_panel() -> void:
	_panel_title("Die Sternenringe")
	if model.is_solved("ringe"):
		_panel_text("Alle Ringe stehen auf dem rechten Stab. Das dritte Schloss ist offen!")
		return
	_panel_text("Bring alle Ringe vom linken auf den rechten Stab. Immer nur einen Ring tragen und nie einen großen Ring auf einen kleineren legen.")
	ring_status_label = _panel_text("")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	panel_box.add_child(row)
	var width := clampf(floorf((panel_inner_width - 16.0) / 3.0), 96.0, 170.0)
	for peg in range(3):
		var button := KIT.button(["Links", "Mitte", "Rechts"][peg], func(): tap_peg(peg), width, Color("a46ef0"))
		button.custom_minimum_size.y = 60
		row.add_child(button)
		peg_buttons.append(button)
	var again := KIT.button("Von vorne aufbauen", restart_rings, 240)
	again.custom_minimum_size.y = 52
	panel_box.add_child(again)
	_update_ring_status()


func _update_ring_status() -> void:
	if ring_status_label == null or not is_instance_valid(ring_status_label):
		return
	var text := "Züge: %d\n" % model.moves
	if model.lifted >= 0:
		text += "Der %s Ring schwebt. Auf welchen Stab soll er?" % RING_NAMES[model.top(model.lifted) - 1]
	else:
		text += "Tipp auf einen Stab: Sein oberster Ring schwebt hoch."
	ring_status_label.text = text


func _finale_panel() -> void:
	_panel_title("Baby-Lumo ist frei!")
	_panel_text("Alle Schlösser sind offen und die Zauberblase ist geplatzt. Danke, dass du so gut geholfen hast!")
	var again := KIT.button("Neues Abenteuer", new_adventure, 260, GOLD)
	again.custom_minimum_size.y = 60
	panel_box.add_child(again)
	var home := KIT.button("Zurück zu den Spielen", _leave, 260)
	home.custom_minimum_size.y = 52
	panel_box.add_child(home)


# ------------------------------------------------------------- Rätsel ---


## Ein Versteck durchsuchen (Globus, Kiste, Regal). true = neues Kartenteil.
func search_spot(spot: String) -> bool:
	if not spot_nodes.has(spot):
		return false
	_spot_effect(spot)
	var found: bool = model.search(spot)
	if found:
		AudioManager.play_sfx("card_flip")
		_fly_piece(spot)
		_save()
		if model.card_complete():
			_baby_play("agree")
			_say("Die Sternkarte ist ganz! Sie zeigt das Sternbild %s. Komm, wir suchen es am Himmelsfenster!" % model.shape_name, 8.0)
		else:
			var left: int = model.pieces_needed.size() - model.pieces_found.size()
			_baby_play("cheer")
			_say("Ein Stück der Sternkarte! Noch %d Teil%s, dann ist sie ganz." % [left, "" if left == 1 else "e"], 6.0)
	elif model.pieces_found.has(spot):
		_say("Hier haben wir das Kartenteil schon gefunden.", 4.0)
	else:
		AudioManager.play_sfx("ui_click")
		_say(["Hier ist kein Kartenteil. Schau woanders nach!", "Leer! Vielleicht ist es woanders.",
			"Nichts. Aber irgendwo in der Sternwarte ist noch eins."][randi() % 3], 4.0)
	if station == "himmel":
		_build_panel("himmel")
	return found


## Einen Stern am Himmelsfenster antippen.
func tap_star(cell: Vector2i) -> String:
	if model.is_solved("sternbild"):
		return ""
	var result: String = model.tap_star(cell)
	match result:
		"karte":
			_baby_play("think")
			_say("Welches Sternbild suchen wir? Erst brauchen wir die ganze Sternkarte. Ihre Teile sind hier im Raum versteckt.", 7.0)
		"":
			AudioManager.play_sfx("count_tick")
		"falsch":
			AudioManager.play_sfx("answer_wrong")
			_baby_play("think")
			_shake(sky_root)
			_say("Das sind %d Sterne, aber nicht das Sternbild von der Karte. Schau genau: gleicher Abstand, gleiche Richtung." % model.shape.size(), 7.0)
		"richtig":
			AudioManager.play_sfx("puzzle_snap")
			_lock_opened("Das Sternbild %s leuchtet! Das erste Schloss ist offen." % model.shape_name)
	_refresh_sky()
	_save()
	if station == "himmel":
		if result == "richtig":
			_build_panel("himmel")
		else:
			_update_sky_status()
	return result


func clear_stars() -> void:
	if model.is_solved("sternbild"):
		return
	model.selected.clear()
	AudioManager.play_sfx("ui_click")
	_refresh_sky()
	_save()
	_update_sky_status()


func choose_orbit(option: int) -> bool:
	if model.is_solved("planeten"):
		return false
	if not model.choose_orbit(option):
		AudioManager.play_sfx("answer_wrong")
		_baby_play("think")
		if option >= 0 and option < option_buttons.size():
			_shake(option_buttons[option])
		_say("Hmm, das passt nicht. Schau dir jeden Planeten einzeln an: Wie viele Plätze springt er von Bild zu Bild?", 7.0)
		return false
	AudioManager.play_sfx("puzzle_snap")
	_lock_opened("Genau! Die Planetenuhr tickt wieder. Das zweite Schloss ist offen.")
	if station == "planeten":
		_build_panel("planeten")
	return true


## Antippen eines Stabs: Ring hochnehmen, ablegen oder umsetzen.
func tap_peg(peg: int) -> bool:
	if model.is_solved("ringe") or peg < 0 or peg > 2:
		return false
	var done := false
	if model.lifted < 0:
		if (model.pegs[peg] as Array).is_empty():
			_say("Auf diesem Stab ist gerade kein Ring.", 4.0)
		else:
			model.lifted = peg
			AudioManager.play_sfx("ui_click")
			_animate_ring(model.top(peg), [_ring_spot(model.top(peg))])
			done = true
	elif model.lifted == peg:
		var size: int = model.top(peg)
		model.lifted = -1
		AudioManager.play_sfx("ui_click")
		_animate_ring(size, [_ring_spot(size)])
		done = true
	else:
		var from: int = model.lifted
		var size: int = model.top(from)
		if model.move_ring(from, peg):
			model.lifted = -1
			AudioManager.play_sfx("build_place")
			var above := Vector3(float(peg - 1) * RING_PEG_STEP, RING_TOP + RING_LIFT, 0)
			_animate_ring(size, [above, _ring_spot(size)])
			done = true
			_save()
			if model.is_solved("ringe"):
				_lock_opened("Alle Ringe stehen rechts! Das dritte Schloss ist offen.")
				if station == "ringe":
					_build_panel("ringe")
				return true
		else:
			AudioManager.play_sfx("answer_wrong")
			_baby_play("think")
			if ring_nodes.has(size):
				_shake(ring_nodes[size])
			_say("Halt! Ein großer Ring darf nie auf einem kleineren liegen. Probier einen anderen Stab.", 6.0)
	_update_ring_status()
	return done


func restart_rings() -> void:
	model.reset_rings()
	AudioManager.play_sfx("ui_click")
	_refresh_rings()
	_save()
	_update_ring_status()


## Neues Abenteuer: alle drei Räume dieses Kindes beginnen von vorn.
func new_adventure() -> void:
	reset_saves()
	AudioManager.play_sfx("whoosh")
	if SceneRouter.SCENES.has("escape"):
		SceneRouter.goto("escape")


func reset_saves() -> int:
	var removed := 0
	for prefix in SAVE_PREFIXES:
		var path := "user://" + str(prefix) + child_key + ".json"
		if FileAccess.file_exists(path) and DirAccess.remove_absolute(ProjectSettings.globalize_path(path)) == OK:
			removed += 1
	return removed


# ------------------------------------------------------------- Anzeige ---


func _refresh_sky() -> void:
	var solved: bool = model.is_solved("sternbild")
	for cell in star_glows:
		var lit: bool = model.selected.has(cell) or (solved and model.target_stars.has(cell))
		var glow: MeshInstance3D = star_glows[cell]
		glow.material_override = star_gold if lit else star_white
		(star_nodes[cell] as Node3D).scale = Vector3.ONE * (1.4 if lit else 1.0)
	if line_root != null:
		line_root.visible = solved


func _refresh_pieces() -> void:
	for spot in piece_nodes:
		var node: Node3D = piece_nodes[spot]
		node.visible = model.pieces_needed.has(spot) and not model.pieces_found.has(spot)
	if crate_lid != null:
		crate_lid.rotation_degrees.x = -100.0 if model.pieces_found.has("kiste") else 0.0


func _refresh_rings() -> void:
	for size in ring_nodes:
		var ring: Node3D = ring_nodes[size]
		ring.position = _ring_spot(size)


func _animate_ring(size: int, path: Array) -> void:
	if not ring_nodes.has(size):
		return
	var ring: Node3D = ring_nodes[size]
	var tween := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	for point in path:
		tween.tween_property(ring, "position", point, 0.22)
	tween.tween_callback(_refresh_rings)


func _spot_effect(spot: String) -> void:
	match spot:
		"globus":
			if globe_spin != null:
				var spin := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
				spin.tween_property(globe_spin, "rotation:y", globe_spin.rotation.y + TAU, 1.2)
		"kiste":
			if crate_lid != null and not model.pieces_found.has("kiste"):
				var lid := create_tween()
				lid.tween_property(crate_lid, "rotation_degrees:x", -100.0, 0.45).set_trans(Tween.TRANS_BACK)
				if not model.pieces_needed.has("kiste"):
					lid.tween_interval(1.2)
					lid.tween_property(crate_lid, "rotation_degrees:x", 0.0, 0.4)
		"regal":
			_shake(spot_nodes.get("regal"))


## Das gefundene Kartenteil schwebt hoch und verschwindet.
func _fly_piece(spot: String) -> void:
	if not piece_nodes.has(spot):
		return
	var node: Node3D = piece_nodes[spot]
	var tween := create_tween().set_parallel()
	tween.tween_property(node, "position:y", node.position.y + 0.6, 0.8).set_trans(Tween.TRANS_SINE)
	tween.tween_property(node, "scale", Vector3.ONE * 1.6, 0.5)
	tween.chain().tween_property(node, "scale", Vector3.ONE * 0.01, 0.3)
	tween.chain().tween_callback(_refresh_pieces)


# ------------------------------------------------------------- Finale ---


func _room_finished() -> void:
	AudioManager.play_sfx("celebrate")
	GameSoundscape.stinger("celebrate")
	_refresh_locks()
	_refresh_sky()
	_place_camera("raum")
	back_button.visible = false
	panel_host.visible = false
	_say(_finished_text(), 6.0)
	_free_baby(true)


## Das Fernrohr schickt Sternenlicht in die Blase, sie platzt, Baby-Lumo
## landet auf dem Boden. Ohne Animation beim Wiederladen eines fertigen Spiels.
func _free_baby(animate: bool) -> void:
	if freed or cage_root == null:
		return
	freed = true
	var center := cage_root.global_position + Vector3(0, 0.62, 0)
	if not animate:
		_pop_bubble(false)
		_land_baby(false)
		if telescope_pivot != null:
			telescope_pivot.look_at(center, Vector3.UP)
		return
	paused = true
	var window_target := SKY_CENTER + Vector3(0.6, 0.5, 0)
	var tween := create_tween()
	if telescope_pivot != null:
		tween.tween_method(
			func(k: float): telescope_pivot.look_at(window_target.lerp(cage_root.global_position + Vector3(0, 0.62, 0), k), Vector3.UP),
			0.0, 1.0, 1.1
		).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tween.tween_callback(_show_beam)
	tween.tween_interval(0.9)
	var shell := cage_root.get_node_or_null("MagicBubble") as Node3D
	if shell != null:
		tween.tween_property(shell, "scale", Vector3.ONE * 1.25, 0.6).set_trans(Tween.TRANS_SINE)
	tween.tween_callback(_pop_bubble)
	tween.tween_interval(0.25)
	tween.tween_callback(func(): _land_baby(true))


func _show_beam() -> void:
	if telescope_lens == null:
		return
	AudioManager.play_sfx("treasure_found")
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.75, 0.95, 1.0, 0.7)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	beam = _bar(self, telescope_lens.global_position, cage_root.global_position + Vector3(0, 0.62, 0), 0.03, mat)
	beam.name = "StarBeam"
	beam.material_override = mat
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _pop_bubble(sparks: bool = true) -> void:
	if sparks:
		AudioManager.play_sfx("puzzle_snap")
	if beam != null:
		beam.visible = false
	for part in ["MagicBubble", "MagicRing", "Sparks"]:
		var node := cage_root.get_node_or_null(part) as Node3D
		if node != null:
			node.visible = false
	if not sparks:
		return
	# Funkenregen aus der geplatzten Blase.
	var center := cage_root.global_position + Vector3(0, 0.62, 0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	for i in range(28):
		var color: Color = [GOLD, CYAN, Color("ffffff"), Color("ff9fd0")][i % 4]
		var spark := _orb(self, center, 0.03, Color.WHITE)
		spark.material_override = _glow_material(color, 2.2)
		var direction := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.3, 1.0), rng.randf_range(-1, 1)).normalized()
		var tween := create_tween().set_parallel()
		tween.tween_property(spark, "position", center + direction * rng.randf_range(0.7, 1.3), 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.tween_property(spark, "scale", Vector3.ONE * 0.001, 0.9).set_delay(0.3)
		tween.chain().tween_callback(spark.queue_free)


func _land_baby(animate: bool) -> void:
	if cage_float != null:
		cage_float.kill()
	if baby != null:
		baby.position.y = 0.0
	if not animate:
		cage_root.position.y = 0.0
		if baby_player != null and baby_player.has_animation("Happy_Sway_Standing"):
			baby_player.play("Happy_Sway_Standing")
		return
	var tween := create_tween()
	tween.tween_property(cage_root, "position:y", 0.0, 0.9).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	tween.tween_callback(func():
		paused = false
		_baby_play("cheer")
		AudioManager.play_sfx("celebrate")
		_say("Ich bin frei! Danke, dass du mir durch alle Räume geholfen hast!", 9.0)
	)
	tween.tween_interval(2.4)
	tween.tween_callback(func(): open_station("finale"))


# ------------------------------------------------------------ Bausteine ---


## Die Sternkarte: in Streifen zerrissen, gefundene Streifen zeigen ihre Sterne.
class StarCard extends Control:
	var points: Array = []
	var lines: Array = []
	var strips := 2
	var found := 0
	var title := ""

	func setup(new_points: Array, new_lines: Array, strip_count: int, found_count: int, new_title: String) -> void:
		points = new_points
		lines = new_lines
		strips = maxi(1, strip_count)
		found = found_count
		title = new_title
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		queue_redraw()

	func _strip_of(point: Vector2i, width: int) -> int:
		return clampi(int(floor((float(point.x) + 0.5) / float(width) * float(strips))), 0, strips - 1)

	func _draw() -> void:
		var width := 1
		var height := 1
		for p in points:
			width = maxi(width, p.x + 1)
			height = maxi(height, p.y + 1)
		var rect := Rect2(Vector2.ZERO, size)
		var strip_width := size.x / float(strips)
		for s in range(strips):
			var part := Rect2(Vector2(strip_width * s + 2.0, 0), Vector2(strip_width - 4.0, size.y - 22.0))
			if s < found:
				draw_rect(part, Color("fdf2d8"))
			else:
				draw_rect(part, Color(0.2, 0.18, 0.32, 0.9))
				draw_rect(part, Color("6c6488"), false, 2.0)
				draw_string(get_theme_default_font(), part.position + Vector2(0, part.size.y * 0.5 + 12),
					"?", HORIZONTAL_ALIGNMENT_CENTER, part.size.x, 34, Color("b9b0d8"))
		var area := Rect2(Vector2(18, 16), Vector2(size.x - 36, size.y - 22 - 32))
		var step := minf(area.size.x / float(maxi(width - 1, 1)), area.size.y / float(maxi(height - 1, 1)))
		var origin := area.position + (area.size - Vector2(float(width - 1), float(height - 1)) * step) * 0.5
		var ink := Color("24305e")
		for line in lines:
			var a: Vector2i = points[int(line[0])]
			var b: Vector2i = points[int(line[1])]
			if _strip_of(a, width) < found and _strip_of(b, width) < found:
				draw_line(origin + Vector2(a) * step, origin + Vector2(b) * step, Color(0.14, 0.19, 0.37, 0.6), 3.0, true)
		for p in points:
			if _strip_of(p, width) < found:
				var at := origin + Vector2(p) * step
				draw_circle(at, 9.0, Color("f2c25a"))
				draw_circle(at, 6.0, ink)
		var caption := "Sternkarte" if title.is_empty() else "Sternbild: " + title
		draw_string(get_theme_default_font(), Vector2(0, size.y - 4), caption, HORIZONTAL_ALIGNMENT_CENTER,
			rect.size.x, 17, Color("f4f1ea"))


## Ein Bild der Planetenuhr: Sonne in der Mitte, Bahnen mit acht Plätzen.
class OrbitPicture extends Control:
	var places: Array = []
	var count := 2
	var question := false
	var framed := true

	func setup(new_places: Array, orbit_count: int, is_question: bool) -> void:
		places = new_places
		count = orbit_count
		question = is_question
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		queue_redraw()

	func _draw() -> void:
		var side := minf(size.x, size.y)
		var center := size * 0.5
		if framed:
			draw_rect(Rect2(Vector2.ZERO, size), Color(0.08, 0.1, 0.22, 0.95))
			draw_rect(Rect2(Vector2.ZERO, size), Color("f2c25a") if question else Color("7aebff"), false, 2.0)
		if places.is_empty():
			draw_string(get_theme_default_font(), Vector2(0, center.y + 14), "?", HORIZONTAL_ALIGNMENT_CENTER,
				size.x, 40, Color("f2c25a"))
			return
		var half := side * 0.5 - 5.0
		draw_circle(center, half * 0.14, Color("ffc94d"))
		var colors := [Color("e5484d"), Color("4c8dff"), Color("4cc38a")]
		for i in range(count):
			var radius := half * (0.34 + 0.27 * float(i)) if count == 3 else half * (0.42 + 0.4 * float(i))
			draw_arc(center, radius, 0.0, TAU, 40, Color(0.75, 0.66, 0.42, 0.8), 1.5, true)
			for slot in range(8):
				var angle := -PI * 0.5 + float(slot) * TAU / 8.0
				draw_circle(center + Vector2(cos(angle), sin(angle)) * radius, 1.8, Color(0.75, 0.66, 0.42))
			var place_angle := -PI * 0.5 + float(places[i]) * TAU / 8.0
			draw_circle(center + Vector2(cos(place_angle), sin(place_angle)) * radius, maxf(4.0, half * 0.12), colors[i])
