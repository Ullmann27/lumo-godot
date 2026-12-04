extends Node3D
## Gemeinsame Grundlage aller Räume von Lumos Escape Room (Bibliothek, Labor,
## Sternwarte): Licht, Wände und Möbel aus Lumos Spielzimmer, Baby-Lumo in der
## Zauberblase, Kamera-Stationen, Rätseltafel, Sprechblase, Hinweis-Knopf, Tür
## mit drei Schloss-Steinen, Antippen per Kamerastrahl und der eigene Spielstand.
##
## Jeder Raum füllt nur die Haken weiter unten aus. Keine Sterne, kein
## Lernfortschritt, keine Zeitnot, kein Verlieren.

const KIT = preload("res://scripts/creative/creative_kit.gd")
## Möbel, Holz und Wände aus Lumos Spielzimmer (Karten, Memory, Vier gewinnt):
## dieselbe Bauweise und dieselben Materialien, damit der Stil gleich bleibt.
const ROOM = preload("res://scripts/games/table_room/table_room_kit.gd")
const RUNTIME = preload("res://scripts/creative/creative_runtime.gd")
const ASSET_DIR := "res://assets/creative/escape/"
const BABY_PATH := "res://assets/creative/escape/baby_lumo_escape.glb"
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
const DOOR_OPEN_YAW := -75.0

var model
var kit = KIT.new()
var previous: Dictionary
var save_path: String
var station := "raum"
var world_environment: Environment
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
var baby: Node3D
var baby_player: AnimationPlayer
var cage_root: Node3D
var cage_float: Tween
var child_key := "standalone"
var hotspots: Dictionary = {}  # StaticBody3D -> {"kind", ...}
var door_root: Node3D
var door_glow: MeshInstance3D
var door_gems: Array[MeshInstance3D] = []
var panel_inner_width := 400.0
var option_buttons: Array[Button] = []
var paused := false
var celebrated := false


# --------------------------------------------------------- Haken je Raum ---


## Szenen-Kennung im SceneRouter.
func _scene_id() -> String:
	return "escape"


## Anfang des Spielstand-Dateinamens (user://<Präfix><Kind>.json).
func _save_prefix() -> String:
	return "lumo_escape_"


func _title() -> String:
	return "LUMOS ESCAPE ROOM"


## Neuer Raum für die Schulstufe.
func _new_game(_grade: int) -> void:
	pass


## Wände, Möbel, Rätselstationen, Blase und Tür.
func _build_room() -> void:
	pass


## Kamera-Stationen: Name -> [Position, Blickpunkt].
func _stations() -> Dictionary:
	return {}


## Die drei Rätsel dieses Raums in der Reihenfolge der Schloss-Steine.
func _puzzles() -> Array:
	return []


func _welcome_text() -> String:
	return ""


func _finished_text() -> String:
	return "Alle drei Schlösser sind offen! Die Tür geht auf."


func _locked_door_text() -> String:
	return "Die Tür hat drei Schlösser. Jedes Rätsel im Raum öffnet eins."


## Szenen-Kennung des nächsten Raums hinter der Tür ("" = noch keiner).
func _next_scene() -> String:
	return ""


## Rätseltafel einer Station füllen.
func _fill_panel(_id: String) -> void:
	pass


## Raum-eigene Dinge antippen (Tür und Baby-Lumo erledigt die Grundlage).
func _activate_room(_data: Dictionary) -> void:
	pass


## Welches Rätsel der Hinweis-Knopf gerade meint ("" = alles gelöst).
func _hint_target() -> String:
	for puzzle in _puzzles():
		if not model.is_solved(puzzle):
			return puzzle
	return ""


func _after_hint(_puzzle: String) -> void:
	pass


func _panel_cleared() -> void:
	pass


func _leaving_station() -> void:
	pass


## Jedes Bild: Leuchten, Pulsieren.
func _tick(_delta: float, _t: float) -> void:
	pass


# --------------------------------------------------------------- Start ---


func _ready() -> void:
	previous = RUNTIME.enter(self, true)
	SceneRouter.current_scene_id = _scene_id()
	child_key = (
		str(SceneRouter.launch_options.get("childKey", "standalone"))
		. validate_filename()
		. substr(0, 80)
	)
	save_path = "user://" + _save_prefix() + child_key + ".json"
	if not _load():
		_new_game(int(SceneRouter.launch_options.get("grade", 1)))
		_save()
	_environment()
	_build_room()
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
	world_environment = env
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


