extends Node3D
## Lumos Escape Room – Raum 1: die Zauberbibliothek.
##
## Baby-Lumo sitzt im schwebenden Zauberkäfig. Die Tür der Bibliothek hat drei
## Schlösser: die Code-Truhe (Raum-Rätsel), den Zauberrahmen (IQ-Rätsel) und den
## Lichtstrahl (Logik zum Bauen). Das Kind tippt Dinge im Raum an, die Kamera
## fliegt hin, dort wird gerätselt. Baby-Lumo hilft in drei Hinweisstufen.
##
## Keine Sterne, kein Lernfortschritt, keine Zeitnot, kein Verlieren: nur der
## eigene Spielstand (user://lumo_escape_<Kind>.json).

const STATE = preload("res://scripts/creative/escape/escape_state.gd")
const TOKENS = preload("res://scripts/creative/escape/escape_tokens.gd")
const KIT = preload("res://scripts/creative/creative_kit.gd")
## Möbel, Holz und Wände aus Lumos Spielzimmer (Karten, Memory, Vier gewinnt):
## dieselbe Bauweise und dieselben Materialien, damit der Stil gleich bleibt.
const ROOM = preload("res://scripts/games/table_room/table_room_kit.gd")
const RUNTIME = preload("res://scripts/creative/creative_runtime.gd")
const ASSET_DIR := "res://assets/creative/escape/"
const BABY_PATH := "res://assets/creative/escape/baby_lumo_escape.glb"
## Vorhandene Projektmodelle: Laterne der Kreativwelten und Kristall aus Lumo Lauf.
const LANTERN_PATH := "res://assets/creative/models/lumo_lantern.glb"
const CRYSTAL_PATH := "res://assets/games/run/jungle/models/crystal_a.glb"
const CELL := 0.62
## Höhe des Schlossblechs der Meshy-Truhe, als Anteil der Truhenhöhe.
const CHEST_LOCK_HEIGHT := 0.4
const GOLD := Color("f2c25a")
const CYAN := Color("7aebff")
## Baby-Lumos Bewegungen: nur geprüfte Meshy-Clips. Clips mit beiden Armen hoch
## verziehen den Pulli-Ärmel und werden nicht verwendet.
const BABY_IDLE := "Idle"
const BABY_LOOPS := ["Idle", "Happy_Sway_Standing"]
const BABY_REACTIONS := {
	"cheer": "Motivational_Cheer",
	"agree": "Agree_Gesture",
	"talk": "Talk_with_Hands_Open",
	"think": "Confused_Scratch",
	"wave": "Talk_with_Right_Hand_Open",
}

## Kamera-Stationen: Position und Blickpunkt.
const STATIONS := {
	"raum": [Vector3(0.0, 2.55, 6.3), Vector3(0.0, 1.05, -0.4)],
	"regal": [Vector3(-1.35, 1.55, 0.45), Vector3(-3.9, 1.35, -1.5)],
	"fahne": [Vector3(-0.35, 2.05, 0.1), Vector3(-0.35, 2.4, -2.95)],
	"truhe": [Vector3(1.9, 1.35, 2.35), Vector3(2.75, 0.4, 0.75)],
	"rahmen": [Vector3(1.6, 1.6, -0.3), Vector3(3.95, 1.6, -0.3)],
	"licht": [Vector3(0.0, 3.55, 1.85), Vector3(0.0, 0.0, -0.95)],
}

var model = STATE.new()
var kit = KIT.new()
var previous: Dictionary
var save_path: String
var station := "raum"
var camera: Camera3D
var camera_tween: Tween
var safe_ui: Control
var top_title: Label
var lock_icons: Array[Control] = []
var panel_host: PanelContainer
var panel_box: VBoxContainer
var bubble: PanelContainer
var bubble_text: Label
var bubble_clock: float = 0.0
var back_button: Button
var hint_button: Button
var toast_clock: float = 0.0
var baby: Node3D
var baby_player: AnimationPlayer
var cage_root: Node3D
var hotspots: Dictionary = {}  # StaticBody3D -> {"kind", ...}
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
var door_root: Node3D
var door_glow: MeshInstance3D
var chest_digits_3d: Array[Label3D] = []
var door_gems: Array[MeshInstance3D] = []
var dial_labels: Array[Label] = []
var panel_inner_width := 400.0
var option_buttons: Array[Button] = []
var open_book := -1
var paused := false
var celebrated := false


