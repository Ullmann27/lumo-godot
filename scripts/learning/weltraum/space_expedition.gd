extends Node3D

const SPACE_AUDIO := preload("res://scripts/learning/weltraum/space_audio.gd")
const SPACE_QUALITY := preload("res://scripts/learning/weltraum/space_quality.gd")
var space_quality := SPACE_QUALITY.new()
var _flight_audio: Node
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
const SMALL_BODIES := preload("res://scripts/learning/weltraum/space_small_bodies.gd")
const RADII := FLIGHT.RADII
const COSMIC := preload("res://scripts/learning/weltraum/cosmic_flight.gd")
const FRAME := preload("res://scripts/learning/weltraum/cockpit_frame.gd")
const BEACON_DEAD_ZONE := deg_to_rad(7.0)
const BEACON_REVERSE_ANGLE := deg_to_rad(155.0)
const FLIGHT_HINT := "Pfeile: Kurs · Wischen: Rundumblick · Seitlich oder hoch/runter schweben"
const THRUST_KEYS := [KEY_W, KEY_S, KEY_A, KEY_D, KEY_R, KEY_F]
const STEER_KEYS := [KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN, KEY_Q, KEY_E, KEY_SPACE]
var flight := FLIGHT.new()
var cockpit
var launch := VideoStreamPlayer.new()
var launch_last_frame := TextureRect.new()
var launch_blend: Tween
const COCKPIT_BLEND_SECONDS := 0.5
const WINDOW_POSE := Transform3D(Basis.IDENTITY, Vector3(0, 0.57, 6.27))
const WINDOW_VERTICAL_FOV := 43.0
const ARRIVAL_SECONDS := 5.7
const ARRIVAL_FROM := Transform3D(Basis.IDENTITY, Vector3(-0.23, 0.57, 6.45))
var arrival_clock := -1.0
var arrival_overlay: VBoxContainer
var arrival_text: Label
var arrival_progress: ProgressBar
var arrival_skip: Button
const ASCENT_STREAM_PATH := "res://assets/learning/weltraum/startfilm.ogv"
const ASCENT_LAST_FRAME_PATH := "res://assets/learning/weltraum/startfilm_end.webp"
var orbit_paths: MeshInstance3D
var flight_meter: ProgressBar
var launch_completed := false
var launch_pose := Transform3D.IDENTITY
var heading_controls := {}
var held_directions := {}
var motion_buttons := {}
var held_motion := {}
var roll_buttons := {}
var held_roll := {}
var held_keys := {}
var speed_button: Button
var fingers := {}
var brake: Button
var steering_pad: HBoxContainer
var flight_controls: HFlowContainer
var cockpit_deck: PanelContainer
var beacon_row: HBoxContainer
var beacon_button: Button
var beacon_label: Label
var beacon_target := EARTH
var solar_heading := Basis.IDENTITY
var solar_camera_look := Basis.IDENTITY
var solar_origin := Vector3.ZERO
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
var celestial_readout: Label
var celestial_scroll: ScrollContainer
var solar_target_buttons: Array[Button] = []
var saved_solar_mode := FLIGHT.Mode.ORBIT

