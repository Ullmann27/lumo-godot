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
const FLIGHT := preload("res://scripts/learning/weltraum/space_flight.gd")
const RADII := FLIGHT.RADII
const COSMIC := preload("res://scripts/learning/weltraum/cosmic_flight.gd")
var flight := FLIGHT.new()
var atlas: PanelContainer
var hint: Label
var navigation: Label
var throttle: Button
var guided: Button
var sun: MeshInstance3D
var touches := {}
var press_origin := Vector2.ZERO
var moved := false
var reduced := false
var film_time := -1.0
var film_pose := Transform3D.IDENTITY
var tour_caption: Label
var close_tour: Button
var system_quit_before := true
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
var atlas_before_lab := false
var cosmic
var solar_nodes: Array[Node3D] = []
var solar_pose := Transform3D.IDENTITY
var scale_button: Button
var galactic_facts: Label
var saved_solar_mode := FLIGHT.Mode.ORBIT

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
	reduced = bool(_launch_options().get("reduceAnimations", false))
	system_quit_before = get_tree().quit_on_go_back
	get_tree().quit_on_go_back = false
	stage = SubViewportContainer.new()
	stage.name = "SpaceTouchView"
	stage.stretch = true
	screen.add_child(stage)
	screen.move_child(stage, 0)
	stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stage.gui_input.connect(_orbit_input)
	viewport = SubViewport.new()
	viewport.handle_input_locally = false
	viewport.own_world_3d = true
	viewport.msaa_3d = Viewport.MSAA_DISABLED
	stage.add_child(viewport)
	safe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map_page = VBoxContainer.new()
	map_page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	safe.add_child(map_page)
	var header := HBoxContainer.new()
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map_page.add_child(header)
	header.add_child(_button("Zurück", return_to_menu))
	title_label = UI.label("Erde", 22)
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_child(title_label)
	header.add_child(_button("Atlas", _toggle_atlas))
	var spacer := Control.new()
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map_page.add_child(spacer)
	tour_caption = UI.label("", 20, UI.GOLD)
	tour_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tour_caption.hide()
	map_page.add_child(tour_caption)
	close_tour = _button("Zurück zum Flug", _end_tour)
	close_tour.hide()
	map_page.add_child(close_tour)
	navigation = UI.label("", 18, UI.CYAN)
	navigation.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map_page.add_child(navigation)
	hint = UI.label("Wischen: umsehen · Schub halten: fliegen · Planet antippen: anfliegen", 15)
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map_page.add_child(hint)
	galactic_facts = UI.label("", 16)
	galactic_facts.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	galactic_facts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	galactic_facts.hide()
	map_page.add_child(galactic_facts)
	var deck := HFlowContainer.new()
	deck.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map_page.add_child(deck)
	throttle = _button("Schub", Callable())
	throttle.button_down.connect(_thrust_on)
	throttle.button_up.connect(func(): flight.thrust = false)
	deck.add_child(throttle)
	guided = _button("Kurs", _next_target)
	deck.add_child(guided)
	spotlight_button = _button("Film", _open_planet_film)
	deck.add_child(spotlight_button)
	scale_button = _button("Weiter ins All", _next_scale)
	deck.add_child(scale_button)
	atlas = PanelContainer.new()
	atlas.add_theme_stylebox_override("panel", UI.surface(Color("#0d192c"), Color("#344e65")))
	atlas.hide()
	safe.add_child(atlas)
	var scroll_page := ScrollContainer.new()
	scroll_page.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	atlas.add_child(scroll_page)
	var page := VBoxContainer.new()
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll_page.add_child(page)
	page.add_child(_button("Zurück zum Flug", _toggle_atlas))
	stage_tag = UI.label("", 19, UI.CYAN)
	page.add_child(stage_tag)
	_build_space()
	stage.resized.connect(_resize_camera)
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
		var choice := _button(PLANETS.NAMES[i], _atlas_destination.bind(i))
		choice.toggle_mode = true
		choice.name = "Planet" + str(i)
		row.add_child(choice)
		planet_buttons.append(choice)
	row.add_child(_button("Sonne", _atlas_destination.bind(FLIGHT.SUN_ID)))
	page.add_child(_button("Forschungsfilme", _show_films))
	_build_drawer(safe)
	select_planet(EARTH)
	_aim_camera()
	flight.mode = FLIGHT.Mode.ORBIT