func _ready() -> void:
	previous = RUNTIME.enter(self, true)
	SceneRouter.current_scene_id = "escape"
	var child := (
		str(SceneRouter.launch_options.get("childKey", "standalone"))
		. validate_filename()
		. substr(0, 80)
	)
	save_path = "user://lumo_escape_" + child + ".json"
	if not _load():
		var grade := int(SceneRouter.launch_options.get("grade", 1))
		model.setup(int(Time.get_unix_time_from_system()) % 1000003, STATE.level_for_grade(grade))
		_save()
	_environment()
	_room_shell()
	_cage_and_baby()
	_shelf_and_books()
	_banner()
	_chest()
	_frame()
	_light_grid()
	_door()
	_camera()
	_ui()
	get_viewport().size_changed.connect(_layout)
	RUNTIME.watch_safe_area(self, _layout)
	_layout()
	_refresh_all()
	_say(_welcome_text(), 7.0)
	_baby_play("wave")


func _exit_tree() -> void:
	RUNTIME.unwatch_safe_area(self)
	if get_viewport().size_changed.is_connected(_layout):
		get_viewport().size_changed.disconnect(_layout)
	RUNTIME.restore(self, previous)


func _welcome_text() -> String:
	if model.cage_open():
		return "Die Tür ist offen! Danke, dass du mir geholfen hast."
	if model.locks_open() > 0:
		return "Schön, dass du wieder da bist! Noch %d Schloss%s, dann ist die Tür offen." % [
			3 - model.locks_open(), "" if 3 - model.locks_open() == 1 else "er"
		]
	return "Hilfe! Ich stecke im Zauberkäfig. Die Tür hat drei Schlösser. Tipp im Raum alles an, was leuchtet!"


# ------------------------------------------------------------- Aufbau ---


func _environment() -> void:
	var world := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("0d1630")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("ffd9b0")
	env.ambient_light_energy = 0.5
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.05
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 1.0
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.08
	world.environment = env
	add_child(world)
	# Mondlicht durchs Fenster und warmes Kerzenlicht von vorne.
	var moon := DirectionalLight3D.new()
	moon.name = "Moon"
	moon.rotation_degrees = Vector3(-42, -38, 0)
	moon.light_color = Color("bcd2ff")
	moon.light_energy = 0.55
	moon.shadow_enabled = true
	add_child(moon)
	var warm := DirectionalLight3D.new()
	warm.name = "Warm"
	warm.rotation_degrees = Vector3(-30, 160, 0)
	warm.light_color = Color("ffc48a")
	warm.light_energy = 0.75
	add_child(warm)
	var fill := OmniLight3D.new()
	fill.position = Vector3(0, 2.6, 2.4)
	fill.light_color = Color("ffd2a0")
	fill.light_energy = 0.7
	fill.omni_range = 7.0
	add_child(fill)


func _prop(file: String, at: Vector3, yaw: float = 0.0, parent: Node3D = self) -> Node3D:
	var path := ASSET_DIR + file + ".glb"
	if not ResourceLoader.exists(path):
		return null
	var scene := load(path) as PackedScene
	if scene == null:
		return null
	var node := scene.instantiate() as Node3D
	node.position = at
	node.rotation_degrees.y = yaw
	parent.add_child(node)
	return node