func _ready() -> void:
	_flight_audio = SPACE_AUDIO.new()
	_flight_audio.name = "SpaceAudio"
	add_child(_flight_audio)
	_flight_audio.set_host_sound_enabled(_host_sound_enabled())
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
	safe_area = safe
	# Physical insets must be converted again when the Fold changes viewport.
	# Do not multiply fallback insets against a tiny bootstrap window.
	get_viewport().size_changed.connect(_refresh_expedition_safe_area, CONNECT_DEFERRED)
	_refresh_expedition_safe_area()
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
	cockpit = FRAME.new()
	cockpit.calm = reduced
	screen.add_child(cockpit)
	screen.move_child(cockpit, 1)
	cockpit.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cockpit.hide()
	screen.add_child(launch)
	screen.move_child(launch, 1)
	launch.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	launch.expand = true
	launch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.add_child(launch_last_frame)
	screen.move_child(launch_last_frame, 2)
	launch_last_frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	launch_last_frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	launch_last_frame.stretch_mode = TextureRect.STRETCH_SCALE
	launch_last_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	launch_last_frame.hide()
	launch.finished.connect(_complete_launch)
	launch.hide()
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
	var instruments := HBoxContainer.new()
	instruments.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map_page.add_child(instruments)
	navigation = UI.label("", 18, UI.CYAN)
	navigation.mouse_filter = Control.MOUSE_FILTER_IGNORE
	navigation.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	navigation.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	navigation.tooltip_text = "Abstand zur Oberfläche in Modelleinheiten (ME), keine echten Kilometer."
	instruments.add_child(navigation)
	flight_meter = ProgressBar.new()
	flight_meter.name = "CockpitSpeedMeter"
	flight_meter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flight_meter.tooltip_text = "Tempo im Modell; keine echte Fluggeschwindigkeit"
	flight_meter.custom_minimum_size = Vector2(90, 12)
	flight_meter.max_value = 100.0
	flight_meter.show_percentage = false
	flight_meter.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	flight_meter.add_theme_stylebox_override("background", UI.surface(Color("#101e30"), Color("#335568"), 5, 0))
	flight_meter.add_theme_stylebox_override("fill", UI.surface(Color("#83eaea"), Color("#b5faff"), 5, 0))
	instruments.add_child(flight_meter)
	beacon_row = HBoxContainer.new()
	beacon_row.name = "CockpitBearing"
	beacon_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	beacon_row.add_theme_constant_override("separation", 10)
	map_page.add_child(beacon_row)
	beacon_button = _button("Peilziel", _cycle_beacon)
	beacon_button.tooltip_text = "Nächstes Peilziel wählen. Das Schiff bleibt auf seinem Kurs."
	beacon_row.add_child(beacon_button)
	beacon_label = UI.label("", 16, UI.CYAN)
	beacon_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	beacon_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	beacon_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	beacon_label.custom_minimum_size.y = ceilf(beacon_label.get_theme_font("font").get_height(16))
	beacon_row.add_child(beacon_label)
	beacon_row.hide()
	hint = UI.label(FLIGHT_HINT, 15)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map_page.add_child(hint)
	galactic_facts = UI.label("", 16)
	galactic_facts.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	galactic_facts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	galactic_facts.hide()
	map_page.add_child(galactic_facts)
	celestial_scroll = ScrollContainer.new()
	celestial_scroll.name = "SolarFieldNotes"
	celestial_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	celestial_scroll.custom_minimum_size.y = 90.0
	celestial_scroll.add_theme_stylebox_override("panel", UI.surface(Color("#ec102234"), Color("#456c7e"), 12, 8))
	map_page.add_child(celestial_scroll)
	celestial_readout = UI.label("", 16)
	celestial_readout.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	celestial_readout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	celestial_readout.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	celestial_scroll.add_child(celestial_readout)
	_set_celestial_open(false)
	cockpit_deck = PanelContainer.new()
	cockpit_deck.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cockpit_deck.add_theme_stylebox_override("panel", UI.surface(Color("#ec102234"), Color("#456c7e"), 12, 8))
	map_page.add_child(cockpit_deck)
	var deck := HFlowContainer.new()
	deck.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cockpit_deck.add_child(deck)
	flight_controls = deck
	steering_pad = HBoxContainer.new()
	steering_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	deck.add_child(steering_pad)
	_add_steer_button("←", "Kurs links", Vector2(-1, 0))
	_add_steer_button("↑", "Kurs hoch", Vector2(0, -1))
	_add_steer_button("↓", "Kurs runter", Vector2(0, 1))
	_add_steer_button("→", "Kurs rechts", Vector2(1, 0))
	var drift_pad := HBoxContainer.new()
	drift_pad.name = "SchwebePad"
	drift_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	deck.add_child(drift_pad)
	_add_motion_button(drift_pad, "↤", "Seitlich nach links", Vector3.LEFT)
	_add_motion_button(drift_pad, "⇈", "Nach oben schweben", Vector3.UP)
	_add_motion_button(drift_pad, "⇊", "Nach unten schweben", Vector3.DOWN)
	_add_motion_button(drift_pad, "↦", "Seitlich nach rechts", Vector3.RIGHT)
	var roll_pad := HBoxContainer.new()
	roll_pad.name = "RollenPad"
	roll_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	deck.add_child(roll_pad)
	_add_roll_button(roll_pad, "⟲", "Nach links rollen", -1.0)
	_add_roll_button(roll_pad, "⟳", "Nach rechts rollen", 1.0)
	throttle = _button("Schub", Callable())
	throttle.button_down.connect(_thrust_on)
	throttle.button_up.connect(func(): flight.thrust = false)
	deck.add_child(throttle)
	_add_motion_button(deck, "Rückwärts", "Rückwärts fliegen", Vector3.BACK)
	brake = _button("Bremse", Callable())
	brake.button_down.connect(_brake_on)
	brake.button_up.connect(func(): flight.braking = false)
	deck.add_child(brake)
	speed_button = _button("Tempo II", _cycle_speed)
	speed_button.name = "CockpitSpeedGrade"
	speed_button.tooltip_text = "I: Nahflug, II: Erkundung, III: weite Reise"
	deck.add_child(speed_button)
	deck.add_child(_button("Blick zentrieren", _center_cockpit_look))
	guided = _button("Autopilot", _toggle_autopilot)
	guided.name = "ExpeditionAutopilot"
	guided.tooltip_text = "Nur auf Wunsch automatisch zum Peilziel fliegen. Manuelle Eingaben schalten ihn sofort aus."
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
		solar_target_buttons.append(choice)
	var small_targets := HFlowContainer.new()
	small_targets.name = "WeitereHimmelskoerper"
	page.add_child(small_targets)
	for id in range(FLIGHT.SUN_ID, FLIGHT.BODY_COUNT):
		var label := _name_for(id) + (" · Hauptgürtel" if id == FLIGHT.VESTA_ID else "")
		var choice := _button(label, _atlas_destination.bind(id))
		choice.toggle_mode = true
		choice.name = "SolarDestination" + str(id)
		small_targets.add_child(choice)
		solar_target_buttons.append(choice)
	page.add_child(_button("Forschungsfilme", _show_films))
	var sources: String = viewport.get_node("AstronomischerSternhimmel").get_meta("source_credit")
	var credit := UI.label(sources, 13, UI.MUTED)
	credit.name = "AstronomySourceCredits"
	credit.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	page.add_child(credit)
	if ResourceLoader.exists(ASCENT_STREAM_PATH, "VideoStream") and ResourceLoader.exists(ASCENT_LAST_FRAME_PATH, "Texture2D"):
		page.add_child(_button("Startfilm ansehen", _play_optional_ascent))
	_build_drawer(safe)
	_build_arrival(safe)
	select_planet(EARTH)
	_start_in_cockpit()
	space_quality.attach(solar_nodes)
	var graphics := get_node_or_null("/root/PerformanceManager")
	var choice := String(graphics.get_profile_name()) if graphics != null else "medium"
	_apply_space_quality(choice)
	var bus := get_node_or_null("/root/EventBus")
	if bus != null:
		bus.connect("quality_profile_changed", _apply_space_quality)

