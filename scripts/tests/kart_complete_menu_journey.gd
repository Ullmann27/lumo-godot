extends SceneTree
## Real production owner, real touch input, all five setup pages and settings.
## Desktop GL fixtures are not a physical Android performance measurement.
var game
var output := "res://exports/sol-menu-journey"
var captures: Array[Dictionary] = []


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="):
			output = arg.trim_prefix("--output=")
	call_deferred("_run")


func _settle(frames := 2) -> void:
	# Input and layout need processed engine frames. Expensive synchronized
	# llvmpipe readbacks are reserved for actual screenshots, not each tap.
	for index in range(frames):
		await process_frame


func _tap(control: Control) -> void:
	if not (is_instance_valid(control)):
		push_error("[CompleteMenuJourney] FAIL: " + str("Journey control is missing"))
		quit(1)
		return
	var ancestor: Node = control.get_parent()
	while ancestor != null:
		if ancestor is ScrollContainer:
			ancestor.ensure_control_visible(control)
		ancestor = ancestor.get_parent()
	await _settle()
	print("[CompleteMenuJourney] TAP ", control.name, " window=", root.size)
	var rect := control.get_global_rect()
	if not (control.is_visible_in_tree()):
		push_error("[CompleteMenuJourney] FAIL: " + str("Journey tried an invisible control"))
		quit(1)
		return
	print("[CompleteMenuJourney] BOUNDS ", rect, " viewport=", root.get_visible_rect())
	if not (root.get_visible_rect().grow(1).encloses(rect)):
		push_error("[CompleteMenuJourney] FAIL: " + str("Control must fit before a real tap: " + str(control.name)))
		quit(1)
		return
	var scale: Vector2 = Vector2(root.size) / root.get_visible_rect().size
	if not (rect.size.y * scale.y >= 47.9):
		push_error("[CompleteMenuJourney] FAIL: " + str("Touch target is smaller than 48dp: " + str(control.name)))
		quit(1)
		return
	if not (rect.size.x * scale.x >= 47.9):
		push_error("[CompleteMenuJourney] FAIL: " + str("Touch target is narrower than 48dp: " + str(control.name)))
		quit(1)
		return
	# The target must also be hittable through every enclosing scroll viewport.
	ancestor = control.get_parent()
	while ancestor != null:
		if ancestor is ScrollContainer:
			if not (ancestor.get_global_rect().has_point(rect.get_center())):
				push_error("[CompleteMenuJourney] FAIL: " + str("Touch center is clipped by a scroll container: " + str(control.name)))
				quit(1)
				return
		ancestor = ancestor.get_parent()
	for pressed in [true, false]:
		var event := InputEventScreenTouch.new()
		event.index = 3
		event.position = rect.get_center() * scale
		event.pressed = pressed
		Input.parse_input_event(event)
		await process_frame
	await _settle()


func _capture(label: String) -> void:
	await RenderingServer.frame_post_draw
	var name := "%s-%dx%d.png" % [label, root.size.x, root.size.y]
	if not (root.get_texture().get_image().save_png(output.path_join(name)) == OK):
		push_error("[CompleteMenuJourney] FAIL: " + str("root.get_texture().get_image().save_png(output.path_join(name)) == OK"))
		quit(1)
		return
	captures.append({"image": name, "size": [root.size.x, root.size.y],
		"step": game.garage.step, "setup": game.garage.setup.duplicate(true),
		"renderer": RenderingServer.get_current_rendering_method(),
		"engine": Engine.get_version_info().string, "physical_android": false})


func _assert_live_landing() -> void:
	# The current spatial menu shares its original 3D stage with the landing.
	# Hide the setup controls, not the live Kart or its rendering target.
	if not (game.reference_landing.is_visible_in_tree()):
		push_error("[CompleteMenuJourney] FAIL: " + str("Landing must be visible"))
		quit(1)
		return
	if not (game.garage.is_visible_in_tree() and game.garage._landing_active):
		push_error("[CompleteMenuJourney] FAIL: " + str("Landing must retain its live shared stage"))
		quit(1)
		return
	if not (game.garage.preview_viewport.render_target_update_mode == SubViewport.UPDATE_ALWAYS):
		push_error("[CompleteMenuJourney] FAIL: " + str("The live landing preview must render"))
		quit(1)
		return
	if not (is_instance_valid(game.garage.preview_kart) and game.garage.preview_kart.is_visible_in_tree()):
		push_error("[CompleteMenuJourney] FAIL: " + str("Landing must show the real selected kart"))
		quit(1)
		return
	for control in game.garage._stage_controls:
		if not (not control.is_visible_in_tree()):
			push_error("[CompleteMenuJourney] FAIL: " + str("Setup controls must not intercept landing input"))
			quit(1)
			return
	if not (not game.garage._selection_surface.is_visible_in_tree()):
		push_error("[CompleteMenuJourney] FAIL: " + str("not game.garage._selection_surface.is_visible_in_tree()"))
		quit(1)
		return
	if not (not game.garage.view_choice.is_visible_in_tree()):
		push_error("[CompleteMenuJourney] FAIL: " + str("not game.garage.view_choice.is_visible_in_tree()"))
		quit(1)
		return


