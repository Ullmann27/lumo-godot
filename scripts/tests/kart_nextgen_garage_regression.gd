extends SceneTree
## Drives the production Kart entry, native selection and two-contact preview.
## --capture requires a renderer and writes actual pixels, never a headless image.
var checks := 0
var failures: Array[String] = []
var capture := false
var game
var output := "res://exports/nextgen-garage"
var records: Array[Dictionary] = []


func _initialize() -> void:
	capture = "--capture" in OS.get_cmdline_user_args()
	if not OS.get_environment("LUMO_CAPTURE_DIR").is_empty():
		output = OS.get_environment("LUMO_CAPTURE_DIR")
	call_deferred("_run")


func _check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures.append(label)
		push_error("[NextGenGarage] " + label)


func _settle(frames: int = 5) -> void:
	for _frame in range(frames):
		await process_frame
	if capture:
		await RenderingServer.frame_post_draw


func _tap(button: Control) -> void:
	_check(button.is_visible_in_tree(), str(button.name) + " is visible before touch")
	var pixel: Vector2 = (
		button.get_global_rect().get_center() * Vector2(root.size) / root.get_visible_rect().size
	)
	await _touch(0, pixel, true)
	await _touch(0, pixel, false)
	await _settle()


func _touch(index: int, point: Vector2, down: bool, canceled: bool = false) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = point
	event.pressed = down
	event.canceled = canceled
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	await process_frame


