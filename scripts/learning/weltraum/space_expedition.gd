extends Node3D
## Separate, offline science activity. No save writes or external media at runtime.
const PLANETS = preload("res://scripts/learning/weltraum/planets.gd")
const UI := preload("res://scripts/learning/weltraum/mission_theme.gd")
const EARTH_IMAGE := preload("res://assets/learning/weltraum/earth_blue_marble.jpg")
const EARTH_SHADER := preload("res://scripts/learning/weltraum/earth_globe.gdshader")
const EARTH := 2
const SATURN := 5
const FILMS := {
	"saturn_rings": {"title": "Saturns Ringe", "source": "res://assets/learning/research_films/saturn.ogv"},
	"earth_day": {"title": "Erde: Tag und Nacht", "source": "res://assets/learning/research_films/erde.ogv"},
	"water_cycle": {"title": "Vom Meer zur Wolke", "source": "res://assets/learning/research_films/wasser.ogv"},
}
# Readable diagram positions, not astronomical scale. Distances are shown separately in the panel.
const X := [-18.0, -13.0, -7.0, -1.0, 9.0, 21.0, 31.0, 39.0]
const RADII := [0.55, 0.88, 1.0, 0.7, 2.4, 1.9, 1.3, 1.2]
var planet := EARTH
var azimuth := 0.28
var elevation := 0.2
var zoom := 1.0
var looking_home := false
var camera: Camera3D
var viewport: SubViewport
var stage: SubViewportContainer
var title_label: Label
var fact_label: Label
var home_button: Button
var spotlight_button: Button
var planet_buttons: Array[Button] = []
var drawer: PanelContainer
var video: VideoStreamPlayer
var film_title: Label
var subtitle: Label
var caption_cues: Array = []
var book_visible := false
var drag_index := -1
@export var gravity_lab_scene: PackedScene
var map_page: VBoxContainer
var safe_area: MarginContainer
var mission_button: Button
var gravity_lab: Control
var intro: Tween
var viewport_update_mode: SubViewport.UpdateMode
var prior_quit_on_back := true
var bodies: Array[MeshInstance3D] = []
var earth_lesson: PanelContainer
var earth_explanation: Label
var earth_seen_day := false
var earth_seen_night := false
var stage_tag: Label

