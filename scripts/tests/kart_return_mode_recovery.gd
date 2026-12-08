extends SceneTree
# Structural race-result lifecycle check; no claim about rendered pixels.


func _initialize() -> void:
	_run.call_deferred()


func _frames(count: int) -> void:
	for _index in count:
		await process_frame


func _run() -> void:
	root.get_node("HostBridge")._options["childKey"] = "kart-mode-recovery-fixture"
	root.get_node("HostBridge")._options["displayDensity"] = 2.625
	root.size = Vector2i(1845, 1940)
	var game: Variant = load("res://scenes/games/kart_island.tscn").instantiate()
	root.add_child(game)
	game.lightweight = true
	game.set_physics_process(false)
	await _frames(3)
	game._show_reference_landing(true)
	game.garage.setup.mode = "race"
	game.garage.setup.driver = "fox"
	game.garage.setup.kart = "comet"
	game.garage.setup.track = "dino_schlucht"
	game.reference_landing.set_current_mode("race")
	game.reference_landing.quick_start.emit()
	if not is_instance_valid(game.race_root):
		quit(1)
		return
	game._end_preview()
	game.countdown = 0
	game.racing = true
	game.elapsed = 90.0
	game._finish(false)
	await _frames(2)
	var track_button: Node = game.modal_column.find_child("ResultSecondary", true, false)
	if not is_instance_valid(track_button):
		quit(2)
		return
	track_button.pressed.emit()
	await _frames(5)
	if is_instance_valid(game.race_root) or not is_instance_valid(game.garage) or game.garage.step != 3:
		quit(3)
		return
	game.garage.back_button.pressed.emit()
	await _frames(5)
	var garage: Variant = game.garage
	if not garage.preview_problem().is_empty() or garage.preview_kart.kart_style != "comet":
		quit(4)
		return
	# Simulate preview loss in the same frame as the child changes mode.
	garage.preview_kart.free()
	garage._home_mode = "race"
	garage.setup.mode = "time_trial"
	garage._queue_preview_return_check()
	garage._process(0.7)
	if (not garage.preview_problem().is_empty()
			or garage.preview_kart.kart_style != "comet"
			or garage.preview_repairs != ["kart_fehlt"]
			or garage.setup.mode != "time_trial"):
		printerr("[KartReturnMode] missing preview was not repaired on the same mode-change frame")
		quit(5)
		return
	game.queue_free()
	await _frames(3)
	print("[KartReturnMode] PASS result, previous world released, home reentry and missing-kart recovery")
	quit(0)