func _start_in_cockpit() -> void:
	# Even when an authored ascent is available, the child chooses it from the
	# Atlas. The default opening always reveals the interactive 3D cockpit.
	if reduced:
		_prepare_window_view(WINDOW_POSE)
		_update_navigation()
		return
	_prepare_window_view(ARRIVAL_FROM)
	arrival_clock = 0.0
	map_page.hide()
	arrival_overlay.show()
	arrival_skip.grab_focus()
	_step_arrival(0.0)

func _play_optional_ascent() -> void:
	if not atlas.visible or book_visible or launch_completed or is_instance_valid(gravity_lab):
		return
	var clip := load(ASCENT_STREAM_PATH) as VideoStream
	var ending := load(ASCENT_LAST_FRAME_PATH) as Texture2D
	if clip == null or ending == null:
		return
	_toggle_atlas()
	# The authored last frame is registered to Earth, not a random saved pose.
	# Treat this as a film lesson unless the ship is still aligned at liftoff.
	if camera.transform.is_equal_approx(WINDOW_POSE) and flight.origin.is_zero_approx():
		begin_launch_preview(clip, WINDOW_POSE, ending)
	else:
		video.stream = clip
		video.volume_db = 0.0 if _host_sound_enabled() else -80.0
		film_title.text = "Startfilm"
		subtitle.text = ""
		caption_cues.clear()
		_release_flight_inputs()
		book_visible = true
		drawer.show()
		video.play()

func _build_arrival(parent: Control) -> void:
	arrival_overlay = VBoxContainer.new()
	arrival_overlay.name = "CockpitArrival"
	arrival_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(arrival_overlay)
	var pad := Control.new()
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.size_flags_vertical = Control.SIZE_EXPAND_FILL
	arrival_overlay.add_child(pad)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UI.surface(Color("#ec102234"), Color("#456c7e"), 12, 12))
	arrival_overlay.add_child(panel)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 6)
	panel.add_child(content)
	arrival_text = UI.label("", 18, UI.CYAN)
	content.add_child(arrival_text)
	arrival_progress = ProgressBar.new()
	arrival_progress.custom_minimum_size.y = 8.0
	arrival_progress.show_percentage = false
	arrival_progress.max_value = ARRIVAL_SECONDS
	content.add_child(arrival_progress)
	arrival_skip = UI.button("Direkt losfliegen", _finish_arrival)
	content.add_child(arrival_skip)
	arrival_overlay.hide()

func _step_arrival(delta: float) -> void:
	arrival_clock = minf(arrival_clock + delta, ARRIVAL_SECONDS)
	var eased := smoothstep(0.0, ARRIVAL_SECONDS, arrival_clock)
	camera.position = ARRIVAL_FROM.origin.lerp(WINDOW_POSE.origin, eased)
	arrival_progress.value = arrival_clock
	arrival_text.text = "ERDE · Du übernimmst gleich (%d)" % maxi(1, ceili(ARRIVAL_SECONDS - arrival_clock))
	if arrival_clock >= ARRIVAL_SECONDS:
		_finish_arrival()

func _finish_arrival() -> void:
	if arrival_clock < 0.0:
		return
	arrival_clock = -1.0
	arrival_overlay.hide()
	camera.transform = WINDOW_POSE
	map_page.show()
	throttle.grab_focus()
	cockpit.active = true
	cockpit.queue_redraw()
	_update_navigation()

func _prepare_window_view(pose: Transform3D) -> void:
	_release_flight_inputs()
	camera.transform = pose
	flight.mode = FLIGHT.Mode.ORBIT
	flight.enter_free(camera)
	flight.speed = 0.0
	cockpit.show()
	orbit_paths.hide()

func _toggle_atlas() -> void:
	if book_visible or is_instance_valid(gravity_lab) or film_time >= 0.0:
		return
	if cosmic.sector > 0:
		_set_scale(0)
	_release_flight_inputs()
	atlas.visible = not atlas.visible
	map_page.visible = not atlas.visible
	orbit_paths.visible = atlas.visible
	_update_beacon()

func _atlas_destination(i: int) -> void:
	if i < 0 or i >= FLIGHT.BODY_COUNT or book_visible or is_instance_valid(gravity_lab):
		return
	if atlas.visible:
		_toggle_atlas()
	_set_beacon_target(i)