func _ready() -> void:
	var hud := CanvasLayer.new()
	add_child(hud)
	var screen := ColorRect.new()
	screen.color = UI.BACKGROUND
	hud.add_child(screen)
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var safe := MarginContainer.new()
	safe.name = "ExpeditionSafeArea"
	screen.add_child(safe)
	safe.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for edge in ["top", "bottom", "left", "right"]:
		safe.add_theme_constant_override("margin_" + edge, 12)
	MobileSafeArea.apply_safe_margins(safe)
	safe_area = safe
	var page_scroll := ScrollContainer.new()
	page_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	safe.add_child(page_scroll)
	var page := VBoxContainer.new()
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_theme_constant_override("separation", 8)
	map_page = page
	page_scroll.add_child(page)
	var header := HBoxContainer.new()
	page.add_child(header)
	header.add_child(_button("Zurück", return_to_menu))
	title_label = UI.label("Weltall", 23)
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	header.add_child(title_label)
	spotlight_button = _button("Filme", _open_planet_film)
	header.add_child(spotlight_button)
	var stage_card := PanelContainer.new()
	stage_card.add_theme_stylebox_override("panel", UI.surface(Color("#0c1731"), Color("#354c70"), 18, 8))
	stage_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(stage_card)
	var stage_content := VBoxContainer.new()
	stage_card.add_child(stage_content)
	stage_tag = UI.label("LUMO FORSCHERLABOR  /  MISSION 01", 13, UI.CYAN)
	stage_content.add_child(stage_tag)
	stage = SubViewportContainer.new()
	stage.name = "SpaceTouchView"
	stage.stretch = true
	stage.stretch_shrink = 1
	stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage.custom_minimum_size.y = 115
	stage_content.add_child(stage)
	stage.gui_input.connect(_orbit_input)
	viewport = SubViewport.new()
	viewport.handle_input_locally = false
	viewport.own_world_3d = true
	viewport.transparent_bg = false
	viewport.msaa_3d = Viewport.MSAA_2X
	stage.add_child(viewport)
	_build_space()
	stage.resized.connect(_aim_camera)
	var controls := HBoxContainer.new()
	controls.add_theme_constant_override("separation", 8)
	controls.alignment = BoxContainer.ALIGNMENT_CENTER
	page.add_child(controls)
	controls.add_child(_button("−", set_zoom.bind(-0.15)))
	home_button = _button("Zur Erde schauen", toggle_earth_view)
	controls.add_child(home_button)
	controls.add_child(_button("+", set_zoom.bind(0.15)))
	earth_lesson = PanelContainer.new()
	earth_lesson.add_theme_stylebox_override("panel", UI.surface(Color("#101e37"), Color("#334c70"), 14, 10))
	page.add_child(earth_lesson)
	var lesson := VBoxContainer.new()
	lesson.add_theme_constant_override("separation", 4)
	earth_lesson.add_child(lesson)
	earth_explanation = UI.label("Tag und Nacht", 15)
	lesson.add_child(earth_explanation)
	var experiments := UI.flow()
	lesson.add_child(experiments)
	experiments.add_child(UI.button("Tagseite", _show_earth_side.bind(true)))
	experiments.add_child(UI.button("Nachtseite", _show_earth_side.bind(false)))
	mission_button = UI.button("Mission 02: Schwarzes Loch  ›", open_gravity_lab, true)
	mission_button.name = "BlackHoleMission"
	page.add_child(mission_button)
	fact_label = UI.label("", 14, UI.MUTED)
	fact_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	fact_label.add_theme_font_size_override("font_size", 15)
	page.add_child(fact_label)
	var scroll := ScrollContainer.new()
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page.add_child(scroll)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	scroll.add_child(row)
	for i in PLANETS.NAMES.size():
		var choice := _button(PLANETS.NAMES[i], select_planet.bind(i))
		choice.toggle_mode = true
		choice.name = "Planet" + str(i)
		row.add_child(choice)
		planet_buttons.append(choice)
	_build_drawer(safe)
	select_planet(EARTH)
	if not bool(_launch_options().get("reduceAnimations", false)):
		var target := camera.position
		camera.position += (target - _center(EARTH)).normalized() * 5.0
		intro = create_tween()
		intro.tween_property(camera, "position", target, 0.65).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func _button(label: String, action: Callable) -> Button:
	var button := UI.button(label, action)
	button.custom_minimum_size.x = 48
	return button

func _center(i: int) -> Vector3:
	return Vector3(X[i], 0, 0)