func _toggle_atlas() -> void:
	if book_visible or is_instance_valid(gravity_lab) or film_time >= 0.0:
		return
	if cosmic.sector > 0:
		_set_scale(0)
	flight.thrust = false
	touches.clear()
	atlas.visible = not atlas.visible
	map_page.visible = not atlas.visible

func _atlas_destination(i: int) -> void:
	if atlas.visible:
		_toggle_atlas()
	select_planet(i)

func _next_target() -> void:
	select_planet((flight.target + 1) % 9)

func _thrust_on() -> void:
	if not _flight_open():
		return
	flight.steer(camera, Vector2.ZERO)
	flight.thrust = true

func _flight_open() -> bool:
	return not book_visible and not atlas.visible and not is_instance_valid(gravity_lab) and film_time < 0.0

func _resize_camera() -> void:
	if is_instance_valid(camera) and flight.mode == FLIGHT.Mode.ORBIT:
		_aim_camera()

func _button(label: String, action: Callable) -> Button:
	var button := UI.button(label, action if action.is_valid() else func(): pass)
	button.custom_minimum_size.x = 48
	return button

func _center(i: int) -> Vector3:
	return flight.center(i)

func _build_space() -> void:
	var environment_node := WorldEnvironment.new()
	var dark_space := Color("#060918")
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
	star_mat.vertex_color_use_as_albedo = true
	star.material = star_mat
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = star
	batch.use_colors = true
	batch.instance_count = 1500
	var rng := RandomNumberGenerator.new()
	rng.seed = 7412
	for i in batch.instance_count:
		var az := rng.randf_range(0, TAU)
		var y := rng.randf_range(-1, 1)
		var p := Vector3(cos(az) * sqrt(1 - y * y), y, sin(az) * sqrt(1 - y * y))
		var scale := rng.randf_range(0.48, 2.7)
		batch.set_instance_color(i, Color("bed6ff").lerp(Color("ffe3b5"), rng.randf()))
		batch.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * scale), p * rng.randf_range(275.0, 330.0)))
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
render_mode unshaded;
uniform vec4 base_color : source_color;
uniform int planet_index;
uniform vec3 solar_direction;
varying vec3 world_normal;
void vertex() { world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL); }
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
	float sunlight = smoothstep(-0.20, 0.76, dot(normalize(world_normal), solar_direction));
	ALBEDO = c * mix(0.11, 1.08, sunlight);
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
			globe.set_shader_parameter("sun_direction", (FLIGHT.SUN - _center(EARTH)).normalized())
			sphere.material = globe
			# Put Africa and Europe in the opening view with the sun at left.
			body.rotation.y = -PI * 1.10
		else:
			sphere.material = material
		body.mesh = sphere
		bodies.append(body)
		solar_nodes.append(body)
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
	sun = MeshInstance3D.new()
	sun.name = "Sonne"
	sun.position = FLIGHT.SUN
	var solar_mesh := SphereMesh.new()
	solar_mesh.radius = FLIGHT.SUN_RADIUS
	solar_mesh.height = FLIGHT.SUN_RADIUS * 2.0
	var solar_material := StandardMaterial3D.new()
	solar_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	solar_material.albedo_color = Color("#ffe7a2")
	solar_mesh.material = solar_material
	sun.mesh = solar_mesh
	viewport.add_child(sun)
	solar_nodes.append(sun)
	for i in bodies.size():
		bodies[i].name = PLANETS.NAMES[i]
		if i != EARTH:
			var surface := bodies[i].mesh.surface_get_material(0) as ShaderMaterial
			surface.set_shader_parameter("solar_direction", (FLIGHT.SUN - _center(i)).normalized())
	_add_orbits()
	cosmic = COSMIC.new()
	viewport.add_child(cosmic)
	camera = Camera3D.new()
	camera.fov = 43.0
	camera.far = 620.0
	viewport.add_child(camera)
	camera.current = true