func _set_beacon_target(i: int) -> void:
	if i != beacon_target and is_instance_valid(_flight_audio) and _flight_open():
		_flight_audio.set_flight_active(true)
		_flight_audio.play_nav_cue()
	beacon_target = i
	for n in solar_target_buttons.size():
		solar_target_buttons[n].set_pressed_no_signal(n == i)
	_update_navigation()

func _toggle_autopilot() -> void:
	if not _flight_open() or cosmic.sector > 0:
		return
	if flight.mode == FLIGHT.Mode.APPROACH:
		flight.enter_free(camera)
		flight.stop_motion()
		_update_navigation()
	elif beacon_target >= 0:
		select_planet(beacon_target)

func _cycle_speed() -> void:
	if not _flight_open():
		return
	flight.speed_grade = (flight.speed_grade + 1) % 3
	speed_button.text = ["Tempo I", "Tempo II", "Tempo III"][flight.speed_grade]

func _thrust_on() -> void:
	if not _flight_open():
		return
	flight.enter_free(camera)
	flight.thrust = true
	cockpit.show()

func _flight_open() -> bool:
	return not book_visible and not atlas.visible and not is_instance_valid(gravity_lab) and film_time < 0.0 and not launch.visible and arrival_clock < 0.0

func _refresh_expedition_safe_area() -> void:
	var physical := get_window().size
	if physical.x >= 160 and physical.y >= 120:
		MobileSafeArea.apply_safe_margins(safe_area)

func _apply_space_quality(profile: String) -> void:
	space_quality.set_profile(profile)
	stage.stretch_shrink = space_quality.render_shrink()
	stage.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	if cosmic.sector == 0:
		space_quality.update(camera, stage.size.y / float(stage.stretch_shrink))

func _step_space_geometry(delta: float) -> void:
	if cosmic.sector == 0 and space_quality.due(delta):
		space_quality.update(camera, stage.size.y / float(stage.stretch_shrink))

func _stage_to_viewport(position_px: Vector2) -> Vector2:
	# The surrounding controls remain native size when the 3D surface shrinks,
	# so translate taps from that surface before constructing a 3D picking ray.
	return position_px * viewport.get_visible_rect().size / stage.size.max(Vector2.ONE)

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
	const Appearance := preload("res://scripts/learning/weltraum/astronomy_appearance.gd")
	var environment_node := WorldEnvironment.new()
	environment_node.name = "AstronomischerSternhimmel"
	environment_node.environment = Appearance.environment()
	environment_node.set_meta("source_credit", Appearance.ATTRIBUTION)
	viewport.add_child(environment_node)
	# Retain a light for any standard-material objects in neighbouring exploration modules.
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-23, -44, 0)
	key.light_color = Color("fff4db")
	key.light_energy = 1.2
	viewport.add_child(key)
	for i in PLANETS.NAMES.size():
		var body := MeshInstance3D.new()
		body.name = PLANETS.NAMES[i]
		body.position = _center(i)
		var sunlight := (FLIGHT.SUN - _center(i)).normalized()
		if i == EARTH:
			var sphere := Appearance.sphere(RADII[i], 96)
			var globe := ShaderMaterial.new()
			globe.shader = EARTH_SHADER
			globe.set_shader_parameter("earth_map", EARTH_IMAGE)
			globe.set_shader_parameter("sun_direction", sunlight)
			sphere.material = globe
			body.mesh = sphere
			# Put Africa and Europe in the opening view with the sun at left.
			body.rotation.y = -PI * 1.10
		else:
			body.mesh = Appearance.planet(i, RADII[i], sunlight)
		bodies.append(body)
		solar_nodes.append(body)
		viewport.add_child(body)
		if i == SATURN:
			body.add_child(Appearance.saturn_rings(RADII[i], sunlight))
	sun = MeshInstance3D.new()
	sun.name = "Sonne"
	sun.position = FLIGHT.SUN
	sun.mesh = Appearance.sun(FLIGHT.SUN_RADIUS)
	viewport.add_child(sun)
	solar_nodes.append(sun)
	var moon_at := _center(FLIGHT.MOON_ID)
	var moon := Appearance.moon(flight.radius(FLIGHT.MOON_ID), (_center(FLIGHT.SUN_ID) - moon_at).normalized())
	moon.position = moon_at
	viewport.add_child(moon)
	solar_nodes.append(moon)
	var vesta_at := _center(FLIGHT.VESTA_ID)
	var vesta := Appearance.vesta(flight.radius(FLIGHT.VESTA_ID), (_center(FLIGHT.SUN_ID) - vesta_at).normalized())
	vesta.position = vesta_at
	viewport.add_child(vesta)
	solar_nodes.append(vesta)
	var belt := Appearance.asteroid_belt(_center(FLIGHT.SUN_ID), vesta_at)
	viewport.add_child(belt)
	solar_nodes.append(belt)
	_add_orbits()
	cosmic = COSMIC.new()
	viewport.add_child(cosmic)
	camera = Camera3D.new()
	camera.keep_aspect = Camera3D.KEEP_HEIGHT
	camera.fov = WINDOW_VERTICAL_FOV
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
	orbit_paths = MeshInstance3D.new()
	orbit_paths.mesh = tracks
	orbit_paths.hide()
	solar_nodes.append(orbit_paths)
	viewport.add_child(orbit_paths)