func _room_shell() -> void:
	# Dielenboden wie im Spielzimmer (eigene Kopie, damit die Kachelung dort gleich bleibt).
	var ground := MeshInstance3D.new()
	ground.name = "Floor"
	var plane := PlaneMesh.new()
	plane.size = Vector2(9.0, 7.2)
	ground.mesh = plane
	var floor_material := (ROOM.material("floor") as StandardMaterial3D).duplicate() as StandardMaterial3D
	floor_material.uv1_scale = Vector3(3.0, 2.4, 1.0)
	ground.material_override = floor_material
	add_child(ground)
	# Dieselbe Bretterwand wie im Spielzimmer, etwas dunkler: Bibliothek am Abend.
	var wall := (ROOM.material("wall") as StandardMaterial3D).duplicate() as StandardMaterial3D
	wall.albedo_color = Color(0.74, 0.64, 0.66)
	var walnut := ROOM.material("walnut")
	var oak := ROOM.material("oak")
	for spec in [
		[Vector3(0, 2.1, -3.1), Vector3(9.2, 4.2, 0.2)],
		[Vector3(-4.5, 2.1, 0), Vector3(0.2, 4.2, 7.2)],
		[Vector3(4.5, 2.1, 0), Vector3(0.2, 4.2, 7.2)],
	]:
		var panel: MeshInstance3D = kit.box(self, spec[0], spec[1], Color.WHITE)
		panel.material_override = wall
		# Sockelleiste und Deckenbalken.
		var skirting: MeshInstance3D = kit.box(self, Vector3(spec[0].x, 0.07, spec[0].z),
			Vector3(spec[1].x + 0.06, 0.14, spec[1].z + 0.06), Color.WHITE)
		skirting.material_override = walnut
		var beam: MeshInstance3D = kit.box(self, Vector3(spec[0].x, 4.08, spec[0].z),
			Vector3(spec[1].x + 0.1, 0.24, spec[1].z + 0.12), Color.WHITE)
		beam.material_override = oak
	var ceiling: MeshInstance3D = kit.box(self, Vector3(0, 4.25, 0), Vector3(9.2, 0.1, 7.4), Color.WHITE)
	var ceiling_material := (wall as StandardMaterial3D).duplicate() as StandardMaterial3D
	ceiling_material.albedo_color = Color(0.55, 0.45, 0.42)
	ceiling.material_override = ceiling_material
	ceiling.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for z in [-1.9, 0.1, 2.1]:
		var rafter: MeshInstance3D = kit.box(self, Vector3(0, 4.1, z), Vector3(9.0, 0.2, 0.18), Color.WHITE)
		rafter.material_override = walnut
		rafter.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Geflochtener Teppich unter dem Lichtfeld.
	var rug := MeshInstance3D.new()
	rug.name = "Rug"
	var quad := QuadMesh.new()
	quad.size = Vector2(4.4, 4.4)
	quad.orientation = PlaneMesh.FACE_Y
	rug.mesh = quad
	rug.material_override = ROOM.material("rug")
	rug.position = Vector3(0, 0.006, -0.85)
	rug.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(rug)
	_furniture()


## Spielzimmer-Möbel: Regale voller Bücher, Bogenfenster, Uhr, Pflanzen, Lampen.
func _room_prop(name: String, at: Vector3, yaw: float, size: float = 1.0) -> Node3D:
	var node := ROOM.prop(name)
	if node == null:
		return null
	node.position = at
	node.rotation_degrees.y = yaw
	node.scale = Vector3.ONE * size
	add_child(node)
	return node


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
		var lamp := _room_prop("lamp", spot, 0.0, 0.8)
		if lamp != null:
			var chain: MeshInstance3D = kit.cylinder(lamp, Vector3(0, 0.95, 0), 0.012, 0.6, Color.WHITE)
			chain.material_override = ROOM.material("brass")
		var light := OmniLight3D.new()
		light.position = spot + Vector3(0, -0.1, 0)
		light.light_color = Color("ffc583")
		light.light_energy = 1.5
		light.omni_range = 5.0
		light.shadow_enabled = false
		add_child(light)


## Leuchtende Kugel mit Radius in Metern (kit.sphere erwartet den Durchmesser als Größe).
func _orb(parent: Node3D, at: Vector3, radius: float, color: Color) -> MeshInstance3D:
	return kit.sphere(parent, at, Vector3.ONE * radius * 2.0, color, true)


func _hotspot(parent: Node3D, at: Vector3, size: Vector3, data: Dictionary) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = at
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	parent.add_child(body)
	hotspots[body] = data
	return body