## Dielenboden, Bretterwände, Deckenbalken wie im Spielzimmer. Die Wandfarbe
## gibt jedem Raum seine Stimmung.
func _room_shell(wall_tint: Color, ceiling_tint: Color) -> void:
	# Eigene Kopie des Bodens, damit die Kachelung im Spielzimmer gleich bleibt.
	var ground := MeshInstance3D.new()
	ground.name = "Floor"
	var plane := PlaneMesh.new()
	# Bis unter die Kamera, damit auf fast quadratischen Bildschirmen (mehr Sicht
	# nach unten) kein leerer Hintergrund unter dem Boden auftaucht.
	plane.size = Vector2(9.0, 10.4)
	ground.mesh = plane
	ground.position = Vector3(0, 0, 1.6)
	var floor_material := (ROOM.material("floor") as StandardMaterial3D).duplicate() as StandardMaterial3D
	floor_material.uv1_scale = Vector3(3.0, 3.47, 1.0)
	ground.material_override = floor_material
	add_child(ground)
	var wall := (ROOM.material("wall") as StandardMaterial3D).duplicate() as StandardMaterial3D
	wall.albedo_color = wall_tint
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
	ceiling_material.albedo_color = ceiling_tint
	ceiling.material_override = ceiling_material
	ceiling.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for z in [-1.9, 0.1, 2.1]:
		var rafter: MeshInstance3D = kit.box(self, Vector3(0, 4.1, z), Vector3(9.0, 0.2, 0.18), Color.WHITE)
		rafter.material_override = walnut
		rafter.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Geflochtener Teppich aus dem Spielzimmer.
func _rug(at: Vector3, size: Vector2) -> void:
	var rug := MeshInstance3D.new()
	rug.name = "Rug"
	var quad := QuadMesh.new()
	quad.size = size
	quad.orientation = PlaneMesh.FACE_Y
	rug.mesh = quad
	rug.material_override = ROOM.material("rug")
	rug.position = at + Vector3(0, 0.006, 0)
	rug.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(rug)


## Spielzimmer-Möbel (Regal, Fenster, Uhr, Pflanze, Stuhl, Lampe, Tisch ...).
func _room_prop(name: String, at: Vector3, yaw: float, size: float = 1.0) -> Node3D:
	var node := ROOM.prop(name)
	if node == null:
		return null
	node.position = at
	node.rotation_degrees.y = yaw
	node.scale = Vector3.ONE * size
	add_child(node)
	return node


## Hängelampe aus dem Spielzimmer mit Messingkette und warmem Licht.
func _hanging_lamp(spot: Vector3, color: Color = Color("ffc583")) -> void:
	var lamp := _room_prop("lamp", spot, 0.0, 0.8)
	if lamp != null:
		var chain: MeshInstance3D = kit.cylinder(lamp, Vector3(0, 0.95, 0), 0.012, 0.6, Color.WHITE)
		chain.material_override = ROOM.material("brass")
	var light := OmniLight3D.new()
	light.position = spot + Vector3(0, -0.1, 0)
	light.light_color = color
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


## Baby-Lumo (Meshy-Modell mit Meshy-Clips) schwebt in der Zauberblase.
func _cage_and_baby(at: Vector3, yaw: float) -> void:
	cage_root = Node3D.new()
	cage_root.name = "Cage"
	cage_root.position = at
	add_child(cage_root)
	var cage := _prop("cage", Vector3.ZERO, 15.0, cage_root)
	if cage == null:
		_magic_bubble()
	if ResourceLoader.exists(BABY_PATH):
		baby = (load(BABY_PATH) as PackedScene).instantiate() as Node3D
		baby.position = Vector3(0, 0.06, 0)
		baby.rotation_degrees.y = yaw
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
	# Nur so groß wie die Blase: Dinge dahinter bleiben antippbar.
	_hotspot(cage_root, Vector3(0, 0.62, 0), Vector3(1.1, 1.3, 1.1), {"kind": "baby"})
	cage_float = create_tween().set_loops()
	cage_float.tween_property(cage_root, "position:y", at.y + 0.15, 2.2).set_trans(Tween.TRANS_SINE)
	cage_float.tween_property(cage_root, "position:y", at.y + 0.05, 2.2).set_trans(Tween.TRANS_SINE)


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