func _build_space() -> void:
	var environment_node := WorldEnvironment.new()
	var dark_space := Color("#071128")
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = dark_space
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("899bd2")
	env.ambient_light_energy = 0.36
	environment_node.environment = env
	viewport.add_child(environment_node)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-23, -44, 0)
	key.light_color = Color("fff4db")
	key.light_energy = 1.2
	viewport.add_child(key)
	var star := SphereMesh.new()
	star.radius = 0.19
	star.height = 0.38
	star.radial_segments = 6
	star.rings = 3
	var star_mat := StandardMaterial3D.new()
	star_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	star_mat.albedo_color = Color("c2d7ff")
	star.material = star_mat
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = star
	batch.instance_count = 480
	var rng := RandomNumberGenerator.new()
	rng.seed = 7412
	for i in batch.instance_count:
		var az := rng.randf_range(0, TAU)
		var y := rng.randf_range(-1, 1)
		var p := Vector3(cos(az) * sqrt(1 - y * y), y, sin(az) * sqrt(1 - y * y))
		var scale := rng.randf_range(0.28, 1.0)
		batch.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * scale), p * 105.0))
	var stars := MultiMeshInstance3D.new()
	stars.multimesh = batch
	viewport.add_child(stars)
	for i in PLANETS.NAMES.size():
		var body := MeshInstance3D.new()
		body.position = _center(i)
		var sphere := SphereMesh.new()
		sphere.radius = RADII[i]
		sphere.height = RADII[i] * 2.0
		var shader := Shader.new()
		shader.code = """
shader_type spatial;
uniform vec4 base_color : source_color;
uniform int planet_index;
void fragment() {
	vec3 p = normalize(vec3(cos(UV.x*6.283)*sin(UV.y*3.1416),cos(UV.y*3.1416),sin(UV.x*6.283)*sin(UV.y*3.1416)));
	float cloud = sin(p.x*11.0+sin(p.z*15.0)*2.1)*cos(p.y*18.0+sin(p.x*12.0));
	float bands = sin(p.y*44.0+cloud*0.9);
	vec3 c = base_color.rgb*(0.84+cloud*0.13+bands*0.07);
	if (planet_index == 2) {
		c = mix(base_color.rgb, vec3(0.20,0.42,0.21), smoothstep(0.06,0.3,cloud+sin(p.z*12.0+p.y*7.0)*0.45));
		c = mix(c, vec3(0.90,0.95,1.0),smoothstep(0.48,0.78,cloud*0.66+pow(abs(p.y),8.0)));
	}
	if (planet_index == 4 || planet_index == 5) { c = base_color.rgb*(0.87+bands*0.13+cloud*0.08); }
	ALBEDO = c; ROUGHNESS = 0.94;
}"""
		var material := ShaderMaterial.new()
		material.shader = shader
		material.set_shader_parameter("base_color", Color(PLANETS.COLORS[i]))
		material.set_shader_parameter("planet_index", i)
		if i == EARTH:
			sphere.radial_segments = 96
			sphere.rings = 48
			var globe := ShaderMaterial.new()
			globe.shader = EARTH_SHADER
			globe.set_shader_parameter("earth_map", EARTH_IMAGE)
			sphere.material = globe
			# Put Africa and Europe in the opening view with the sun at left.
			body.rotation.y = -PI * 1.10
		else:
			sphere.material = material
		body.mesh = sphere
		bodies.append(body)
		viewport.add_child(body)
		if i == 5:
			var rings := MeshInstance3D.new()
			var shape := TorusMesh.new()
			shape.inner_radius = RADII[i] * 1.28
			shape.outer_radius = RADII[i] * 1.95
			var mat := StandardMaterial3D.new()
			mat.albedo_color = Color("c7ae83")
			mat.roughness = 1.0
			shape.material = mat
			rings.mesh = shape
			rings.scale.y = 0.035
			rings.rotation.z = deg_to_rad(20)
			body.add_child(rings)
	camera = Camera3D.new()
	camera.fov = 43.0
	camera.far = 230.0
	viewport.add_child(camera)
	camera.current = true

func select_planet(index: int) -> void:
	if index < 0 or index >= PLANETS.NAMES.size() or book_visible or is_instance_valid(gravity_lab):
		return
	planet = index
	looking_home = false
	zoom = 1.0
	azimuth = 0.28
	elevation = 0.2
	earth_lesson.visible = planet == EARTH
	stage_tag.text = "MISSION 01  /  ERDE · TAG UND NACHT" if planet == EARTH else "PLANETENREISE  /  " + PLANETS.NAMES[index].to_upper()
	_refresh_bodies()
	_refresh_earth_explanation()
	title_label.text = "Weltall · " + PLANETS.NAMES[index]
	fact_label.text = "%s Mio. km von der Sonne · Darstellung nicht maßstabsgetreu\n%s" % [
		str(PLANETS.DISTANCES[index]).replace(".", ","), PLANETS.FACTS[index]]
	if index == EARTH:
		fact_label.text += "\nErdkarte: NASA / Reto Stöckli und Robert Simmon"
	spotlight_button.text = "Film ansehen" if planet in [EARTH, SATURN] else "Filme"
	home_button.disabled = planet == EARTH
	home_button.text = "Zur Erde schauen"
	for i in planet_buttons.size():
		planet_buttons[i].set_pressed_no_signal(i == index)
	_aim_camera()

func _refresh_bodies() -> void:
	for i in bodies.size():
		bodies[i].visible = (i == EARTH) if planet == EARTH or looking_home else (i == planet)

func _refresh_earth_explanation() -> void:
	var count := int(earth_seen_day) + int(earth_seen_night)
	if count == 2:
		earth_explanation.text = "2/2 · Die Erde dreht sich. Ein Ort wandert dabei von der Tagseite zur Nachtseite und wieder zurück."
	else:
		earth_explanation.text = "%d/2 · Vergleiche beide Seiten. Dort, wo die Sonne hinscheint, ist Tag." % count