func _cage_and_baby() -> void:
	cage_root = Node3D.new()
	cage_root.name = "Cage"
	cage_root.position = Vector3(-2.55, 0.3, 0.95)
	add_child(cage_root)
	var cage := _prop("cage", Vector3.ZERO, 15.0, cage_root)
	if cage == null:
		_magic_bubble()
	if ResourceLoader.exists(BABY_PATH):
		baby = (load(BABY_PATH) as PackedScene).instantiate() as Node3D
		baby.position = Vector3(0, 0.06, 0)
		baby.rotation_degrees.y = 28.0
		baby.scale = Vector3.ONE * 0.95
		cage_root.add_child(baby)
		var players := baby.find_children("*", "AnimationPlayer", true, false)
		if not players.is_empty():
			baby_player = players[0]
			for clip in BABY_LOOPS:
				if baby_player.has_animation(clip):
					baby_player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
			baby_player.animation_finished.connect(_on_baby_finished)
			baby_player.play(BABY_IDLE)
	# Nur so groß wie die Blase: die Zauberbücher dahinter bleiben antippbar.
	_hotspot(cage_root, Vector3(0, 0.62, 0), Vector3(1.1, 1.3, 1.1), {"kind": "baby"})
	var float_tween := create_tween().set_loops()
	float_tween.tween_property(cage_root, "position:y", 0.45, 2.2).set_trans(Tween.TRANS_SINE)
	float_tween.tween_property(cage_root, "position:y", 0.35, 2.2).set_trans(Tween.TRANS_SINE)


## Die Zauberblase hält Baby-Lumo fest: durchsichtige Kugel mit Leuchtrand auf
## einem goldenen Ring, drei Funken kreisen. Ein Effekt, keine Figur.
func _magic_bubble() -> void:
	var bubble_mesh := SphereMesh.new()
	bubble_mesh.radius = 0.68
	bubble_mesh.height = 1.36
	bubble_mesh.radial_segments = 40
	bubble_mesh.rings = 20
	var shell := MeshInstance3D.new()
	shell.name = "MagicBubble"
	shell.mesh = bubble_mesh
	shell.position = Vector3(0, 0.62, 0)
	var glass := StandardMaterial3D.new()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color = Color(0.62, 0.9, 1.0, 0.13)
	glass.roughness = 0.05
	glass.metallic_specular = 1.0
	glass.emission_enabled = true
	glass.emission = Color("5fd8ff")
	glass.emission_energy_multiplier = 0.18
	glass.rim_enabled = true
	glass.rim = 1.0
	glass.rim_tint = 0.2
	glass.cull_mode = BaseMaterial3D.CULL_BACK
	glass.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	shell.material_override = glass
	shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cage_root.add_child(shell)
	var torus := TorusMesh.new()
	torus.inner_radius = 0.56
	torus.outer_radius = 0.7
	torus.rings = 48
	torus.ring_segments = 12
	var ring := MeshInstance3D.new()
	ring.name = "MagicRing"
	ring.mesh = torus
	ring.position = Vector3(0, 0.02, 0)
	ring.material_override = ROOM.material("gold")
	cage_root.add_child(ring)
	var sparks := Node3D.new()
	sparks.name = "Sparks"
	sparks.position = Vector3(0, 0.62, 0)
	cage_root.add_child(sparks)
	for i in range(3):
		var angle := TAU * float(i) / 3.0
		_orb(sparks, Vector3(cos(angle) * 0.74, 0.25 * sin(angle * 2.0), sin(angle) * 0.74), 0.035, Color("ffe7a3"))
	var spin := create_tween().set_loops()
	spin.tween_property(sparks, "rotation:y", TAU, 6.0).from(0.0)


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


## Lädt ein vorhandenes Modell und skaliert es auf eine Zielhöhe, Fuß auf at.
func _fitted(path: String, parent: Node3D, at: Vector3, height: float) -> Node3D:
	if not ResourceLoader.exists(path):
		return null
	var node := (load(path) as PackedScene).instantiate() as Node3D
	var holder := Node3D.new()
	holder.position = at
	parent.add_child(holder)
	holder.add_child(node)
	var box := AABB()
	var first := true
	for mesh in node.find_children("*", "MeshInstance3D", true, false):
		var instance := mesh as MeshInstance3D
		var part: AABB = node.global_transform.affine_inverse() * instance.global_transform * instance.get_aabb()
		box = part if first else box.merge(part)
		first = false
	if first or box.size.y <= 0.001:
		return holder
	var factor := height / box.size.y
	node.scale = Vector3.ONE * factor
	var center := box.get_center()
	node.position = Vector3(-center.x * factor, -box.position.y * factor, -center.z * factor)
	return holder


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


