extends SceneTree
## Layout/input integration against the actual expedition scene. Does not
## replace physical touch, raster/animation or frame-time checks on Android.
const EXPEDITION := preload("res://scenes/learning/space_expedition.tscn")
var checks := 0
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("[6DOF UI] FAIL: " + message)

func _finger(node: Node, button: Button, index: int, down: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.pressed = down
	event.position = button.get_global_rect().get_center()
	node._input(event)

func _key(node: Node, keycode: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.pressed = down
	event.keycode = keycode
	node._input(event)

func _find_label(root_node: Node, label_text: String) -> bool:
	if root_node is Button and root_node.text == label_text:
		return true
	for child in root_node.get_children():
		if _find_label(child, label_text):
			return true
	return false

func _run() -> void:
	AudioServer.set_bus_mute(0, true)
	var router := root.get_node("SceneRouter")
	router.launch_options = {"reduceAnimations": false, "soundEnabled": false}
	var expedition := EXPEDITION.instantiate()
	root.add_child(expedition)
	await process_frame
	_check(expedition.arrival_overlay.visible and expedition.arrival_clock >= 0.0 and expedition.launch.stream == null, "normal boot uses the actual 3D arrival fallback, not missing film media")
	_check(expedition.stage.visible and not expedition.map_page.visible and expedition.arrival_skip.visible, "3D arrival has a visible skip to controls")
	expedition.arrival_skip.pressed.emit()
	_check(expedition._flight_open() and expedition.map_page.visible and expedition.camera.transform.is_equal_approx(expedition.WINDOW_POSE), "skip enters the authored 3D viewport with manual flight")
	_check(_find_label(expedition.atlas, "Startfilm ansehen") == (ResourceLoader.exists(expedition.ASCENT_STREAM_PATH, "VideoStream") and ResourceLoader.exists(expedition.ASCENT_LAST_FRAME_PATH, "Texture2D")), "optional film is only offered if both media files are available")
	for display_size: Vector2i in [Vector2i(1280, 720), Vector2i(960, 432), Vector2i(820, 715), Vector2i(640, 360), Vector2i(360, 640)]:
		root.content_scale_size = display_size
		root.size = display_size
		for _frame in 5:
			await process_frame
		var put_in_bounds := true
		var disjoint := true
		var views: Array[Rect2] = []
		var targets: Array = expedition.heading_controls.keys() + expedition.motion_buttons.keys() + expedition.roll_buttons.keys() + [expedition.throttle, expedition.brake, expedition.speed_button, expedition.guided, expedition.spotlight_button, expedition.scale_button]
		for button: Button in targets:
			var rect := button.get_global_rect()
			put_in_bounds = put_in_bounds and button.is_visible_in_tree() and root.get_visible_rect().encloses(rect) and rect.size.y >= 48.0
			for view in views:
				disjoint = disjoint and not view.intersects(rect)
			views.append(rect)
		_check(put_in_bounds, "all controls fit and are at least 48 px on %s" % str(display_size))
		_check(disjoint, "hold and action buttons do not overlap on %s" % str(display_size))

	root.size = Vector2i(960, 540)
	root.content_scale_size = root.size
	for _frame in 5:
		await process_frame
	var target: Vector3 = expedition.camera.position
	var basis: Basis = expedition.camera.basis
	_finger(expedition, expedition.throttle, 9, true)
	var drift_up: Button = expedition.motion_buttons.find_key(Vector3.UP)
	_finger(expedition, drift_up, 13, true)
	for _t in 15:
		expedition._process(0.025)
	var moved: Vector3 = expedition.camera.position - target
	_check(moved.dot(-basis.z) > 0.5 and moved.dot(basis.y) > 0.5, "two touches combine forward thrust and upward translation")
	_finger(expedition, drift_up, 13, false)
	_check(expedition.flight.thrust and expedition.held_motion.is_empty(), "releasing lateral input preserves independent thrust")
	var roll_left: Button = expedition.roll_buttons.find_key(-1.0)
	_finger(expedition, roll_left, 13, true)
	for _t in 15:
		expedition._process(0.025)
	_check(expedition.flight.ship_basis.y.dot(basis.y) < 0.9 and expedition.flight.thrust, "second finger can roll the 3D ship while thrust is held")
	expedition.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	_check(expedition.fingers.is_empty() and expedition.held_roll.is_empty() and not expedition.flight.thrust and expedition.flight.velocity.is_zero_approx(), "focus loss releases simultaneous rotation and translation")

	for i in 3:
		expedition.speed_button.pressed.emit()
		_check(expedition.flight.speed_grade == (i + 2) % 3, "speed switch changes actual controller grade")
	expedition._toggle_atlas()
	var prior: Transform3D = expedition.camera.transform
	expedition.planet_buttons[7].pressed.emit()
	_check(expedition.beacon_target == 7 and expedition.flight.mode == expedition.FLIGHT.Mode.FREE and expedition.camera.transform.is_equal_approx(prior), "Atlas selection never kicks off an autopilot")
	expedition.guided.pressed.emit()
	_check(expedition.flight.mode == expedition.FLIGHT.Mode.APPROACH, "autopilot only starts on deliberate action")
	_key(expedition, KEY_S, true)
	expedition._process(0.025)
	_check(expedition.flight.mode == expedition.FLIGHT.Mode.FREE and expedition.flight.velocity.dot(expedition.flight.ship_basis.z) > 0.1, "reverse immediately cancels autopilot and flies manually")
	_key(expedition, KEY_S, false)
	expedition.guided.pressed.emit()
	expedition._toggle_atlas()
	_check(expedition.flight.mode == expedition.FLIGHT.Mode.FREE, "opening Atlas cancels a prior automated flight")
	expedition.planet_buttons[3].pressed.emit()
	var film_pose: Transform3D = expedition.camera.transform
	expedition.play_film("earth_day")
	expedition.close_films()
	_check(expedition.beacon_target == 3 and expedition.camera.transform.is_equal_approx(film_pose), "closing offline film keeps selected beacon and resumes exact ship pose")
	var rebase_threshold: float = expedition.FLIGHT.REBASE_DISTANCE
	expedition.camera.position = Vector3(80, 120, rebase_threshold + 10)
	var earth_before: Vector3 = expedition.bodies[2].position - expedition.camera.position
	expedition._process(0.0)
	_check(expedition.cosmic.sector == 0 and expedition.camera.position.length() < 0.01 and expedition.flight.origin.length() > rebase_threshold, "flying beyond the former boundary does not jump to a different scale")
	_check((expedition.bodies[2].position - expedition.camera.position).is_equal_approx(earth_before) and expedition.bodies[2].position.is_equal_approx(expedition.flight.center(2)), "visual planet and collision centre move together during rebase")
	var world_before: Vector3 = expedition.camera.position + expedition.flight.origin
	expedition._set_scale(1)
	expedition.camera.position = Vector3.BACK * (rebase_threshold + 50)
	expedition._step_cosmic(0.001)
	_check(expedition.cosmic.sector == 1 and expedition.flight.origin.z > rebase_threshold and expedition.cosmic.position.z < -rebase_threshold, "Milky Way rebase preserves its drawable sky objects")
	expedition._set_scale(0)
	_check((expedition.camera.position + expedition.flight.origin).is_equal_approx(world_before) and expedition.beacon_target == 3, "return restores solar coordinates and planet beacon")
	expedition.queue_free()
	await process_frame
	print("[6DOF UI] checks=%d failures=%d" % [checks, failures])
	quit(1 if failures else 0)