func select_planet(index: int) -> void:
	if index < 0 or index >= FLIGHT.BODY_COUNT or book_visible or is_instance_valid(gravity_lab):
		return
	looking_home = false
	zoom = 1.0
	azimuth = 0.28
	elevation = 0.2
	_refresh_bodies()
	_set_planet_context(index)
	flight.begin(camera, index, _orbit_offset(index), reduced)
	_update_navigation()

func _set_planet_context(index: int) -> void:
	# The Atlas and cockpit share a destination, including discoveries made by hand.
	# Updating this context must not move the physical camera or interrupt thrust.
	if planet != index:
		_set_celestial_open(false)
	planet = index
	var world_name := _name_for(index)
	earth_lesson.visible = index == EARTH
	_refresh_earth_explanation()
	stage_tag.text = "MISSION 01  /  ERDE · TAG UND NACHT" if index == EARTH else "PLANETENREISE  /  " + world_name.to_upper()
	title_label.text = world_name
	if index == FLIGHT.SUN_ID:
		fact_label.text = "Die Sonne ist unser Stern. Größen vergrößert, Abstände verkürzt."
	elif index >= FLIGHT.MOON_ID:
		fact_label.text = _small_body_notes(index)
	else:
		fact_label.text = "%s Mio. km von der Sonne · Größen vergrößert, Abstände verkürzt.\n%s" % [
			str(PLANETS.DISTANCES[index]).replace(".", ","), PLANETS.FACTS[index]]
	if index == EARTH:
		fact_label.text += "\nErdkarte: NASA / Reto Stöckli und Robert Simmon"
	_spotlight_for(index)
	home_button.disabled = index == EARTH
	home_button.text = "Zur Erde schauen"
	for i in solar_target_buttons.size():
		solar_target_buttons[i].set_pressed_no_signal(i == index)

func _name_for(index: int) -> String:
	if index >= FLIGHT.MOON_ID:
		return SMALL_BODIES.NAMES[index - FLIGHT.MOON_ID]
	return "Sonne" if index == FLIGHT.SUN_ID else PLANETS.NAMES[index]

func _small_body_notes(index: int) -> String:
	return SMALL_BODIES.FACTS[index - FLIGHT.MOON_ID] + "\n" + SMALL_BODIES.SCALE_NOTE

func _set_celestial_open(opened: bool) -> void:
	celestial_scroll.visible = opened
	celestial_readout.visible = opened
	celestial_scroll.scroll_vertical = 0

func _spotlight_for(index: int) -> void:
	if index >= FLIGHT.MOON_ID:
		spotlight_button.text = "Wissen schließen" if celestial_readout.visible else "Wissen"
	else:
		spotlight_button.text = "Film" if index in [EARTH, SATURN] else "3D-Clip"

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
	var light_dir := (_center(FLIGHT.SUN_ID) - _center(EARTH)).normalized()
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
	home_button.text = "Zurück zu " + _name_for(planet) if looking_home else "Zur Erde schauen"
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
			if touches.has(event.index) and touches.size() == 1 and not moved and not event.canceled:
				_pick_body(_stage_to_viewport(event.position))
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
				_pick_body(_stage_to_viewport(event.position))
		elif flight.mode == FLIGHT.Mode.ORBIT and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			set_zoom(0.12 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -0.12)

func _pick_body(pixel: Vector2) -> void:
	if cosmic.sector > 0:
		galactic_facts.text = cosmic.scan(camera.position + flight.origin)
		return
	var ray := camera.project_ray_normal(pixel)
	var nearest := INF
	var selected := -1
	for i in FLIGHT.BODY_COUNT:
		var offset := _center(i) - camera.position
		var forward := offset.dot(ray)
		if forward <= 0.0 or forward >= nearest:
			continue
		var radius := maxf(flight.radius(i), forward * 0.037)
		if (offset - ray * forward).length() <= radius:
			selected = i
			nearest = forward
	if selected >= 0:
		_set_beacon_target(selected)

func _drag(relative: Vector2) -> void:
	if book_visible or is_instance_valid(gravity_lab):
		return
	if intro and intro.is_running():
		intro.kill()
	if flight.mode != FLIGHT.Mode.ORBIT:
		flight.look(camera, relative)
		return
	azimuth = fposmod(azimuth - relative.x * 0.008, TAU)
	elevation = clampf(elevation + relative.y * 0.01, -1.25, 1.25)
	_aim_camera()