func _tint(node: Node, color: Color) -> void:
	for mesh in node.find_children("*", "MeshInstance3D", true, false):
		var instance := mesh as MeshInstance3D
		for surface in range(instance.get_surface_override_material_count()):
			var base := instance.get_active_material(surface)
			if base is StandardMaterial3D:
				var mat := (base as StandardMaterial3D).duplicate() as StandardMaterial3D
				mat.albedo_color = color.lerp(Color.WHITE, 0.25)
				mat.emission_enabled = true
				mat.emission = color
				mat.emission_energy_multiplier = 0.35
				instance.set_surface_override_material(surface, mat)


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


func _local_aabb(node: Node3D) -> AABB:
	var box := AABB()
	var first := true
	for mesh in node.find_children("*", "MeshInstance3D", true, false):
		var instance := mesh as MeshInstance3D
		var part: AABB = node.global_transform.affine_inverse() * instance.global_transform * instance.get_aabb()
		box = part if first else box.merge(part)
		first = false
	return box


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


func _door() -> void:
	# Fester Türrahmen mit den drei Schloss-Steinen; das Türblatt hängt an der
	# linken Angel und schwingt beim Öffnen in den Raum.
	var frame := Node3D.new()
	frame.name = "DoorFrame"
	frame.position = Vector3(1.9, 0, -2.96)
	add_child(frame)
	for x in [-0.68, 0.68]:
		var post: MeshInstance3D = kit.box(frame, Vector3(x, 1.2, 0.04), Vector3(0.16, 2.4, 0.16), Color.WHITE)
		post.material_override = ROOM.material("walnut")
	var lintel: MeshInstance3D = kit.box(frame, Vector3(0, 2.48, 0.04), Vector3(1.52, 0.2, 0.18), Color.WHITE)
	lintel.material_override = ROOM.material("walnut")
	for i in range(3):
		var gem := _orb(frame, Vector3(-0.36 + 0.36 * i, 2.48, 0.15), 0.085, Color("39324f"))
		door_gems.append(gem)
	# Hinter der Tür: warmes Licht aus dem nächsten Raum.
	var doorway := MeshInstance3D.new()
	doorway.name = "DoorwayGlow"
	var quad := QuadMesh.new()
	quad.size = Vector2(1.2, 2.36)
	doorway.mesh = quad
	doorway.position = Vector3(0, 1.18, -0.03)
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color("ffe2a8")
	doorway.material_override = glow
	doorway.visible = false
	frame.add_child(doorway)
	door_glow = doorway
	door_root = Node3D.new()
	door_root.name = "Door"
	door_root.position = Vector3(-0.6, 0, 0.02)
	frame.add_child(door_root)
	var door := _prop("door", Vector3(0.6, 0, 0), 0.0, door_root)
	if door == null:
		var leaf: MeshInstance3D = kit.box(door_root, Vector3(0.6, 1.18, 0), Vector3(1.18, 2.34, 0.08), Color.WHITE)
		leaf.material_override = ROOM.material("oak")
		leaf.name = "DoorFallback"
		for y in [0.45, 1.9]:
			var hinge: MeshInstance3D = kit.box(door_root, Vector3(0.18, y, 0.05), Vector3(0.3, 0.05, 0.02), Color.WHITE)
			hinge.material_override = ROOM.material("iron")
		var knob := _orb(door_root, Vector3(1.02, 1.05, 0.08), 0.045, Color.WHITE)
		knob.material_override = ROOM.material("brass")
	_hotspot(frame, Vector3(0, 1.2, 0.12), Vector3(1.5, 2.5, 0.3), {"kind": "tuer"})


func _camera() -> void:
	camera = Camera3D.new()
	camera.fov = 52
	add_child(camera)
	_place_camera("raum", false)
	camera.current = true


# ------------------------------------------------------------ Oberfläche ---


