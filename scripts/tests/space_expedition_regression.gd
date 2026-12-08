extends SceneTree
const EXPEDITION := preload("res://scenes/learning/space_expedition.tscn")
var checks := 0
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("[Expedition] FAIL: " + message)

func _run() -> void:
	# Direct scene mount skips the router event used by the UI sound autoload.
	AudioServer.set_bus_mute(0, true)
	var router := root.get_node("SceneRouter")
	router.launch_options = {"reduceAnimations": true, "soundEnabled": false}
	_check(router.SCENES.get("expedition") == EXPEDITION.resource_path, "shared router uses the real scene")
	var expedition := EXPEDITION.instantiate()
	root.add_child(expedition)
	await process_frame
	_check(expedition.planet == 2, "starts at Earth")
	_check(not expedition.atlas.visible and expedition.stage.visible, "3D flight, not the atlas, fills the opening")
	await process_frame
	_check(expedition.flight.mode == expedition.FLIGHT.Mode.FREE and expedition.cockpit.visible and expedition.map_page.visible, "actual expedition scene opens directly in a playable cockpit without draft media")
	_check(expedition.camera.transform.is_equal_approx(expedition.WINDOW_POSE) and is_equal_approx(expedition.camera.fov, 43.0), "production startup uses the same fixed pose and fov as the transition design")
	_check(not expedition.orbit_paths.visible, "first-person glass stays clear of map lines")
	var rect: Rect2 = expedition.viewport.get_visible_rect()
	var earth_projection: Vector2 = expedition.camera.unproject_position(Vector3.ZERO) / rect.size
	_check(earth_projection.distance_to(Vector2(0.5, 0.6154)) < 0.013, "real Camera3D positions the globe at the registered spot without using a video or image")
	var radius: float = expedition.FLIGHT.RADII[2]
	var toward_camera: Vector3 = expedition.WINDOW_POSE.origin.normalized()
	var axis := Vector3.RIGHT
	var limb: Vector3 = toward_camera * radius * (radius / expedition.WINDOW_POSE.origin.length()) + axis * radius * sqrt(1.0 - pow(radius / expedition.WINDOW_POSE.origin.length(), 2.0))
	var limb_projection: Vector2 = expedition.camera.unproject_position(limb)
	_check(absf((limb_projection.x / rect.size.x - earth_projection.x) * rect.size.x / rect.size.y - 0.312) < 0.018, "the vertical field of view preserves apparent Earth limb radius")
	root.content_scale_size = Vector2i(1200, 540)
	root.size = Vector2i(1200, 540)
	await process_frame
	await process_frame
	rect = expedition.viewport.get_visible_rect()
	earth_projection = expedition.camera.unproject_position(Vector3.ZERO) / rect.size
	_check(earth_projection.distance_to(Vector2(0.5, 0.6154)) < 0.013, "normalized anchor survives the wider viewing layout")
	root.content_scale_size = Vector2i(960, 540)
	root.size = Vector2i(960, 540)
	await process_frame
	var initial_pose: Transform3D = expedition.camera.transform
	expedition.throttle.button_down.emit()
	expedition.flight.step(expedition.camera, 0.3, true)
	_check(expedition.flight.mode == expedition.FLIGHT.Mode.FREE and expedition.camera.position.distance_to(initial_pose.origin) > 0.25, "holding thrust moves the actual 3D camera")
	expedition._process(0.05)
	_check(expedition.flight_meter.value >= 25.0 and expedition.navigation.text.contains("Kurs"), "actual flight speed updates the cockpit gauge and heading")
	expedition.throttle.button_up.emit()
	expedition.flight.step(expedition.camera, 0.5, true)
	expedition._process(0.0)
	_check(is_zero_approx(expedition.flight.speed) and is_zero_approx(expedition.flight_meter.value), "releasing thrust brakes and updates the gauge")
	var pre_swipe: Basis = expedition.camera.basis
	var pre_swipe_heading: Vector3 = expedition.flight.forward()
	var touch := InputEventScreenTouch.new()
	touch.pressed = true
	touch.position = Vector2(280, 210)
	expedition.stage.gui_input.emit(touch)
	var swipe := InputEventScreenDrag.new()
	swipe.position = Vector2(315, 214)
	swipe.relative = Vector2(35, 4)
	expedition.stage.gui_input.emit(swipe)
	_check(not expedition.camera.basis.is_equal_approx(pre_swipe), "a swipe while flying moves the cockpit view")
	_check(expedition.flight.forward().is_equal_approx(pre_swipe_heading), "swiping never changes the flight course")
	touch.pressed = false
	expedition.stage.gui_input.emit(touch)
	_check(expedition.touches.is_empty(), "release clears the touch")
	var ring_pos: Vector3 = expedition.flight.center(5) + Vector3.RIGHT * expedition.flight.radius(5) * 1.65
	_check(expedition.flight._clearance(ring_pos).is_equal_approx(ring_pos), "flight can cross Saturn's ring plane without an invisible outer wall")
	expedition.select_planet(2)

	# Fly into range without selecting a planet via the Atlas.
	expedition.flight.enter_free(expedition.camera)
	var saturn_center: Vector3 = expedition.flight.center(5)
	expedition.camera.position = saturn_center + Vector3.BACK * expedition.flight.radius(5) * 4.0
	var free_pose: Transform3D = expedition.camera.transform
	expedition._update_navigation()
	_check(expedition.planet == 5 and expedition.flight.target == 5 and expedition.navigation.text.contains("Saturn"), "free-flight arrival updates destination and instruments on the same frame")
	_check(expedition.title_label.text == "Saturn" and expedition.planet_buttons[5].button_pressed and not expedition.planet_buttons[2].button_pressed, "the Atlas selection follows manual arrival")
	_check(expedition.fact_label.text.contains(expedition.PLANETS.FACTS[5]) and not expedition.earth_lesson.visible and not expedition.home_button.disabled, "manual arrival replaces Earth facts and controls")
	_check(not expedition.spotlight_button.disabled and expedition.camera.transform.is_equal_approx(free_pose), "arrival unlocks the correct film without taking over the shuttle")
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel.pressed = true
	expedition.stage.gui_input.emit(wheel)
	_check(expedition.flight.mode == expedition.FLIGHT.Mode.FREE and expedition.camera.transform.is_equal_approx(free_pose), "mouse wheel in free flight never snaps the ship to orbit")
	expedition.select_planet(expedition.FLIGHT.SUN_ID)
	expedition.toggle_earth_view()
	_check(expedition.looking_home and expedition.home_button.text == "Zurück zu Sonne", "Earth lookback remains available from the Sun")
	expedition.toggle_earth_view()
	_check(not expedition.looking_home and expedition.planet == expedition.FLIGHT.SUN_ID, "return from Earth lookback keeps the Sun selected")
	expedition.stage.gui_input.emit(wheel)
	_check(expedition.camera.position.distance_to(expedition.flight.center(expedition.FLIGHT.SUN_ID)) < expedition.flight.radius(expedition.FLIGHT.SUN_ID) * 4.0, "mouse wheel still zooms a planet in orbit")
	expedition.select_planet(2)

	_check(expedition.planet_buttons.size() == 8, "eight ordered planet controls")
	for i in range(8):
		expedition._toggle_atlas()
		var before_destination: Transform3D = expedition.camera.transform
		expedition.planet_buttons[i].pressed.emit()
		_check(expedition.beacon_target == i and expedition.planet_buttons[i].button_pressed and not expedition.atlas.visible, "Atlas button sets beacon and closes the Atlas: %d" % i)
		_check(expedition.camera.transform.is_equal_approx(before_destination) and expedition.flight.mode != expedition.FLIGHT.Mode.APPROACH, "setting the beacon cannot move the ship: %d" % i)
		expedition.guided.pressed.emit()
		_check(expedition.planet == i and expedition.flight.mode == expedition.FLIGHT.Mode.ORBIT, "explicit autopilot remains an accessible shortcut in reduced-motion mode: %d" % i)
	_check(not expedition.looking_home, "initial camera looks at its selected planet")
	expedition.toggle_earth_view()
	_check(expedition.looking_home and expedition.planet == 7, "view Earth from Neptune without changing visited planet")
	expedition.toggle_earth_view()
	_check(not expedition.looking_home, "same planet again")
	expedition.select_planet(5)
	expedition.set_zoom(0.25)
	expedition._drag(Vector2(24, 13))
	var origin: Transform3D = expedition.camera.transform
	_check(expedition.video.volume_db <= -75.0, "parent mute is respected by the film")
	for id in ["saturn_rings", "earth_day", "water_cycle"]:
		expedition.play_film(id)
		for _i in range(4):
			await process_frame
		_check(expedition.video.stream != null and expedition.video.is_playing(), "offline original film starts: " + id)
		_check(expedition.video.stream.resource_path.begins_with("res://"), "reads only the packaged local stream")
		expedition.mission_button.pressed.emit()
		_check(not is_instance_valid(expedition.gravity_lab), "film and lab never stack")
		expedition.select_planet(0)
		_check(expedition.planet == 5, "film locks changes through to the scene beneath")
		expedition.close_films()
		_check(not expedition.video.is_playing() and expedition.video.stream == null, "closing stops sound and releases stream")
		_check(expedition.camera.transform.is_equal_approx(origin) and expedition.planet == 5, "exact prior Saturn viewing position preserved")
	expedition.play_film("pottwal")
	_check(not expedition.book_visible, "a missing finished film is not advertised")
	expedition.toggle_earth_view()
	var home_view: Transform3D = expedition.camera.transform
	var home_text: String = expedition.home_button.text
	var quit_before: bool = quit_on_go_back
	var last_update: int = expedition.viewport.render_target_update_mode
	expedition._toggle_atlas()
	_check(expedition.orbit_paths.visible, "orbit lines remain available with the atlas")
	expedition.mission_button.pressed.emit()
	var lab: Control = expedition.gravity_lab
	if not is_instance_valid(lab):
		_check(false, "real button should mount the black-hole lab")
		quit(1)
		return
	await process_frame
	_check(lab.reduce_motion and lab.is_visible_in_tree() and not expedition.map_page.visible, "visible mission inherits reduced motion")
	_check(expedition.viewport.render_target_update_mode == SubViewport.UPDATE_DISABLED, "map stops rendering beneath the mission")
	_check(not quit_on_go_back, "system Back cannot quit while the lab is open")
	_check(lab.back_button.has_focus(), "focus moves into opened mission")
	_check(lab.graph.size.y > 0.0, "diagram has independent layout space")
	for kind in ["orbit", "flyby", "capture"]:
		lab.start_buttons[kind].pressed.emit()
		var expected: String = {"orbit": "bounded", "flyby": "escape", "capture": "capture"}[kind]
		_check(lab.result == expected and not lab.trail.is_empty(), "usable launch control: " + kind)
		_check(lab.cursor == lab.trail.size() - 1 and lab.caption.text == lab.INFO[expected], "reduced motion presents the completed result immediately: " + kind)
	_check(is_equal_approx(lab.trail[-1].length(), lab.MODEL.HORIZON), "capture stops at the event horizon")
	_check(lab.comparison.visible, "equal-speed flights are compared")
	_check(lab.finale.visible and not lab.finale_return.visible, "the report starts with a real question")
	lab.finale_answers[1].pressed.emit()
	_check(not lab.finale_done and not lab.finale_return.visible, "a wrong answer keeps the report open")
	lab.finale_answers[0].pressed.emit()
	_check(lab.finale_done and lab.finale_return.visible, "correct response enables the learning finale")
	expedition.select_planet(0)
	expedition.set_zoom(0.1)
	expedition.toggle_earth_view()
	expedition._drag(Vector2(15, 21))
	expedition.play_film("earth_day")
	_check(expedition.planet == 5 and expedition.looking_home and not expedition.book_visible, "lab blocks map edits and films")
	lab.back_button.pressed.emit()
	_check(expedition.camera.transform.is_equal_approx(home_view) and expedition.home_button.text == home_text, "return preserves exact lookback view and controls")
	_check(expedition.atlas.visible and not expedition.map_page.visible and expedition.mission_button.has_focus() and expedition.viewport.render_target_update_mode == last_update and quit_on_go_back == quit_before, "map visibility, render state and focus restored")

	router.launch_options["reduceAnimations"] = false
	expedition.mission_button.pressed.emit()
	lab = expedition.gravity_lab
	_check(not lab.reduce_motion and lab.trail.is_empty(), "reopened mission starts fresh with the current motion setting")
	lab.start_buttons["orbit"].pressed.emit()
	_check(lab.cursor == 0, "animated orbit begins at launch")
	lab._process(0.5)
	_check(lab.cursor > 0 and lab.cursor < lab.trail.size() - 1, "animated orbit progresses before its result")
	lab._set_reduced_motion(true)
	_check(lab.cursor == lab.trail.size() - 1, "mission toggle can finish a moving demonstration immediately")
	var back := InputEventAction.new()
	back.action = "ui_cancel"
	back.pressed = true
	root.push_input(back)
	await process_frame
	_check(not is_instance_valid(expedition.gravity_lab), "cancel returns to expedition")
	expedition.mission_button.pressed.emit()
	expedition.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	_check(not is_instance_valid(expedition.gravity_lab) and quit_on_go_back == quit_before, "Android Back notification returns to expedition and restores the system setting")

	expedition._toggle_atlas()
	for id in [0, 1, 3, 4, 6, 7, 8]:
		expedition.select_planet(id)
		for _step in 400:
			expedition.flight.step(expedition.camera, 0.025, false)
		_check(expedition.flight.mode == expedition.FLIGHT.Mode.ORBIT, "guided arrival reaches orbit %d" % id)
		var clip_pose: Transform3D = expedition.camera.transform
		expedition.spotlight_button.pressed.emit()
		_check(expedition.film_time >= 0.0 and expedition.tour_caption.visible, "3D learning clip starts %d" % id)
		expedition.return_to_menu()
		_check(expedition.film_time < 0.0 and expedition.camera.transform.is_equal_approx(clip_pose), "clip returns to exact flight position %d" % id)

	expedition.select_planet(7)
	var neptune_pose: Transform3D = expedition.camera.transform
	expedition.scale_button.pressed.emit()
	_check(expedition.cosmic.sector == 1 and not expedition.bodies[0].visible, "Milky Way mode swaps the visible 3D scale")
	_check(expedition.cosmic.clouds[0].visible and expedition.cosmic.clouds[0].get_child_count() == 3, "three local galaxy batches are available")
	_check(expedition.cosmic.scan(expedition.COSMIC.LOCAL_AT[1]).begins_with("Andromeda"), "scan of the neighbor is individual")
	var galactic_pose: Transform3D = expedition.camera.transform
	expedition.throttle.button_down.emit()
	expedition._step_cosmic(0.5)
	expedition.throttle.button_up.emit()
	_check(expedition.camera.position.distance_to(galactic_pose.origin) > 1.0, "the same controls actually move across the galaxy scale")
	expedition.scale_button.pressed.emit()
	_check(expedition.cosmic.sector == 2 and expedition.cosmic.clouds[1].visible and not expedition.cosmic.clouds[0].visible, "deep view loads the spatial cosmic web")
	_check(expedition.galactic_facts.text.contains("wissen wir nicht"), "the horizon does not claim an edge or a count of universes")
	expedition.return_to_menu()
	_check(expedition.cosmic.sector == 0 and expedition.bodies[0].visible and expedition.camera.transform.is_equal_approx(neptune_pose), "Back returns exactly to the last solar position")
	var exact_end_pose: Transform3D = expedition.camera.transform
	var ascent_fixture := load("res://assets/learning/research_films/erde.ogv") as VideoStream
	_check(expedition.begin_launch_preview(ascent_fixture, exact_end_pose), "an offline stream can cover a prewarmed 3D cockpit")
	_check(expedition.launch.is_playing() and not expedition.map_page.visible and expedition.cockpit.visible, "film locks controls; cockpit is ready below")
	expedition.throttle.button_down.emit()
	_check(not expedition.flight.thrust, "controls cannot move the ship during the film")
	var same_camera: int = expedition.camera.get_instance_id()
	expedition.launch.finished.emit()
	_check(expedition.launch_completed and not expedition.launch.visible and expedition.map_page.visible, "finished signal hands over to live navigation")
	_check(expedition.camera.get_instance_id() == same_camera and expedition.camera.transform.is_equal_approx(exact_end_pose), "first interactive 3D pose matches the handoff contract without a reload")
	_check(expedition.navigation.text.contains("Kurs") and expedition.navigation.text.contains("Tempo"), "navigation shows the actual heading and speed")
	_check(not expedition.begin_launch_preview(ascent_fixture, exact_end_pose), "one ascent per scene; duplicate finish or play cannot reset the ship")
	var final_solar_course: Vector3 = expedition.flight.forward()
	var fwd_touch := InputEventScreenTouch.new()
	fwd_touch.index = 1
	fwd_touch.pressed = true
	await process_frame
	await process_frame
	fwd_touch.position = expedition.throttle.get_global_rect().get_center()
	expedition._input(fwd_touch)
	var left: Button = expedition.steering_pad.get_child(0)
	var course_touch := InputEventScreenTouch.new()
	course_touch.index = 2
	course_touch.pressed = true
	course_touch.position = left.get_global_rect().get_center()
	expedition._input(course_touch)
	expedition._process(0.05)
	_check(expedition.flight.thrust and expedition.held_directions.has(left), "two fingers provide simultaneous thrust and steering")
	_check(not expedition.flight.forward().is_equal_approx(final_solar_course), "the course arrow turns the actual ship")
	course_touch.pressed = false
	expedition._input(course_touch)
	_check(expedition.held_directions.is_empty() and expedition.flight.thrust, "releasing the arrow does not release the second finger on thrust")
	var expected_course: Vector3 = expedition.flight.forward()
	expedition._drag(Vector2(90, -50))
	_check(expedition.flight.forward().is_equal_approx(expected_course), "looking sideways keeps the changed heading")
	var before_thrust: Vector3 = expedition.camera.position
	expedition.flight.step(expedition.camera, 0.05, true)
	var moved_by: Vector3 = expedition.camera.position - before_thrust
	_check(moved_by.normalized().dot(expected_course) > 0.999 and moved_by.normalized().dot(-expedition.camera.basis.z) < 0.98, "actual displacement follows the ship, not the looking direction")
	fwd_touch.pressed = false
	expedition._input(fwd_touch)
	expedition.throttle.button_down.emit()
	expedition.brake.button_down.emit()
	expedition.flight.step(expedition.camera, 0.3, true)
	_check(is_zero_approx(expedition.flight.speed) and expedition.flight.braking, "active brake overrides simultaneous thrust")
	expedition.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	_check(not expedition.flight.thrust and not expedition.flight.braking and expedition.fingers.is_empty(), "focus loss releases all controls")
	expedition._center_cockpit_look()
	_check(expedition.flight.forward().is_equal_approx(-expedition.camera.basis.z), "centering the view does not change direction")
	expedition._drag(Vector2(88, 52))
	var before_scale: Transform3D = expedition.camera.transform
	expedition._set_scale(1)
	var cosmic_course: Vector3 = expedition.flight.forward()
	expedition._drag(Vector2(-73, 21))
	_check(expedition.flight.forward().is_equal_approx(cosmic_course), "galaxy scale obeys the same separated camera contract")
	expedition._set_scale(0)
	_check(expedition.camera.transform.is_equal_approx(before_scale) and expedition.flight.forward().is_equal_approx(expected_course), "scale return restores both solar view and independent heading")
	var model = preload("res://scripts/learning/weltraum/gravity_model.gd")
	var orbit: Dictionary = model.simulate("orbit")
	var flyby: Dictionary = model.simulate("flyby")
	_check(absf(orbit.closest - 3.0) < 0.01, "orbit stays close to the teaching-model radius")
	_check(flyby.closest > model.HORIZON, "flyby remains outside the horizon")
	_check(model.simulate("capture").points == model.simulate("capture").points, "same launch reproduces its trajectory")
	_check(model.simulate("unsupported").is_empty(), "invalid preset has no trajectory")
	expedition.queue_free()
	await process_frame
	print("[Expedition] checks=%d failures=%d" % [checks, failures])
	quit(0 if failures == 0 else 1)