func _add_orbits() -> void:
	var tracks := ImmediateMesh.new()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color("#23364b")
	tracks.surface_begin(Mesh.PRIMITIVE_LINES, mat)
	for point: Vector3 in FLIGHT.CENTERS:
		var radial := point - FLIGHT.SUN
		for j in 112:
			for k in [j, j + 1]:
				var angle: float = TAU * k / 112.0
				tracks.surface_add_vertex(FLIGHT.SUN + radial.rotated(Vector3.UP, angle))
	tracks.surface_end()
	var paths := MeshInstance3D.new()
	paths.mesh = tracks
	solar_nodes.append(paths)
	viewport.add_child(paths)

func select_planet(index: int) -> void:
	if index < 0 or index > FLIGHT.SUN_ID or book_visible or is_instance_valid(gravity_lab):
		return
	planet = index
	var world_name := _name_for(index)
	looking_home = false
	zoom = 1.0
	azimuth = 0.28
	elevation = 0.2
	earth_lesson.visible = planet == EARTH
	stage_tag.text = "MISSION 01  /  ERDE · TAG UND NACHT" if planet == EARTH else "PLANETENREISE  /  " + world_name.to_upper()
	_refresh_bodies()
	_refresh_earth_explanation()
	title_label.text = world_name
	if index == FLIGHT.SUN_ID:
		fact_label.text = "Die Sonne ist unser Stern. Größen vergrößert, Abstände verkürzt."
	else:
		fact_label.text = "%s Mio. km von der Sonne · Größen vergrößert, Abstände verkürzt.\n%s" % [
			str(PLANETS.DISTANCES[index]).replace(".", ","), PLANETS.FACTS[index]]
	if index == EARTH:
		fact_label.text += "\nErdkarte: NASA / Reto Stöckli und Robert Simmon"
	spotlight_button.text = "Film" if planet in [EARTH, SATURN] else "3D-Clip"
	home_button.disabled = planet == EARTH
	home_button.text = "Zur Erde schauen"
	for i in planet_buttons.size():
		planet_buttons[i].set_pressed_no_signal(i == index)
	flight.begin(camera, index, _orbit_offset(index), reduced)
	guided.text = "Kurs · " + _name_for((index + 1) % 9)
	_update_navigation()

func _name_for(index: int) -> String:
	return "Sonne" if index == FLIGHT.SUN_ID else PLANETS.NAMES[index]

func _refresh_bodies() -> void:
	for body in bodies:
		body.show()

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
	var light_dir := (FLIGHT.SUN - _center(EARTH)).normalized()
	azimuth = atan2(light_dir.x, light_dir.z) + (0.0 if day else PI)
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
	camera.position = _center(focus) + _orbit_offset(focus)
	camera.look_at(_center(focus))
	flight.mode = FLIGHT.Mode.ORBIT

func _orbit_offset(focus: int) -> Vector3:
	var aspect := stage.size.x / maxf(stage.size.y, 1.0)
	var fit := 1.0 / clampf(aspect, 0.75, 1.0)
	var distance := flight.radius(focus) * maxf(2.95, 3.95 * fit / zoom)
	return Vector3(sin(azimuth) * cos(elevation), sin(elevation), cos(azimuth) * cos(elevation)) * distance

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
	if not _flight_open():
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			if touches.is_empty():
				press_origin = event.position
				moved = false
			else:
				moved = true
			touches[event.index] = event.position
		else:
			if touches.has(event.index) and touches.size() == 1 and not moved:
				_pick_body(event.position)
			touches.erase(event.index)
	elif event is InputEventScreenDrag and touches.has(event.index):
		var before: Vector2 = touches[event.index]
		touches[event.index] = event.position
		if touches.size() == 2:
			var other: Vector2 = touches.values()[1 if touches.keys()[0] == event.index else 0]
			if flight.mode == FLIGHT.Mode.ORBIT:
				set_zoom((event.position.distance_to(other) - before.distance_to(other)) * 0.005)
		else:
			moved = moved or event.position.distance_to(press_origin) > 8.0
			_drag(event.relative)
	elif event is InputEventMouseMotion and event.device != InputEvent.DEVICE_ID_EMULATION and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		moved = moved or event.position.distance_to(press_origin) > 8.0
		_drag(event.relative)
	elif event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				press_origin = event.position
				moved = false
			elif not moved:
				_pick_body(event.position)
		elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			set_zoom(0.12 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -0.12)