func _ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	safe_ui = Control.new()
	safe_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	safe_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(safe_ui)
	var top := HBoxContainer.new()
	top.name = "TopBar"
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top.offset_left = 14
	top.offset_right = -14
	top.offset_top = 12
	top.add_theme_constant_override("separation", 10)
	safe_ui.add_child(top)
	top.add_child(KIT.button("‹ Spiele", _leave))
	top_title = KIT.label("LUMOS ESCAPE ROOM · Die Zauberbibliothek", 22)
	top_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_title.clip_text = true
	top_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	top.add_child(top_title)
	var locks := HBoxContainer.new()
	locks.add_theme_constant_override("separation", 6)
	for i in range(3):
		var icon := LockIcon.new()
		locks.add_child(icon)
		lock_icons.append(icon)
	top.add_child(locks)
	hint_button = KIT.button("Baby-Lumo fragen", _ask_hint, 150, Color("a46ef0"))
	hint_button.name = "HintButton"
	top.add_child(hint_button)
	back_button = KIT.button("‹ Zurück in den Raum", _back_to_room, 190)
	back_button.name = "BackToRoom"
	back_button.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	back_button.visible = false
	safe_ui.add_child(back_button)
	panel_host = PanelContainer.new()
	panel_host.name = "StationPanel"
	panel_host.add_theme_stylebox_override("panel", KIT.tinted_panel(Color(0.04, 0.05, 0.14, 0.92), GOLD, 18))
	panel_host.visible = false
	safe_ui.add_child(panel_host)
	panel_box = VBoxContainer.new()
	panel_box.add_theme_constant_override("separation", 10)
	panel_host.add_child(panel_box)
	bubble = PanelContainer.new()
	bubble.name = "BabyBubble"
	bubble.add_theme_stylebox_override("panel", KIT.tinted_panel(Color("fff7e6"), Color("a46ef0"), 20))
	bubble.mouse_filter = Control.MOUSE_FILTER_STOP
	bubble.gui_input.connect(func(event): if event is InputEventMouseButton and event.pressed: bubble.visible = false)
	safe_ui.add_child(bubble)
	bubble.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	bubble.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bubble_text = Label.new()
	bubble_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bubble_text.add_theme_font_size_override("font_size", 20)
	bubble_text.add_theme_color_override("font_color", Color("2a1846"))
	bubble.add_child(bubble_text)
	bubble.visible = false


func _layout() -> void:
	if safe_ui == null:
		return
	RUNTIME.safe_area(self, safe_ui)
	var view := safe_ui.size
	var compact := view.x < 900
	top_title.visible = view.x > 760
	back_button.position = Vector2(14, view.y - 62)
	var panel_width := clampf(view.x * (0.46 if not compact else 0.62), 320, 560)
	panel_inner_width = panel_width - 24
	for child in panel_box.get_children():
		if child is Label:
			(child as Label).custom_minimum_size.x = panel_inner_width
	panel_host.position = Vector2(view.x - panel_width - 14, 76)
	panel_host.custom_minimum_size = Vector2(panel_width, 0)
	panel_host.reset_size()
	var bubble_width := clampf(view.x * 0.42, 280, 520)
	# Die Zeilenbreite fest vorgeben, sonst rechnet der Umbruch mit Breite 0
	# und die Blase wird beim ersten Bild riesig hoch.
	bubble_text.custom_minimum_size = Vector2(bubble_width - 28, 0)
	bubble.offset_left = 14
	bubble.offset_right = 14 + bubble_width
	bubble.offset_bottom = -(76 if back_button.visible else 14)
	bubble.offset_top = bubble.offset_bottom - bubble.get_combined_minimum_size().y


func _say(text: String, seconds: float = 6.0) -> void:
	bubble_text.text = text
	bubble.visible = true
	bubble_clock = seconds
	_layout()


func _toast(text: String) -> void:
	_say(text, 3.5)


func _process(delta: float) -> void:
	if bubble_clock > 0:
		bubble_clock -= delta
		if bubble_clock <= 0:
			bubble.visible = false
	var t := Time.get_ticks_msec() * 0.001
	for i in range(book_lights.size()):
		book_lights[i].light_energy = 1.1 + 0.45 * sin(t * 2.2 + i)
	if receiver != null and not model.is_solved("licht"):
		receiver.scale = Vector3.ONE * (1.0 + 0.06 * sin(t * 3.0))


# ------------------------------------------------------------- Kamera ---