func _show_earth_side(day: bool) -> void:
	if planet != EARTH or book_visible or is_instance_valid(gravity_lab):
		return
	if intro and intro.is_running():
		intro.kill()
	azimuth = atan2(-0.49, 0.82) + (0.0 if day else PI)
	elevation = 0.22 if day else -0.22
	if day:
		earth_seen_day = true
	else:
		earth_seen_night = true
	_refresh_earth_explanation()
	_aim_camera()

func _aim_camera() -> void:
	if not is_instance_valid(camera):
		return
	var focus := EARTH if looking_home else planet
	var aspect := stage.size.x / maxf(stage.size.y, 1.0)
	var fit := 1.0 / clampf(aspect, 0.64, 1.0)
	var distance := float(RADII[focus]) * maxf(2.9, 3.95 * fit / zoom)
	var offset := Vector3(sin(azimuth) * cos(elevation), sin(elevation), cos(azimuth) * cos(elevation))
	var center := _center(focus)
	camera.position = center + offset * distance
	camera.look_at(center)

func set_zoom(delta: float) -> void:
	if book_visible or is_instance_valid(gravity_lab):
		return
	if intro and intro.is_running():
		intro.kill()
	zoom = clampf(zoom + delta, 0.68, 1.55)
	_aim_camera()

func toggle_earth_view() -> void:
	if planet == EARTH or book_visible or is_instance_valid(gravity_lab):
		return
	looking_home = not looking_home
	_refresh_bodies()
	home_button.text = "Zurück zu " + PLANETS.NAMES[planet] if looking_home else "Zur Erde schauen"
	_aim_camera()

func _orbit_input(event: InputEvent) -> void:
	if book_visible or is_instance_valid(gravity_lab):
		return
	if event is InputEventScreenTouch:
		if event.pressed and drag_index == -1:
			drag_index = event.index
		elif not event.pressed and event.index == drag_index:
			drag_index = -1
	elif event is InputEventScreenDrag and event.index == drag_index:
		_drag(event.relative)
	elif event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		_drag(event.relative)
	elif event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		set_zoom(0.12 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -0.12)

func _drag(relative: Vector2) -> void:
	if book_visible or is_instance_valid(gravity_lab):
		return
	if intro and intro.is_running():
		intro.kill()
	azimuth = fposmod(azimuth - relative.x * 0.008, TAU)
	elevation = clampf(elevation + relative.y * 0.01, -1.25, 1.25)
	_aim_camera()

func _open_planet_film() -> void:
	if is_instance_valid(gravity_lab):
		return
	if planet == EARTH:
		play_film("earth_day")
	elif planet == SATURN:
		play_film("saturn_rings")
	else:
		_show_films()

func _build_drawer(safe: Control) -> void:
	drawer = PanelContainer.new()
	drawer.name = "ResearchFilms"
	drawer.hide()
	safe.add_child(drawer)
	var box := VBoxContainer.new()
	drawer.add_child(box)
	var header := HBoxContainer.new()
	box.add_child(header)
	header.add_child(_button("Zurück zur Reise", close_films))
	film_title = Label.new()
	film_title.text = "Forschungsfilme"
	header.add_child(film_title)
	var row := HFlowContainer.new()
	box.add_child(row)
	row.add_child(_button("Tag und Nacht", play_film.bind("earth_day")))
	row.add_child(_button("Wasserkreislauf", play_film.bind("water_cycle")))
	row.add_child(_button("Saturns Ringe", play_film.bind("saturn_rings")))
	video = VideoStreamPlayer.new()
	video.name = "LocalResearchVideo"
	video.expand = true
	video.volume_db = 0.0 if bool(_launch_options().get("soundEnabled", true)) else -80.0
	var frame := AspectRatioContainer.new()
	frame.ratio = 16.0 / 9.0
	frame.stretch_mode = AspectRatioContainer.STRETCH_FIT
	frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	frame.custom_minimum_size.y = 92
	box.add_child(frame)
	frame.add_child(video)
	var caption_scroll := ScrollContainer.new()
	caption_scroll.custom_minimum_size.y = 57
	caption_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(caption_scroll)
	subtitle = Label.new()
	subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	subtitle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	caption_scroll.add_child(subtitle)
	video.finished.connect(_film_finished)
	var footer := HBoxContainer.new()
	box.add_child(footer)
	var pause := _button("Pause / weiter", func(): video.paused = not video.paused)
	footer.add_child(pause)
	footer.add_child(_button("Neu starten", _restart_film))