func _open_planet_film() -> void:
	if cosmic.sector > 0:
		galactic_facts.text = cosmic.scan(camera.position + flight.origin)
		return
	if is_instance_valid(gravity_lab):
		return
	if planet == EARTH:
		play_film("earth_day")
	elif planet == SATURN:
		play_film("saturn_rings")
	elif planet >= FLIGHT.MOON_ID:
		celestial_readout.text = _small_body_notes(planet)
		_set_celestial_open(not celestial_readout.visible)
		_spotlight_for(planet)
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
	video.volume_db = 0.0 if _host_sound_enabled() else -80.0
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
	_release_flight_inputs()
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
		solar_origin = flight.origin
		solar_heading = flight.ship_basis if flight.mode == FLIGHT.Mode.FREE else camera.basis
		solar_camera_look = flight.view_basis if flight.mode == FLIGHT.Mode.FREE else Basis.IDENTITY
		saved_solar_mode = FLIGHT.Mode.ORBIT if flight.mode == FLIGHT.Mode.ORBIT else FLIGHT.Mode.FREE
	cosmic.set_sector(next)
	_release_flight_inputs()
	flight.origin = solar_origin if next == 0 else Vector3.ZERO
	cosmic.position = Vector3.ZERO
	for node in solar_nodes:
		node.visible = next == 0
	orbit_paths.visible = next == 0 and atlas.visible
	guided.visible = next == 0
	galactic_facts.visible = next > 0
	if next == 0:
		camera.transform = solar_pose
		flight.mode = saved_solar_mode
		flight.ship_basis = solar_heading
		flight.view_basis = solar_camera_look
		title_label.text = _name_for(planet)
		scale_button.text = "Weiter ins All"
		_spotlight_for(planet)
		hint.text = FLIGHT_HINT
	else:
		camera.position = Vector3(0, 22, 38)
		camera.look_at(Vector3(0, -3, -28))
		flight.mode = FLIGHT.Mode.ORBIT
		flight.enter_free(camera)
		title_label.text = COSMIC.TITLES[next]
		scale_button.text = "Ins tiefe All" if next == 1 else "Zum Sonnensystem"
		_set_celestial_open(false)
		spotlight_button.text = "Scannen"
		spotlight_button.disabled = false
		galactic_facts.text = cosmic.scan(camera.position + flight.origin)
		hint.text = FLIGHT_HINT + " · Modellmaßstab"
	if next == 0:
		_update_navigation()
	else:
		_update_beacon()

func _rebase_flight_frame() -> void:
	var shift: Vector3 = flight.rebase(camera)
	if shift.is_zero_approx():
		return
	if cosmic.sector == 0:
		for node in solar_nodes:
			node.position -= shift
	else:
		cosmic.position -= shift

func _step_cosmic(delta: float) -> void:
	flight.step(camera, delta, reduced, true)
	_rebase_flight_frame()
	navigation.text = "%s  ·  Tempo %d %%  ·  Kurs %s" % [COSMIC.TITLES[cosmic.sector], roundi(flight.speed / flight.speed_limit(reduced, true) * 100.0), _heading_readout()]

func _heading_readout() -> String:
	var forward := flight.forward()
	if Vector2(forward.x, forward.z).length_squared() < 0.00001:
		return "–"
	return "%03d°" % posmod(roundi(rad_to_deg(atan2(forward.x, -forward.z))), 360)

func _update_navigation() -> void:
	if flight.mode == FLIGHT.Mode.FREE:
		var nearest := -1
		var best := INF
		for i in FLIGHT.BODY_COUNT:
			var d := camera.position.distance_to(_center(i)) / flight.radius(i)
			if d < 6.0 and d < best:
				nearest = i
				best = d
		if nearest >= 0 and nearest != planet:
			looking_home = false
			_set_planet_context(nearest)
			flight.target = nearest
		var surface_target := beacon_target if beacon_target >= 0 else planet
		var surface_distance: float = maxf(0.0, camera.position.distance_to(_center(surface_target)) - flight.radius(surface_target))
		if flight.contact >= 0:
			navigation.text = "Halt · Oberfläche von " + _name_for(flight.contact)
		else:
			navigation.text = "NAV · %s   Tempo %d %%   Kurs %s   Abstand %.1f ME" % [_name_for(planet), roundi(flight.speed / flight.speed_limit(reduced) * 100.0), _heading_readout(), surface_distance]
	elif flight.mode == FLIGHT.Mode.APPROACH:
		navigation.text = "Autopilot · Anflug auf " + _name_for(planet)
	else:
		navigation.text = "Umlaufbahn   ·   " + _name_for(planet)
		if beacon_target >= 0 and beacon_target != planet:
			navigation.text += "   ·   Peilziel " + _name_for(beacon_target)
	guided.text = "Autopilot aus" if flight.mode == FLIGHT.Mode.APPROACH else "Autopilot"
	guided.disabled = beacon_target < 0 and flight.mode != FLIGHT.Mode.APPROACH
	var distance := camera.position.distance_to(_center(planet))
	spotlight_button.disabled = flight.mode == FLIGHT.Mode.APPROACH or (not celestial_readout.visible and distance > flight.radius(planet) * 8.0)
	_update_beacon()

func _cycle_beacon() -> void:
	if not beacon_row.is_visible_in_tree() or not _flight_open():
		return
	# All solar destinations plus off. Never set flight.target here.
	_set_beacon_target((beacon_target + 2) % (FLIGHT.BODY_COUNT + 1) - 1)

func _update_beacon() -> void:
	beacon_row.visible = _flight_open() and cosmic.sector == 0 and flight.mode == FLIGHT.Mode.FREE
	if not beacon_row.visible:
		return
	beacon_button.text = "Ziel: Aus" if beacon_target < 0 else "Ziel: " + _name_for(beacon_target)
	if beacon_target < 0:
		beacon_label.text = "Peilung aus"
		return
	var destination := _center(beacon_target)
	var bearing: Vector2 = flight.bearing_to(camera.position, destination)
	var instruction := "Kurs halten"
	if camera.position.distance_to(destination) <= flight.radius(beacon_target) * 2.5:
		instruction = "Ziel ganz nah"
	elif absf(bearing.x) > BEACON_REVERSE_ANGLE:
		instruction = "Ziel hinter dir · umdrehen"
	else:
		var horizontal := "" if absf(bearing.x) <= BEACON_DEAD_ZONE else ("rechts" if bearing.x > 0.0 else "links")
		var vertical := "" if absf(bearing.y) <= BEACON_DEAD_ZONE else ("hoch" if bearing.y > 0.0 else "runter")
		if not horizontal.is_empty() or not vertical.is_empty():
			instruction = (horizontal + " " + vertical).strip_edges()
	beacon_label.text = "Peilung: " + instruction