func _drag(index: int, point: Vector2, relative: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = index
	event.position = point
	event.relative = relative
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	await process_frame


func _shot(label: String, menu) -> void:
	if not capture:
		return
	await _settle()
	var image := root.get_texture().get_image()
	_check(image != null and image.get_size() == root.size, label + " has actual requested raster")
	if image == null:
		return
	_check(image.save_png(output.path_join(label + ".png")) == OK, label + " PNG saved")
	records.append(
		{
			"name": label,
			"width": image.get_width(),
			"height": image.get_height(),
			"draw_calls": menu.preview_draw_calls(),
			"zoom": menu._camera_zoom,
			"selected_kart": menu.setup.kart,
			"host_behavior": menu.service_station.host.current_behavior,
			"renderer": RenderingServer.get_current_rendering_method()
		}
	)


func _host_visible_in_region(menu) -> void:
	var pixels := Vector2(menu.preview_viewport.size)
	var normalized: Rect2 = menu._visible_stage_region()
	var safe := Rect2(normalized.position * pixels, normalized.size * pixels)
	var outside := 0
	var points: Array[Vector3] = menu.service_station.subject_points()
	for point in points:
		if (
			menu.preview_camera.is_position_behind(point)
			or not safe.has_point(menu.preview_camera.unproject_position(point))
		):
			outside += 1
	_check(
		points.size() == 130 and outside == 0,
		"original standing body, ears and hands fit clear stage (%d outside)" % outside
	)
	var wheel_points: Array[Vector3] = menu.service_station.workbench_points()
	# Auftrag 18.11.: das gewählte Kart ist der Star der Bühne (Werkbank nur Hintergrund).
	var kart_outside := 0
	var kart_box := Rect2()
	var kart_points := 0
	for mesh in menu.preview_kart.find_children("*", "MeshInstance3D", true, false):
		if not mesh.is_visible_in_tree() or mesh.skin != null or mesh == menu.preview_kart.far_mesh:
			continue
		var bounds: AABB = mesh.get_aabb()
		for corner in range(8):
			var point: Vector3 = mesh.to_global(bounds.get_endpoint(corner))
			var screen: Vector2 = menu.preview_camera.unproject_position(point)
			if menu.preview_camera.is_position_behind(point) or not safe.has_point(screen):
				kart_outside += 1
			kart_box = Rect2(screen, Vector2.ZERO) if kart_points == 0 else kart_box.expand(screen)
			kart_points += 1
	_check(
		# „Groß“ misst sich an der knappen Seite der Bühne: im flachen Handy-Querformat ist
		# die Bühne nur ~90 dp hoch, dort füllt das Kart die Höhe statt 38 % der Breite.
		kart_points > 0 and kart_outside == 0
		and (kart_box.size.x >= safe.size.x * 0.38 or kart_box.size.y >= safe.size.y * 0.6),
		(
			"selected kart is large and complete in the clear stage (%d outside, %.0f%% wide; kart %s in stage %s, window %s)"
			% [kart_outside, 100.0 * kart_box.size.x / maxf(safe.size.x, 1.0), kart_box, safe, root.size]
		)
	)
	var skeleton: Skeleton3D = menu.service_station.host.skeleton
	var head_index := skeleton.find_bone("Head")
	_check(head_index >= 0, "original GLB Head joint identifies the facial silhouette")
	if head_index >= 0:
		var head := skeleton.to_global(skeleton.get_bone_global_rest(head_index).origin)
		var head_bounds := AABB(head - Vector3(0.40, 0.32, 0.32), Vector3(0.80, 0.64, 0.64))
		var head_rect := Rect2(
			menu.preview_camera.unproject_position(head_bounds.get_endpoint(0)), Vector2.ZERO
		)
		var wheel_rect := Rect2(
			menu.preview_camera.unproject_position(wheel_points[0]), Vector2.ZERO
		)
		for corner in range(8):
			head_rect = head_rect.expand(
				menu.preview_camera.unproject_position(head_bounds.get_endpoint(corner))
			)
			wheel_rect = wheel_rect.expand(
				menu.preview_camera.unproject_position(wheel_points[corner])
			)
		_check(
			not head_rect.intersects(wheel_rect),
			"balanced wheel remains beside the original face, not behind the head"
		)


func _run() -> void:
	if capture and DisplayServer.get_name() == "headless":
		push_error("[NextGenGarage] --capture requires real rendered pixels")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(output)
	var scene: PackedScene = load("res://scenes/games/kart_island.tscn")
	var host = root.get_node("HostBridge")
	for dimensions in [Vector2i(1280, 720), Vector2i(412, 915), Vector2i(2400, 1080)]:
		host._options["displayDensity"] = 2.625 if dimensions.x == 2400 else 1.0
		game = scene.instantiate()
		root.add_child(game)
		game.set_physics_process(false)
		await _settle()
		root.size = dimensions
		await _settle()
		game._apply_safe_area(Rect2(12, 16, 12, 20), Vector2(dimensions))
		# A cup has a fixed course list. Exercise individual selection in race mode.
		game.garage.setup.mode = "race"
		game.garage.setup.kart = "comet"
		game._show_reference_landing(true)
		await _settle()
		await _tap(game.reference_landing._navigation.get_node("Open_garage"))
		var menu = game.garage
		var station = menu.service_station
		_check(
			menu.step == 2 and station.host.is_visible_in_tree(),
			"production Garage entry reveals original standing host"
		)
		_check(
			station.host.is_usable() and station.host.skeleton.get_bone_count() == 65,
			"original imported 65-bone asset is live"
		)
		_check(
			not menu.preview_kart.lumo_animation.visible,
			"the same fox is not duplicated in his kart"
		)
		_check(
			(
				station.find_child("BalancedWheel", true, false) != null
				and station.find_child("ToolSteel", true, false) is MultiMeshInstance3D
			),
			"actual balancing wheel and batched workshop tools are installed"
		)
		_check(
			station.find_children("*", "CollisionObject3D", true, false).is_empty(),
			"workshop decoration adds no gameplay collider"
		)
		_host_visible_in_region(menu)
		_check(menu._horizon != null, "live LED wall is connected")
		for studio in range(3):
			menu.view_choice.item_selected.emit(7 + studio)
			await _settle()
			if menu._horizon != null:
				var expected := Color(menu.STUDIO_COLORS[studio][1])
				_check(menu._horizon.get_shader_parameter("rim") == expected, "studio palette reaches shader")
			await _shot("studio-%d-%dx%d" % [studio, dimensions.x, dimensions.y], menu)
		menu.view_choice.item_selected.emit(7)
		await _settle()
		await _shot("garage-%dx%d" % [dimensions.x, dimensions.y], menu)
		var original_host_id: int = station.host.get_instance_id()
		var previous_selection_count: int = station.selection_count
		var cards: GridContainer = menu.choices.get_child(0)
		var selected: Button = cards.get_node("KartCard_gecko_velo")
		menu.choices.get_parent().ensure_control_visible(selected)
		await _settle()
		await _tap(selected)
		_check(
			menu.setup.kart == "gecko_velo" and menu.preview_kart.kart_style == "gecko_velo",
			"native card touch changes actual selected kart"
		)
		_check(
			station.host.get_instance_id() == original_host_id, "host survives vehicle replacement"
		)
		_check(
			(
				station.selection_count == previous_selection_count + 1
				and station.host.current_behavior == "point_portal"
			),
			"new selection triggers one original explanatory gesture"
		)
		var before_wheel: float = station.balance_wheel.rotation.z
		station.advance(0.15)
		_check(
			not is_equal_approx(before_wheel, station.balance_wheel.rotation.z),
			"selection drives visible real wheel rotation"
		)
		await _shot("selection-%dx%d" % [dimensions.x, dimensions.y], menu)
		var preview_rect: Rect2 = menu.preview_container.get_global_rect()
		var region: Rect2 = menu._visible_stage_region()
		var center: Vector2 = (
			(preview_rect.position + preview_rect.size * region.get_center())
			* Vector2(root.size)
			/ root.get_visible_rect().size
		)
		var spread: float = minf(dimensions.x, dimensions.y) * 0.07
		var first := center - Vector2(spread, 0)
		var second := center + Vector2(spread, 0)
		var initial_angle: float = menu.preview_angle
		var initial_distance: float = menu.preview_camera.position.distance_to(menu._camera_focus)
		await _touch(3, first, true)
		await _touch(4, second, true)
		await _drag(4, second + Vector2(spread * 0.5, 0), Vector2(spread * 0.5, 0))
		_check(
			menu._pinch.captured and menu._camera_zoom < 1.0,
			"real two-contact drag zooms production camera"
		)
		_check(
			menu.preview_camera.position.distance_to(menu._camera_focus) < initial_distance,
			"pinch moves the actual camera closer"
		)
		await _touch(4, second + Vector2(spread * 0.5, 0), false)
		await _drag(3, first + Vector2(20, 0), Vector2(20, 0))
		await _touch(3, first + Vector2(20, 0), false)
		_check(
			(
				is_equal_approx(menu.preview_angle, initial_angle)
				and not menu.rotate_drag
				and menu._preview_touch_index == -1
			),
			"remaining pinch finger cannot become a drag or click"
		)
		_check(
			menu.step == 2 and menu.setup.kart == "gecko_velo",
			"pinch release does not alter selection or navigate"
		)
		await _shot("zoom-%dx%d" % [dimensions.x, dimensions.y], menu)
		await _touch(5, center, true)
		await _drag(5, center + Vector2(35, 0), Vector2(35, 0))
		await _touch(5, center + Vector2(35, 0), false)
		_check(
			not is_equal_approx(menu.preview_angle, initial_angle),
			"fresh single-finger gesture still rotates actual kart"
		)
		menu.reduced_motion = true
		menu._sync_workshop_host()
		station.react_to_selection()
		var reduced_angle: float = station.balance_wheel.rotation.z
		station.advance(0.3)
		_check(
			(
				is_equal_approx(reduced_angle, station.balance_wheel.rotation.z)
				and not station.host.player.is_playing()
			),
			"reduced motion freezes wheel and authored character clip"
		)
		menu.reduced_motion = false
		menu._sync_workshop_host()
		menu._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
		_check(
			station.host.suspended and not station.host.visible and menu._pinch.contacts.is_empty(),
			"background clears gesture and suspends original host"
		)
		menu._notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
		menu._sync_workshop_host()
		_check(
			station.host.visible and not station.host.suspended,
			"return restores the active workshop host"
		)
		await _tap(menu.step_buttons[1])
		_check(
			not station.host.visible and menu.preview_kart.lumo_animation.visible,
			"driver inspection restores actual seated driver without duplicate fox"
		)
		_check(
			is_equal_approx(menu._camera_zoom, 1.0), "new section restores complete default framing"
		)
		await _tap(menu.step_buttons[3])
		_check(
			menu.choices.get_child_count() == preload("res://scripts/games/kart_catalog.gd").TRACKS.size(),
			"all production tracks of the catalogue remain selectable"
		)
		var first_world = menu.track_stage.card_for(str(menu.CATALOG.TRACKS[0].id))
		_check(first_world != null, "first route has a production card")
		if first_world == null:
			game.queue_free()
			await _settle()
			continue
		_check(
			(
				menu.choices.get_parent().scroll_vertical == 0
				and menu.choices.get_parent().get_global_rect().encloses(
					first_world.title_label.get_global_rect()
				)
			),
			"switching from a scrolled garage reveals the complete first track title"
		)
		_check(
			first_world.progress_label.is_visible_in_tree() and first_world.progress_label.text.contains("von 3 Zielen"),
			"track goal remains visible in the compact native world card"
		)
		_check(
			(
				first_world.progress_label.get_line_count() <= 2
				and first_world.get_global_rect().encloses(
					first_world.progress_label.get_global_rect()
				)
			),
			"track goal fits its real native card without overlapping adjacent choices"
		)
		await _shot("track-goals-%dx%d" % [dimensions.x, dimensions.y], menu)
		game.queue_free()
		await _settle()
	if capture:
		var manifest := FileAccess.open(output.path_join("capture.json"), FileAccess.WRITE)
		_check(manifest != null, "capture manifest can be written")
		if manifest != null:
			manifest.store_string(JSON.stringify(records, "\t"))
			manifest.close()
	print(
		"[NextGenGarage] ",
		"PASS" if failures.is_empty() else "FAIL",
		" ",
		checks,
		" checks; captures=",
		records.size()
	)
	quit(0 if failures.is_empty() else 1)