func _place_camera(id: String, animate: bool = true) -> void:
	station = id
	var pose: Array = STATIONS[id]
	if id == "licht" and grid_root != null:
		# Das Lichtfeld ist je nach Schulstufe größer: Kamera passt sich an.
		var middle := _grid_origin().z + float(model.grid_size.y - 1) * CELL * 0.5
		var rows := float(model.grid_size.y)
		pose = [Vector3(0.0, 2.75 + rows * 0.28, middle + 2.0 + rows * 0.3), Vector3(0.0, 0.0, middle - 0.1)]
	if camera_tween != null:
		camera_tween.kill()
	# Die Rätseltafel liegt rechts: in den Stationen rückt die Kamera so zur
	# Seite, dass das Ding im Raum links frei zu sehen ist.
	var shift := 0.0 if id == "raum" else (pose[0] as Vector3).distance_to(pose[1]) * 0.3
	if not animate:
		camera.position = pose[0]
		camera.look_at(pose[1])
		camera.h_offset = shift
		return
	var from := camera.global_transform
	var target := Transform3D(Basis(), pose[0]).looking_at(pose[1])
	camera_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	camera_tween.tween_method(
		func(k: float): camera.global_transform = from.interpolate_with(target, k), 0.0, 1.0, 0.75
	)
	camera_tween.parallel().tween_property(camera, "h_offset", shift, 0.75)


func open_station(id: String) -> void:
	if paused or not STATIONS.has(id):
		return
	AudioManager.play_sfx("whoosh")
	_place_camera(id)
	back_button.visible = id != "raum"
	_build_panel(id)
	_layout()


func _back_to_room() -> void:
	open_book = -1
	open_station("raum")


# ------------------------------------------------------------- Eingabe ---


func _unhandled_input(event: InputEvent) -> void:
	if paused:
		return
	# Android meldet ein Antippen zusätzlich als Mausklick (Touch-Emulation ist an).
	# Nur den Klick auswerten, sonst würde jedes Antippen doppelt zählen.
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	var data := pick(event.position)
	if not data.is_empty():
		get_viewport().set_input_as_handled()
		activate(data)


## Strahl von der Kamera durch den Bildschirmpunkt; liefert den Hotspot.
func pick(point: Vector2) -> Dictionary:
	var origin := camera.project_ray_origin(point)
	var direction := camera.project_ray_normal(point)
	var query := PhysicsRayQueryParameters3D.create(origin, origin + direction * 40.0)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty() or not hotspots.has(hit["collider"]):
		return {}
	return hotspots[hit["collider"]]


func activate(data: Dictionary) -> void:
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
		"tuer":
			if model.cage_open():
				_say("Die Tür ist offen! Hinter ihr wartet bald der nächste Raum.")
			else:
				_say("Die Tür hat drei Schlösser. Jedes Rätsel im Raum öffnet eins.")
		"baby":
			_baby_play("wave")
			_say(_welcome_text())


# ------------------------------------------------------------- Rätsel ---


func _clear_panel() -> void:
	for child in panel_box.get_children():
		# Sofort aus dem Baum nehmen, damit die Tafel ihre neue Höhe kennt.
		panel_box.remove_child(child)
		child.queue_free()
	dial_labels.clear()
	option_buttons.clear()


func _panel_title(text: String) -> void:
	var title := KIT.label(text, 22)
	title.add_theme_color_override("font_color", GOLD)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.custom_minimum_size.x = panel_inner_width
	panel_box.add_child(title)


func _panel_text(text: String) -> Label:
	var label := KIT.label(text, 18)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = panel_inner_width
	panel_box.add_child(label)
	return label


func _build_panel(id: String) -> void:
	_clear_panel()
	panel_host.visible = id != "raum"
	panel_host.reset_size.call_deferred()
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


func _lock_opened(text: String) -> void:
	_save()
	_refresh_locks()
	_baby_play("cheer")
	_say(text, 6.0)
	if model.cage_open() and not celebrated:
		celebrated = true
		model.finished = true
		_save()
		get_tree().create_timer(1.6).timeout.connect(_room_finished)


func _room_finished() -> void:
	AudioManager.play_sfx("celebrate")
	GameSoundscape.stinger("celebrate")
	_refresh_locks()
	var tween := create_tween()
	door_glow.visible = true
	tween.tween_property(door_root, "rotation_degrees:y", -75.0, 1.6).set_trans(Tween.TRANS_BACK)
	_place_camera("raum")
	back_button.visible = false
	panel_host.visible = false
	_say("Alle drei Schlösser sind offen! Die Tür geht auf. Du bist ein echter Rätselprofi!", 9.0)