func _pick_body(pixel: Vector2) -> void:
	if cosmic.sector > 0:
		galactic_facts.text = cosmic.scan(camera.position)
		return
	var ray := camera.project_ray_normal(pixel)
	var nearest := INF
	var selected := -1
	for i in 9:
		var offset := _center(i) - camera.position
		var forward := offset.dot(ray)
		if forward <= 0.0 or forward >= nearest:
			continue
		var radius := maxf(flight.radius(i), forward * 0.037)
		if (offset - ray * forward).length() <= radius:
			selected = i
			nearest = forward
	if selected >= 0:
		select_planet(selected)

func _drag(relative: Vector2) -> void:
	if book_visible or is_instance_valid(gravity_lab):
		return
	if intro and intro.is_running():
		intro.kill()
	if flight.mode != FLIGHT.Mode.ORBIT:
		flight.steer(camera, relative)
		return
	azimuth = fposmod(azimuth - relative.x * 0.008, TAU)
	elevation = clampf(elevation + relative.y * 0.01, -1.25, 1.25)
	_aim_camera()

func _open_planet_film() -> void:
	if cosmic.sector > 0:
		galactic_facts.text = cosmic.scan(camera.position)
		return
	if is_instance_valid(gravity_lab):
		return
	if planet == EARTH:
		play_film("earth_day")
	elif planet == SATURN:
		play_film("saturn_rings")
	else:
		_start_tour()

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
	flight.thrust = false
	touches.clear()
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

func _next_scale() -> void:
	if _flight_open():
		_set_scale((cosmic.sector + 1) % COSMIC.TITLES.size())

func _set_scale(next: int) -> void:
	if next == cosmic.sector:
		return
	if cosmic.sector == 0:
		solar_pose = camera.transform
		saved_solar_mode = FLIGHT.Mode.ORBIT if flight.mode == FLIGHT.Mode.ORBIT else FLIGHT.Mode.FREE
	cosmic.set_sector(next)
	flight.thrust = false
	flight.speed = 0.0
	touches.clear()
	for node in solar_nodes:
		node.visible = next == 0
	guided.visible = next == 0
	galactic_facts.visible = next > 0
	if next == 0:
		camera.transform = solar_pose
		flight.mode = saved_solar_mode
		title_label.text = _name_for(planet)
		scale_button.text = "Weiter ins All"
		spotlight_button.text = "Film" if planet in [EARTH, SATURN] else "3D-Clip"
		hint.text = "Wischen: umsehen · Schub halten: fliegen · Planet antippen: anfliegen"
	else:
		camera.position = Vector3(0, 22, 38)
		camera.look_at(Vector3(0, -3, -28))
		flight.mode = FLIGHT.Mode.ORBIT
		flight.steer(camera, Vector2.ZERO)
		title_label.text = COSMIC.TITLES[next]
		scale_button.text = "Ins tiefe All" if next == 1 else "Zum Sonnensystem"
		spotlight_button.text = "Scannen"
		spotlight_button.disabled = false
		galactic_facts.text = cosmic.scan(camera.position)
		hint.text = "Wischen und Schub halten · Maßstab gewechselt · Modell, keine Sternkarte"

func _step_cosmic(delta: float) -> void:
	flight.speed = move_toward(flight.speed, (18.0 if reduced else 48.0) if flight.thrust else 0.0, delta * (24.0 if flight.thrust else 36.0))
	camera.position = (camera.position - camera.basis.z * flight.speed * delta).limit_length(225.0)
	navigation.text = "%s  ·  %d %% Schub" % [COSMIC.TITLES[cosmic.sector], roundi(flight.speed / (18.0 if reduced else 48.0) * 100.0)]