func _restart_film() -> void:
	if video.stream != null:
		video.stop()
		video.paused = false
		video.play()

func _show_films() -> void:
	book_visible = true
	drag_index = -1
	film_title.text = "Forschungsfilme"
	subtitle.text = "Wähle einen Film. Alle drei funktionieren ohne Internet."
	drawer.show()

func play_film(id: String) -> void:
	if not FILMS.has(id) or is_instance_valid(gravity_lab):
		return
	_show_films()
	video.stop()
	video.paused = false
	var item: Dictionary = FILMS[id]
	film_title.text = item.title
	var source := load(item.source) as VideoStream
	if source == null:
		subtitle.text = "Dieser Film konnte nicht geladen werden."
		return
	video.stream = source
	caption_cues = _captions_for(id)
	subtitle.text = ""
	video.play()

func _captions_for(id: String) -> Array:
	if id == "saturn_rings":
		# The original finished pilot already includes its own German captions.
		return []
	if id == "earth_day":
		return [[0.0, "Warum wird es nachts dunkel?"], [3.0, "Die Erde dreht sich."], [5.1, "Auf der Seite zur Sonne ist Tag."], [8.6, "Auf der anderen Seite ist Nacht."], [12.0, "Wenn sich dein Ort wieder zur Sonne dreht, geht die Sonne auf."]]
	return [[0.0, "Wie kommt Meerwasser in die Wolken?"], [3.0, "Die Sonne wärmt das Meer. Wasser verdunstet."], [7.6, "In kühler Luft entstehen winzige Tröpfchen."], [11.8, "Es regnet. Ein Teil des Wassers fließt zurück ins Meer."]]

func _process(_delta: float) -> void:
	if not book_visible or not video.is_playing():
		return
	for cue in caption_cues:
		if video.stream_position >= float(cue[0]):
			subtitle.text = cue[1]

func _film_finished() -> void:
	if book_visible:
		subtitle.text = "Fertig. Schau weiter im Weltall oder starte den Film noch einmal."

func close_films() -> void:
	video.stop()
	video.paused = false
	video.stream = null
	caption_cues.clear()
	book_visible = false
	drawer.hide()

func _launch_options() -> Dictionary:
	return get_node("/root/SceneRouter").launch_options

func open_gravity_lab() -> void:
	if book_visible or is_instance_valid(gravity_lab):
		return
	if intro and intro.is_running():
		intro.kill()
	drag_index = -1
	gravity_lab = gravity_lab_scene.instantiate()
	gravity_lab.reduce_motion = bool(_launch_options().get("reduceAnimations", false))
	gravity_lab.back_requested.connect(close_gravity_lab)
	viewport_update_mode = viewport.render_target_update_mode
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	prior_quit_on_back = get_tree().quit_on_go_back
	get_tree().quit_on_go_back = false
	map_page.hide()
	safe_area.add_child(gravity_lab)
	gravity_lab.back_button.grab_focus()

func close_gravity_lab() -> void:
	if not is_instance_valid(gravity_lab):
		return
	var lab := gravity_lab
	gravity_lab = null
	lab.hide()
	safe_area.remove_child(lab)
	lab.queue_free()
	map_page.show()
	viewport.render_target_update_mode = viewport_update_mode
	get_tree().quit_on_go_back = prior_quit_on_back
	mission_button.grab_focus()

func _unhandled_input(event: InputEvent) -> void:
	if is_instance_valid(gravity_lab) and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close_gravity_lab()

func return_to_menu() -> void:
	if is_instance_valid(gravity_lab):
		close_gravity_lab()
	elif book_visible:
		close_films()
	else:
		get_node("/root/SceneRouter").goto("home")

func _exit_tree() -> void:
	if is_instance_valid(gravity_lab):
		get_tree().quit_on_go_back = prior_quit_on_back

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_instance_valid(gravity_lab):
		close_gravity_lab()
	elif what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT] and is_instance_valid(video) and video.is_playing():
		video.paused = true