# ------------------------------------------------------------- Hinweise ---


func _ask_hint() -> void:
	var puzzle := _hint_target()
	if puzzle.is_empty():
		_say("Wir haben alles geschafft! Danke für deine Hilfe.")
		return
	_baby_play("talk")
	AudioManager.play_sfx("turn_ping")
	var text: String = model.hint(puzzle)
	_save()
	_say(text, 8.0)
	if puzzle == "licht" and int(model.hints_used.get("licht", 0)) >= 3:
		_flash_wrong_mirror()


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
	for puzzle in ["truhe", "rahmen", "licht"]:
		if not model.is_solved(puzzle):
			return puzzle
	return ""


func _flash_wrong_mirror() -> void:
	var cell: Vector2i = model.first_wrong_mirror()
	if not mirror_nodes.has(cell):
		return
	var node: Node3D = mirror_nodes[cell]
	var tween := create_tween().set_loops(3)
	tween.tween_property(node, "scale", Vector3.ONE * 1.25, 0.25)
	tween.tween_property(node, "scale", Vector3.ONE, 0.25)


# ------------------------------------------------------------- Anzeige ---


func _refresh_all() -> void:
	_refresh_locks()
	_refresh_chest_display()
	_refresh_frame()
	_refresh_light()
	if model.is_solved("truhe") and chest_open != null:
		chest_closed.visible = false
		chest_open.visible = true
	if model.cage_open():
		door_root.rotation_degrees.y = -75.0
		door_glow.visible = true
		celebrated = true


func _refresh_locks() -> void:
	var puzzles: Array = STATE.ROOM_PUZZLES[model.room_id()]
	for i in range(puzzles.size()):
		var open := model.is_solved(puzzles[i])
		(lock_icons[i] as LockIcon).set_open(open)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = GOLD if open else Color("39324f")
		mat.emission_enabled = open
		mat.emission = GOLD
		mat.emission_energy_multiplier = 1.6
		door_gems[i].material_override = mat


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


func _shake(node: Node) -> void:
	if node == null:
		return
	var property := "position:x"
	var origin: float = node.position.x
	var tween := create_tween()
	for offset in [0.04, -0.04, 0.03, -0.02, 0.0]:
		var value: float = origin + (offset * (100.0 if node is Control else 1.0))
		tween.tween_property(node, property, value, 0.05)


func _baby_play(kind: String) -> void:
	if baby_player == null:
		return
	var clip: String = BABY_REACTIONS.get(kind, BABY_IDLE)
	if baby_player.has_animation(clip):
		baby_player.play(clip, 0.25)


func _on_baby_finished(clip: StringName) -> void:
	if not BABY_LOOPS.has(str(clip)) and baby_player.has_animation(BABY_IDLE):
		baby_player.play(BABY_IDLE, 0.35)


# ------------------------------------------------------------ Speichern ---


func _save() -> bool:
	var file := FileAccess.open(save_path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(model.to_dict()))
	return true


func _load() -> bool:
	if not FileAccess.file_exists(save_path):
		return false
	var data = JSON.parse_string(FileAccess.get_file_as_string(save_path))
	return data is Dictionary and model.from_dict(data)


func _leave() -> void:
	_save()
	SceneRouter.goto("games")


func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_GO_BACK_REQUEST]:
		_save()
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if station != "raum":
			_back_to_room()
		else:
			_leave()


# ------------------------------------------------------------ Bausteine ---


## Kleines Schloss in der Kopfleiste: zu (grau) oder offen (gold).
class LockIcon extends Control:
	var open := false

	func _ready() -> void:
		custom_minimum_size = Vector2(40, 48)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_open(value: bool) -> void:
		open = value
		queue_redraw()

	func _draw() -> void:
		var body := Rect2(Vector2(8, 22), Vector2(24, 18))
		var color := Color("f2c25a") if open else Color("6c6488")
		var shackle_center := Vector2(20, 22 - (6 if open else 0))
		draw_arc(shackle_center, 8, PI, TAU, 16, color, 4.0, true)
		draw_rect(body, color)
		draw_circle(Vector2(20, 31), 2.5, Color("1c1630"))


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