func _mesh(parent: Node3D, mesh: Mesh, at: Vector3, material: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = at
	node.material_override = material
	parent.add_child(node)
	return node


## Messing ohne Metall-Spiegelung: im Raum gibt es keine Umgebung, die ein
## Metall spiegeln könnte, ROOM-Messing sähe dort fast schwarz aus.
func _soft_brass(tone: Color = Color("d9aa55"), glow: float = 0.12) -> StandardMaterial3D:
	var brass := StandardMaterial3D.new()
	brass.albedo_color = tone
	brass.metallic = 0.25
	brass.roughness = 0.38
	brass.emission_enabled = true
	brass.emission = tone
	brass.emission_energy_multiplier = glow
	return brass


## Dreimal kurz größer werden: zeigt beim dritten Hinweis, wo es weitergeht.
func _pulse(node: Node3D) -> void:
	var base := node.scale
	var tween := create_tween().set_loops(3)
	tween.tween_property(node, "scale", base * 1.35, 0.25)
	tween.tween_property(node, "scale", base, 0.25)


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


func _local_aabb(node: Node3D) -> AABB:
	var box := AABB()
	var first := true
	for mesh in node.find_children("*", "MeshInstance3D", true, false):
		var instance := mesh as MeshInstance3D
		var part: AABB = node.global_transform.affine_inverse() * instance.global_transform * instance.get_aabb()
		box = part if first else box.merge(part)
		first = false
	return box


## Fester Türrahmen mit den drei Schloss-Steinen; das Türblatt hängt an der
## linken Angel und schwingt beim Öffnen in den Raum.
func _door(at: Vector3, yaw: float = 0.0) -> void:
	var frame := Node3D.new()
	frame.name = "DoorFrame"
	frame.position = at
	frame.rotation_degrees.y = yaw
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


## Die Räume sind für 16:9 gebaut. Auf schmaleren Bildschirmen (Fold innen fast
## quadratisch, Hochformat) bleibt die Breite gleich und man sieht mehr oben
## und unten, statt dass Dinge links und rechts aus dem Bild fallen.
func _fit_camera(view: Vector2) -> void:
	if camera == null or view.y <= 0.0:
		return
	var aspect := view.x / view.y
	var design := 16.0 / 9.0
	if aspect >= design:
		camera.keep_aspect = Camera3D.KEEP_HEIGHT
		camera.fov = 52.0
	else:
		camera.keep_aspect = Camera3D.KEEP_WIDTH
		camera.fov = rad_to_deg(2.0 * atan(tan(deg_to_rad(26.0)) * design))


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
	top_title = KIT.label(_title(), 22)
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
	_fit_camera(get_viewport().get_visible_rect().size)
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
	_tick(delta, Time.get_ticks_msec() * 0.001)


# ------------------------------------------------------------- Kamera ---


func _station_pose(id: String) -> Array:
	return _stations()[id]


func _place_camera(id: String, animate: bool = true) -> void:
	station = id
	var pose: Array = _station_pose(id)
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
	if paused or not _stations().has(id):
		return
	AudioManager.play_sfx("whoosh")
	_place_camera(id)
	back_button.visible = id != "raum"
	_build_panel(id)
	_layout()


func _back_to_room() -> void:
	_leaving_station()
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
	match str(data.get("kind", "")):
		"tuer":
			if not model.cage_open():
				_say(_locked_door_text())
			elif not go_next():
				_say("Die Tür ist offen! Hinter ihr wartet bald der nächste Raum.")
		"baby":
			_baby_play("wave")
			_say(_welcome_text())
		_:
			_activate_room(data)


## Durch die offene Tür in den nächsten Raum (gleiches Kind, gleiche Klasse).
func go_next() -> bool:
	var next := _next_scene()
	if next.is_empty() or not SceneRouter.SCENES.has(next):
		return false
	if not ResourceLoader.exists(str(SceneRouter.SCENES[next])):
		return false
	_save()
	AudioManager.play_sfx("whoosh")
	SceneRouter.goto(next)
	return true


# ------------------------------------------------------------- Tafel ---


func _clear_panel() -> void:
	for child in panel_box.get_children():
		# Sofort aus dem Baum nehmen, damit die Tafel ihre neue Höhe kennt.
		panel_box.remove_child(child)
		child.queue_free()
	option_buttons.clear()
	_panel_cleared()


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
	_fill_panel(id)


# ------------------------------------------------------------ Schlösser ---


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
	tween.tween_property(door_root, "rotation_degrees:y", DOOR_OPEN_YAW, 1.6).set_trans(Tween.TRANS_BACK)
	_place_camera("raum")
	back_button.visible = false
	panel_host.visible = false
	_say(_finished_text(), 9.0)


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
	_after_hint(puzzle)


func _refresh_all() -> void:
	_refresh_locks()
	if model.cage_open() and door_root != null:
		door_root.rotation_degrees.y = DOOR_OPEN_YAW
		door_glow.visible = true
		celebrated = true


func _refresh_locks() -> void:
	var puzzles: Array = _puzzles()
	for i in range(mini(puzzles.size(), lock_icons.size())):
		var open: bool = model.is_solved(puzzles[i])
		(lock_icons[i] as LockIcon).set_open(open)
		if i >= door_gems.size():
			continue
		var mat := StandardMaterial3D.new()
		mat.albedo_color = GOLD if open else Color("39324f")
		mat.emission_enabled = open
		mat.emission = GOLD
		mat.emission_energy_multiplier = 1.6
		door_gems[i].material_override = mat


# ------------------------------------------------------------ Kleinkram ---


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