func _start_tour() -> void:
	# Authored in-engine shorts use the actual planet mesh. No provider or recorded voice.
	film_pose = camera.transform
	film_time = 0.0
	_update_beacon()
	_release_flight_inputs()
	cockpit.hide()
	tour_caption.show()
	close_tour.show()
	for control in [navigation, hint, cockpit_deck, flight_meter]:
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
	cockpit.visible = launch_completed or flight.mode == FLIGHT.Mode.FREE
	tour_caption.hide()
	close_tour.hide()
	for control in [navigation, hint, cockpit_deck, flight_meter]:
		control.show()
	_update_beacon()

func _sync_flight_audio() -> void:
	if not is_instance_valid(_flight_audio):
		return
	var cockpit_open := is_visible_in_tree() and is_instance_valid(camera) and _flight_open()
	_flight_audio.set_flight_active(cockpit_open)
	# Browser-free video owns its soundtrack. Future coaching can use the native voice manager.
	_flight_audio.set_speech_active(book_visible or film_time >= 0.0)
	var under_thrust: bool = flight.thrust or not flight.translation.is_zero_approx()
	if flight.mode == FLIGHT.Mode.APPROACH:
		_flight_audio.set_thrust(0.35 if cockpit_open else 0.0)
	elif cockpit_open and (under_thrust or flight.braking or held_keys.has(KEY_SPACE)):
		_flight_audio.set_thrust(0.90 if under_thrust else 0.33)
	else:
		_flight_audio.set_thrust(0.0)


func _process(delta: float) -> void:
	_sync_flight_audio()
	if arrival_clock >= 0.0:
		_step_arrival(delta)
		_step_space_geometry(delta)
		return
	if not is_instance_valid(camera) or launch.visible or is_instance_valid(gravity_lab) or atlas.visible and not book_visible:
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
			var steering := Vector2.ZERO
			for dir: Vector2 in held_directions.values():
				steering += dir
			var roll := float(held_keys.has(KEY_E)) - float(held_keys.has(KEY_Q))
			for amount: float in held_roll.values():
				roll += amount
			steering += Vector2(
				float(held_keys.has(KEY_RIGHT)) - float(held_keys.has(KEY_LEFT)),
				float(held_keys.has(KEY_DOWN)) - float(held_keys.has(KEY_UP)))
			var motion := Vector3(
				float(held_keys.has(KEY_D)) - float(held_keys.has(KEY_A)),
				float(held_keys.has(KEY_R)) - float(held_keys.has(KEY_F)),
				float(held_keys.has(KEY_S)) - float(held_keys.has(KEY_W)))
			for direction: Vector3 in held_motion.values():
				motion += direction
			flight.translation = motion
			var timedelta := minf(delta, 0.05)
			if not steering.is_zero_approx() or not is_zero_approx(roll):
				flight.steer(camera, steering.limit_length() * timedelta * 250.0, clampf(roll, -1.0, 1.0) * timedelta * 1.32)
				cockpit.show()
			var touch_brake: bool = flight.braking
			flight.braking = touch_brake or held_keys.has(KEY_SPACE)
			if cosmic.sector > 0:
				_step_cosmic(timedelta)
			else:
				flight.step(camera, timedelta, reduced)
				_rebase_flight_frame()
				_step_space_geometry(delta)
				_update_navigation()
			flight.braking = touch_brake
			var max_speed: float = flight.speed_limit(reduced, cosmic.sector > 0)
			cockpit.command = clampf(flight.speed / max_speed, 0.0, 1.0)
			flight_meter.value = cockpit.command * 100.0
			var show_reticle: bool = flight.mode == FLIGHT.Mode.FREE and flight.centered_view()
			if cockpit.active != show_reticle:
				cockpit.active = show_reticle
				cockpit.queue_redraw()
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

# The Android bridge normally sends a boolean; some imports pass text or int.
# GDScript does not allow cross-type comparisons such as a String == false.
func _host_sound_enabled() -> bool:
	var value: Variant = _launch_options().get("soundEnabled", true)
	match typeof(value):
		TYPE_BOOL:
			return value
		TYPE_INT, TYPE_FLOAT:
			return float(value) == 1.0
		TYPE_STRING, TYPE_STRING_NAME:
			return str(value).strip_edges().to_lower() in ["true", "1", "on", "yes"]
	return false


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
	if arrival_clock >= 0.0:
		_finish_arrival()
	elif launch.visible:
		_complete_launch()
	elif is_instance_valid(gravity_lab):
		close_gravity_lab()
	elif book_visible:
		close_films()
	elif film_time >= 0.0:
		_end_tour()
	elif atlas.visible:
		_toggle_atlas()
	elif celestial_readout.visible:
		_set_celestial_open(false)
		_spotlight_for(planet)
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
		_release_flight_inputs()
		if cosmic.sector == 0:
			_update_navigation()
		if launch.is_playing():
			launch.paused = true
		if video.is_playing():
			video.paused = true