func _run() -> void:
	if not (DisplayServer.get_name() != "headless"):
		push_error("[CompleteMenuJourney] FAIL: " + str("DisplayServer.get_name() != \"headless\""))
		quit(1)
		return
	if not (DirAccess.make_dir_recursive_absolute(output) == OK):
		push_error("[CompleteMenuJourney] FAIL: " + str("Cannot create journey output"))
		quit(1)
		return
	game = load("res://scenes/games/kart_island.tscn").instantiate()
	game.lightweight = true
	root.add_child(game)
	game.set_physics_process(false)
	await _settle(6)
	for dimensions in [Vector2i(640, 360), Vector2i(320, 740), Vector2i(840, 960), Vector2i(1280, 720)]:
		root.size = dimensions
		await _settle(6)
		print("[CompleteMenuJourney] SIZE requested=", dimensions, " actual=", root.size)
		game.reduced_motion = true
		game.garage.reduced_motion = true
		game.garage.stars = 60 # Explicit render/unlock fixture, no child progress write.
		game.garage._refresh()
		game._show_reference_landing()
		await _settle(6)
		print("[CompleteMenuJourney] LANDING inherited_scale=",
			game.reference_landing.get_global_transform().get_scale(),
			" physical_window=", game.reference_landing.get_window().size,
			" canvas=", root.get_visible_rect().size)
		_assert_live_landing()
		await _tap(game.reference_landing.find_child("Dock_race", true, false))
		if not (game.reference_landing._overlay.is_visible_in_tree()):
			push_error("[CompleteMenuJourney] FAIL: " + str("Race kinds overlay must open"))
			quit(1)
			return
		await _tap(game.reference_landing._overlay.find_child("Mode_time_trial", true, false))
		if not (game.garage.setup.mode == "time_trial" and game.reference_landing.current_mode == "time_trial"):
			push_error("[CompleteMenuJourney] FAIL: " + str("game.garage.setup.mode == \"time_trial\" and game.reference_landing.current_mode == \"time_trial\""))
			quit(1)
			return
		var quick_start: Control = game.reference_landing._overlay.find_child("LiveQuickStart", true, false)
		if not (is_instance_valid(quick_start) and quick_start.is_visible_in_tree()):
			push_error("[CompleteMenuJourney] FAIL: " + str("Race overlay must contain a visible start button"))
			quit(1)
			return
		if not (root.get_visible_rect().grow(1).encloses(quick_start.get_global_rect())):
			push_error("[CompleteMenuJourney] FAIL: " + str("root.get_visible_rect().grow(1).encloses(quick_start.get_global_rect())"))
			quit(1)
			return
		await _tap(game.reference_landing._overlay.find_child("CloseOverlay", true, false))
		if not (not game.reference_landing._overlay.visible):
			push_error("[CompleteMenuJourney] FAIL: " + str("Race overlay must close before opening settings"))
			quit(1)
			return
		if not (game.garage.setup.mode == "time_trial"):
			push_error("[CompleteMenuJourney] FAIL: " + str("Closing the overlay must retain the mode"))
			quit(1)
			return
		await _tap(game.reference_landing.find_child("Landing_settings", true, false))
		if not (game.menu_settings_open and game.modal.visible):
			push_error("[CompleteMenuJourney] FAIL: " + str("game.menu_settings_open and game.modal.visible"))
			quit(1)
			return
		if not (game.menu_active and not is_instance_valid(game.player)):
			push_error("[CompleteMenuJourney] FAIL: " + str("game.menu_active and not is_instance_valid(game.player)"))
			quit(1)
			return
		var was_muted: bool = game.muted
		await _tap(game.modal_column.get_node("AudioToggle"))
		if not (game.muted != was_muted):
			push_error("[CompleteMenuJourney] FAIL: " + str("Menu audio control must change real preferences"))
			quit(1)
			return
		var detail: Button = game.modal_column.get_node("GraphicsProfileToggle")
		var performance := root.get_node("PerformanceManager")
		var quality_choices: Array[String] = LumoQuality.TIERS if performance.get_script().software_rendered_mobile() else LumoQuality.GRAPHICS_CHOICES
		var choices := quality_choices
		var current: int = choices.find(game._graphics_choice())
		for _step in choices:
			await _tap(detail)
			current = (current + 1) % choices.size()
			var choice: String = choices[current]
			if not (detail.text == "Grafik: " + LumoQuality.GRAPHICS_LABELS[choice]):
				push_error("[CompleteMenuJourney] FAIL: " + str("detail.text == \"Grafik: \" + LumoQuality.GRAPHICS_LABELS[choice]"))
				quit(1)
				return
			if not (game._graphics_choice() == choice and game.menu_active):
				push_error("[CompleteMenuJourney] FAIL: " + str("game._graphics_choice() == choice and game.menu_active"))
				quit(1)
				return
			if not (root.get_node("SettingsStore").get_graphics_choice() == choice):
				push_error("[CompleteMenuJourney] FAIL: " + str("root.get_node(\"SettingsStore\").get_graphics_choice() == choice"))
				quit(1)
				return
			if not (game.graphics_profile == LumoQuality.base_tier(choice)):
				push_error("[CompleteMenuJourney] FAIL: " + str("game.graphics_profile == LumoQuality.base_tier(choice)"))
				quit(1)
				return
		if not (not is_instance_valid(game.player)):
			push_error("[CompleteMenuJourney] FAIL: " + str("Menu preferences must not build or mutate a race"))
			quit(1)
			return
		var old_gas: bool = game.auto_gas
		await _tap(game.modal_column.get_node("GasModeToggle"))
		if not (game.auto_gas != old_gas):
			push_error("[CompleteMenuJourney] FAIL: " + str("game.auto_gas != old_gas"))
			quit(1)
			return
		var preferences := ConfigFile.new()
		if not (preferences.load(game.PREFERENCES) == OK):
			push_error("[CompleteMenuJourney] FAIL: " + str("preferences.load(game.PREFERENCES) == OK"))
			quit(1)
			return
		if not (preferences.get_value("race", "auto_gas") == game.auto_gas):
			push_error("[CompleteMenuJourney] FAIL: " + str("preferences.get_value(\"race\", \"auto_gas\") == game.auto_gas"))
			quit(1)
			return
		if not (preferences.get_value("race", "muted") == game.muted):
			push_error("[CompleteMenuJourney] FAIL: " + str("preferences.get_value(\"race\", \"muted\") == game.muted"))
			quit(1)
			return
		await _capture("settings")
		await _tap(game.menu_settings_navigation.get_node("CloseKartSettings"))
		if not (not game.modal.visible and not game.menu_settings_open):
			push_error("[CompleteMenuJourney] FAIL: " + str("not game.modal.visible and not game.menu_settings_open"))
			quit(1)
			return
		if not (game.reference_landing.current_mode == "time_trial"):
			push_error("[CompleteMenuJourney] FAIL: " + str("Settings must retain the chosen mode"))
			quit(1)
			return
		await _tap(game.reference_landing.find_child("Open_garage", true, false))
		if not (game.garage.step == 2 and not game.reference_landing.visible):
			push_error("[CompleteMenuJourney] FAIL: " + str("game.garage.step == 2 and not game.reference_landing.visible"))
			quit(1)
			return
		for step in range(5):
			await _tap(game.garage.step_buttons[step])
			if not (game.garage.step == step):
				push_error("[CompleteMenuJourney] FAIL: " + str("game.garage.step == step"))
				quit(1)
				return
			if not (not game.garage._landing_active and not game.reference_landing.visible):
				push_error("[CompleteMenuJourney] FAIL: " + str("not game.garage._landing_active and not game.reference_landing.visible"))
				quit(1)
				return
			if step == 0:
				await _tap(game.garage.choices.get_child(0).get_node("ModeCard_race"))
				if not (game.garage.setup.mode == "race"):
					push_error("[CompleteMenuJourney] FAIL: " + str("game.garage.setup.mode == \"race\""))
					quit(1)
					return
			elif step == 1:
				await _tap(game.garage.choices.get_node("DriverCard_rabbit"))
				if not (game.garage.setup.driver == "rabbit"):
					push_error("[CompleteMenuJourney] FAIL: " + str("game.garage.setup.driver == \"rabbit\""))
					quit(1)
					return
			elif step == 2:
				await _tap(game.garage.choices.get_child(0).get_node("KartCard_gecko_velo"))
				if not (game.garage.setup.kart == "gecko_velo"):
					push_error("[CompleteMenuJourney] FAIL: " + str("game.garage.setup.kart == \"gecko_velo\""))
					quit(1)
					return
			elif step == 3:
				var course_card: Control
				for card in game.garage.choices.get_children():
					if str(card.get("track_id")) == "sonnenhafen":
						course_card = card
						break
				await _tap(course_card)
				if not (game.garage.setup.track == "sonnenhafen"):
					push_error("[CompleteMenuJourney] FAIL: " + str("game.garage.setup.track == \"sonnenhafen\""))
					quit(1)
					return
				if not (game.garage.track_stage.is_visible_in_tree()
					and game.garage.track_stage.track_id == "sonnenhafen"):
					push_error("[CompleteMenuJourney] FAIL: " + str("Track gallery must show the selected real course"))
					quit(1)
					return
				await _tap(game.garage.track_stage.overview_button)
				if not (game.garage.track_stage.overview):
					push_error("[CompleteMenuJourney] FAIL: " + str("game.garage.track_stage.overview"))
					quit(1)
					return
				if not (is_instance_valid(game.garage.preview_world)
					and str(game.garage.preview_world.track_id) == "sonnenhafen"):
					push_error("[CompleteMenuJourney] FAIL: " + str("3D overview must contain the selected real course"))
					quit(1)
					return
				await _tap(game.garage.track_stage.overview_button)
				if not (not game.garage.track_stage.overview):
					push_error("[CompleteMenuJourney] FAIL: " + str("not game.garage.track_stage.overview"))
					quit(1)
					return
			else:
				await _tap(game.garage.choices.get_node("LevelCard_gemuetlich"))
				if not (game.garage.setup.difficulty == "gemuetlich"):
					push_error("[CompleteMenuJourney] FAIL: " + str("game.garage.setup.difficulty == \"gemuetlich\""))
					quit(1)
					return
			await _capture("setup-%d" % (step + 1))
			if not (root.get_visible_rect().grow(1).encloses(game.garage.next_button.get_global_rect())):
				push_error("[CompleteMenuJourney] FAIL: " + str("root.get_visible_rect().grow(1).encloses(game.garage.next_button.get_global_rect())"))
				quit(1)
				return
			# Every section now returns directly to the shared landing. Verify
			# the actual back button and retained selections from all five pages.
			var section_selection: Dictionary = game.garage.setup.duplicate(true)
			await _tap(game.garage.back_button)
			_assert_live_landing()
			if not (game.reference_landing.current_mode == str(section_selection.mode)):
				push_error("[CompleteMenuJourney] FAIL: " + str("game.reference_landing.current_mode == str(section_selection.mode)"))
				quit(1)
				return
			if not (game.garage.setup == section_selection):
				push_error("[CompleteMenuJourney] FAIL: " + str("Returning from setup page must preserve every choice"))
				quit(1)
				return
			if step < 4:
				await _tap(game.reference_landing.find_child("Open_garage", true, false))
				if not (game.garage.step == 2 and not game.reference_landing.visible):
					push_error("[CompleteMenuJourney] FAIL: " + str("game.garage.step == 2 and not game.reference_landing.visible"))
					quit(1)
					return
		var selected: Dictionary = game.garage.setup.duplicate(true)
		if not (game.reference_landing.visible and game.reference_landing.current_mode == "race"):
			push_error("[CompleteMenuJourney] FAIL: " + str("game.reference_landing.visible and game.reference_landing.current_mode == \"race\""))
			quit(1)
			return
		if dimensions == Vector2i(1280, 720):
			await _tap(game.reference_landing.find_child("Dock_race", true, false))
			if not (game.reference_landing._overlay.is_visible_in_tree()):
				push_error("[CompleteMenuJourney] FAIL: " + str("game.reference_landing._overlay.is_visible_in_tree()"))
				quit(1)
				return
			if not (game.reference_landing.current_mode == "race" and game.garage.setup == selected):
				push_error("[CompleteMenuJourney] FAIL: " + str("game.reference_landing.current_mode == \"race\" and game.garage.setup == selected"))
				quit(1)
				return
			await _tap(game.reference_landing._overlay.find_child("LiveQuickStart", true, false))
			if not (not game.menu_active and game.mode == "race"):
				push_error("[CompleteMenuJourney] FAIL: " + str("START must preserve the configured mode"))
				quit(1)
				return
			if not (game.selected_kart == selected.kart and is_instance_valid(game.player)):
				push_error("[CompleteMenuJourney] FAIL: " + str("game.selected_kart == selected.kart and is_instance_valid(game.player)"))
				quit(1)
				return
			if not (game.selected_driver == selected.driver and game.track_id == selected.track and game.difficulty == selected.difficulty):
				push_error("[CompleteMenuJourney] FAIL: " + str("Race must use all selected setup fields"))
				quit(1)
				return
			if not (game.opponents.size() == 5):
				push_error("[CompleteMenuJourney] FAIL: " + str("game.opponents.size() == 5"))
				quit(1)
				return
	game.queue_free()
	await _settle()
	var report := FileAccess.open(output.path_join("journey.json"), FileAccess.WRITE)
	if not (report != null):
		push_error("[CompleteMenuJourney] FAIL: " + str("Cannot open journey report"))
		quit(1)
		return
	report.store_string(JSON.stringify(captures, "  "))
	report.close()
	print("[CompleteMenuJourney] PASS: five real setup pages, preferences, 48dp touches, main-menu return and configured race")
	quit(0)
