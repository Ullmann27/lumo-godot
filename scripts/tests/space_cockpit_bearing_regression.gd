extends SceneTree
const EXPEDITION := preload("res://scenes/learning/space_expedition.tscn")
var checks := 0
var failures := 0
func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("[Bearing] FAIL: " + label)

func _run() -> void:
	AudioServer.set_bus_mute(0, true)
	var scene := EXPEDITION.instantiate()
	root.add_child(scene)
	await process_frame
	_check(not scene.beacon_row.is_visible_in_tree() and scene.arrival_overlay.visible, "3D approach has no competing cockpit controls")
	scene.arrival_skip.pressed.emit()
	_check(scene.beacon_row.is_visible_in_tree() and scene.beacon_button.text == "Ziel: Erde", "normal entry exposes the Earth beacon when the pilot takes control")
	_check(scene.beacon_label.text == "Peilung: Kurs halten", "opening pose is aligned to Earth")
	var place: Vector3 = scene.camera.position
	var course: Vector3 = scene.flight.forward()
	var copy: String = scene.beacon_label.text
	scene._drag(Vector2(155, 70))
	scene._update_beacon()
	_check(scene.beacon_label.text == copy and scene.flight.forward().is_equal_approx(course), "sideways camera look does not change bearing to the target")
	_check(not (-scene.camera.basis.z).is_equal_approx(course), "the separate camera actually turned")
	scene.beacon_button.pressed.emit()
	_check(scene.beacon_target == 3 and scene.beacon_button.text == "Ziel: Mars", "pressing the real button picks the next destination")
	_check(scene.camera.position.is_equal_approx(place) and scene.flight.forward().is_equal_approx(course) and scene.planet == 2, "picking a beacon doesn't steer, teleport, or change the learning destination")
	scene.beacon_button.pressed.emit()
	scene.beacon_button.pressed.emit()
	_check(scene.beacon_target == 5, "a child can set Saturn as a fixed goal")
	var target: Vector3 = scene.flight.center(5)
	scene.flight.yaw = 0.0
	scene.flight.pitch = 0.0
	for entry in [[Vector3(-10, -10, 10), "rechts hoch"], [Vector3(10, 10, 10), "links runter"], [Vector3(0, 0, -18), "Ziel hinter dir · umdrehen"], [Vector3(0, -18, 0), "hoch"], [Vector3(0, 18, 0), "runter"], [Vector3(0, 0, 0.5), "Ziel ganz nah"]]:
		scene.camera.position = target + entry[0]
		scene._update_beacon()
		_check(scene.beacon_label.text.ends_with(entry[1]), "expected direction: " + entry[1])
	scene.camera.position = target + Vector3(0.7, 0, 15)
	scene._update_beacon()
	_check(scene.beacon_label.text.ends_with("Kurs halten"), "small course noise does not ask a child to overcorrect")
	scene.camera.position = target + Vector3(-12, 0, 12)
	scene.flight.steer(scene.camera, Vector2(157, 0))
	scene._update_beacon()
	_check(scene.beacon_label.text.ends_with("Kurs halten"), "real steering, unlike a swipe, changes the guidance")
	scene.throttle.button_down.emit()
	var before_move: Vector3 = scene.camera.position
	scene._process(0.05)
	scene.throttle.button_up.emit()
	_check(scene.camera.position.distance_to(before_move) > 0.0001, "thrust still pushes the real 3D camera toward the selected bearing")
	scene._toggle_atlas()
	_check(not scene.beacon_row.is_visible_in_tree(), "Atlas does not show flight instrumentation")
	scene._toggle_atlas()
	_check(scene.beacon_row.is_visible_in_tree() and scene.beacon_button.text == "Ziel: Saturn", "reopening the cockpit keeps the chosen target")
	scene._set_scale(1)
	_check(not scene.beacon_row.is_visible_in_tree(), "solar navigation is not falsely shown at galaxy scale")
	scene._set_scale(0)
	_check(scene.beacon_row.is_visible_in_tree() and scene.beacon_target == 5, "return to solar scale restores the same goal")
	scene._start_tour()
	_check(not scene.beacon_row.is_visible_in_tree(), "learning clips don't display flight guidance")
	scene._end_tour()
	_check(scene.beacon_row.is_visible_in_tree(), "closing a clip restores guidance")
	scene.flight.yaw = 0.0
	scene.flight.pitch = 0.0
	scene.camera.position = target + Vector3(0, 0, -18)
	scene._update_beacon()
	for dims in [Vector2i(960, 540), Vector2i(1200, 540), Vector2i(960, 432), Vector2i(540, 420)]:
		root.content_scale_size = dims
		root.size = dims
		await process_frame
		await process_frame
		_check(scene.safe_area.get_global_rect().encloses(scene.beacon_row.get_global_rect()) and scene.beacon_button.size.x > 0 and scene.beacon_label.size.x > 140.0, "direction panel stays inside safe bounds at %s" % dims)
		_check(root.get_visible_rect().encloses(scene.safe_area.get_global_rect()), "resized safe area is inside the real viewport at %s" % dims)
		var font: Font = scene.beacon_label.get_theme_font("font")
		var font_size: int = scene.beacon_label.get_theme_font_size("font_size")
		var full_line: Vector2 = font.get_string_size(scene.beacon_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
		_check(full_line.x <= scene.beacon_label.size.x and full_line.y <= scene.beacon_label.size.y, "full standard instruction fits horizontally and vertically at %s" % dims)
	for _i in 3:
		scene.beacon_button.pressed.emit()
	_check(scene.beacon_target == 8 and scene.beacon_button.text == "Ziel: Sonne", "all solar destinations include the Sun")
	scene.beacon_button.pressed.emit()
	_check(scene.beacon_target == 9 and scene.beacon_button.text == "Ziel: Mond", "a child can set an independent lunar beacon")
	scene.beacon_button.pressed.emit()
	_check(scene.beacon_target == 10 and scene.beacon_button.text == "Ziel: Vesta", "a child can set an independent asteroid beacon")
	scene.beacon_button.pressed.emit()
	_check(scene.beacon_target == -1 and scene.beacon_label.text == "Peilung aus", "the child can turn the beacon off")
	scene.beacon_button.pressed.emit()
	_check(scene.beacon_target == 0 and scene.beacon_button.text == "Ziel: Merkur", "off can be re-enabled without restarting")
	scene.select_planet(6)
	_check(not scene.beacon_row.is_visible_in_tree(), "guided tours don't claim manual steering")
	scene.queue_free()
	await process_frame
	var router := root.get_node("SceneRouter")
	router.launch_options = {"reduceAnimations": true}
	scene = EXPEDITION.instantiate()
	root.add_child(scene)
	await process_frame
	_check(scene.beacon_row.is_visible_in_tree() and not scene.arrival_overlay.visible, "reduced motion goes straight to the same static directional help")
	print("[Bearing] checks=%s failures=%s" % [checks, failures])
	quit(1 if failures else 0)