func _add_steer_button(glyph: String, help: String, dir: Vector2) -> void:
	var button := _button(glyph, Callable())
	button.tooltip_text = help
	steering_pad.add_child(button)
	heading_controls[button] = dir
	button.button_down.connect(func(): _hold_direction(button, dir))
	button.button_up.connect(func(): held_directions.erase(button))

func _hold_direction(button: Button, dir: Vector2) -> void:
	if _flight_open():
		held_directions[button] = dir

func _add_motion_button(pad: Container, glyph: String, help: String, direction: Vector3) -> void:
	var button := _button(glyph, Callable())
	button.tooltip_text = help
	pad.add_child(button)
	motion_buttons[button] = direction
	button.button_down.connect(func():
		if _flight_open():
			flight.enter_free(camera)
			cockpit.show()
			held_motion[button] = direction)
	button.button_up.connect(func(): held_motion.erase(button))

func _add_roll_button(pad: Container, glyph: String, help: String, direction: float) -> void:
	var button := _button(glyph, Callable())
	button.tooltip_text = help
	pad.add_child(button)
	roll_buttons[button] = direction
	button.button_down.connect(func():
		if _flight_open():
			flight.enter_free(camera)
			cockpit.show()
			held_roll[button] = direction)
	button.button_up.connect(func(): held_roll.erase(button))

func _center_cockpit_look() -> void:
	if _flight_open() and flight.mode == FLIGHT.Mode.FREE:
		flight.center_look(camera)

func _brake_on() -> void:
	if _flight_open():
		flight.enter_free(camera)
		flight.braking = true

func _release_flight_inputs() -> void:
	if flight.mode == FLIGHT.Mode.APPROACH and is_instance_valid(camera):
		# Do not leave an old autopilot running after a pause, Atlas selection,
		# film or mode change. The child can explicitly request it again.
		flight.enter_free(camera)
	flight.stop_motion()
	held_directions.clear()
	held_motion.clear()
	held_roll.clear()
	held_keys.clear()
	for button: Button in fingers.values():
		button.set_pressed_no_signal(false)
	fingers.clear()
	touches.clear()

func _input(event: InputEvent) -> void:
	if not is_node_ready():
		return
	if event is InputEventKey:
		var code: int = event.physical_keycode if event.physical_keycode != 0 else event.keycode
		if code in THRUST_KEYS or code in STEER_KEYS:
			if not event.pressed:
				if held_keys.erase(code):
					get_viewport().set_input_as_handled()
			elif _flight_open() and not event.alt_pressed and not event.ctrl_pressed and not event.meta_pressed:
				held_keys[code] = true
				flight.enter_free(camera)
				cockpit.show()
				get_viewport().set_input_as_handled()
		return
	if not event is InputEventScreenTouch:
		return
	if fingers.has(event.index):
		if not event.pressed or event.canceled:
			var released: Button = fingers[event.index]
			fingers.erase(event.index)
			if not released in fingers.values():
				released.set_pressed_no_signal(false)
				released.button_up.emit()
		get_viewport().set_input_as_handled()
		return
	if not event.pressed or not _flight_open():
		return
	var targets: Array = heading_controls.keys() + motion_buttons.keys() + roll_buttons.keys() + [throttle, brake]
	for button: Button in targets:
		if button.is_visible_in_tree() and button.get_global_rect().has_point(event.position):
			fingers[event.index] = button
			button.set_pressed_no_signal(true)
			button.button_down.emit()
			get_viewport().set_input_as_handled()
			return

# Optional single, offline ascent clip. Production media must end on this same
# camera pose; the scene behind it is prewarmed and is never remounted.
func begin_launch_preview(stream: VideoStream, exact_end_pose: Transform3D, held_frame: Texture2D = null) -> bool:
	if launch_completed or launch.visible or stream == null or not _flight_open():
		return false
	launch_pose = exact_end_pose
	_prepare_window_view(exact_end_pose)
	map_page.hide()
	launch.stream = stream
	launch_last_frame.texture = held_frame
	launch_last_frame.modulate.a = 1.0
	launch.paused = false
	launch.volume_db = 0.0 if _host_sound_enabled() else -80.0
	launch.show()
	launch.play()
	return true

func _complete_launch() -> void:
	if launch_completed or not launch.visible:
		return
	launch_completed = true
	camera.transform = launch_pose
	# Hold one decoded film frame above the moving world, but below the cockpit.
	# Show it before releasing the player so the blend never starts on black.
	if launch_last_frame.texture != null and not reduced:
		launch_last_frame.show()
	launch.stop()
	launch.stream = null
	launch.hide()
	map_page.show()
	cockpit.show()
	_update_navigation()
	if launch_last_frame.visible:
		launch_blend = create_tween()
		launch_blend.tween_property(launch_last_frame, "modulate:a", 0.0, COCKPIT_BLEND_SECONDS)
		launch_blend.finished.connect(_release_launch_frame)
	else:
		_release_launch_frame()

func _release_launch_frame() -> void:
	launch_last_frame.hide()
	launch_last_frame.texture = null