func _update_navigation() -> void:
	var distance := camera.position.distance_to(_center(planet))
	if flight.mode == FLIGHT.Mode.FREE:
		navigation.text = "Freiflug   ·   %d %% Schub   ·   %s" % [roundi(flight.speed / (10.0 if reduced else 27.0) * 100.0), _name_for(planet)]
	elif flight.mode == FLIGHT.Mode.APPROACH:
		navigation.text = "Anflug auf " + _name_for(planet)
	else:
		navigation.text = "Umlaufbahn   ·   " + _name_for(planet)
	spotlight_button.disabled = flight.mode == FLIGHT.Mode.APPROACH or distance > flight.radius(planet) * 8.0
	if flight.mode == FLIGHT.Mode.FREE:
		var nearest := -1
		var best := INF
		for i in 9:
			var d := camera.position.distance_to(_center(i)) / flight.radius(i)
			if d < 6.0 and d < best:
				nearest = i
				best = d
		if nearest >= 0 and nearest != planet:
			planet = nearest
			flight.target = nearest
			title_label.text = _name_for(nearest)
			guided.text = "Kurs · " + _name_for((nearest + 1) % 9)
			spotlight_button.text = "Film" if nearest in [EARTH, SATURN] else "3D-Clip"
			spotlight_button.disabled = false

func _start_tour() -> void:
	# Authored in-engine shorts use the actual planet mesh. No provider or recorded voice.
	film_pose = camera.transform
	film_time = 0.0
	flight.thrust = false
	tour_caption.show()
	close_tour.show()
	for control in [navigation, hint, throttle, guided, spotlight_button]:
		control.hide()
	_play_tour_frame()

func _play_tour_frame() -> void:
	var q := ["Woher kommen Merkurs Mulden?", "Was verdeckt den Boden der Venus?", "", "Warum ist Mars rot?",
		"Was zieht dort in Streifen vorbei?", "", "Was ist an der Drehachse besonders?", "Wie bewegt sich Neptuns Atmosphäre?", "Woher kommt das Licht der Planeten?"]
	var fact := "Die Sonne erzeugt Licht. Die Planeten werfen einen Teil davon zurück." if planet == FLIGHT.SUN_ID else str(PLANETS.FACTS[planet])
	tour_caption.text = q[planet] if film_time < 2.8 else fact
	var angle := 0.5 if reduced else lerpf(0.4, 1.9, smoothstep(0.0, 8.0, film_time))
	var offset := Vector3(sin(angle), 0.22, cos(angle)).normalized() * flight.radius(planet) * 3.8
	camera.position = _center(planet) + offset
	camera.look_at(_center(planet))

func _end_tour() -> void:
	film_time = -1.0
	camera.transform = film_pose
	tour_caption.hide()
	close_tour.hide()
	for control in [navigation, hint, throttle, guided, spotlight_button]:
		control.show()

func _process(delta: float) -> void:
	if not is_instance_valid(camera) or is_instance_valid(gravity_lab) or atlas.visible and not book_visible:
		return
	if not book_visible:
		if not reduced:
			for i in bodies.size():
				bodies[i].rotate_object_local(Vector3.UP, delta * (-0.045 if i in [1, 6] else 0.065))
		if film_time >= 0.0:
			film_time += delta
			if film_time >= 10.0:
				_end_tour()
			else:
				_play_tour_frame()
		else:
			if cosmic.sector > 0:
				_step_cosmic(minf(delta, 0.05))
			else:
				flight.step(camera, minf(delta, 0.05), reduced)
				if flight.mode == FLIGHT.Mode.FREE and camera.position.length() >= 208.0 and flight.thrust:
					_set_scale(1)
				else:
					_update_navigation()
		return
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
	atlas_before_lab = atlas.visible
	prior_quit_on_back = get_tree().quit_on_go_back
	get_tree().quit_on_go_back = false
	atlas.hide()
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
	atlas.visible = atlas_before_lab
	map_page.visible = not atlas_before_lab
	viewport.render_target_update_mode = viewport_update_mode
	get_tree().quit_on_go_back = prior_quit_on_back
	if atlas_before_lab:
		mission_button.grab_focus()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		return_to_menu()

func return_to_menu() -> void:
	if is_instance_valid(gravity_lab):
		close_gravity_lab()
	elif book_visible:
		close_films()
	elif film_time >= 0.0:
		_end_tour()
	elif atlas.visible:
		_toggle_atlas()
	elif cosmic.sector > 0:
		_set_scale(0)
	else:
		get_node("/root/SceneRouter").goto("home")

func _exit_tree() -> void:
	get_tree().quit_on_go_back = system_quit_before

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_node_ready():
		return_to_menu()
	elif what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT] and is_node_ready():
		flight.thrust = false
		flight.speed = 0.0
		touches.clear()
		if video.is_playing():
			video.paused = true
