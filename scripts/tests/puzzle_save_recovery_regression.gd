extends SceneTree
## A broken save never replaces the live puzzle and gets visible feedback.
const SCENE := "res://scenes/creative/puzzle_world.tscn"
const RESUME := "Gespeichertes Puzzle fortsetzen"
var checks := 0
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error("[PuzzleSaveRecovery] " + label)


func _frames(count: int) -> void:
	for frame in count:
		await process_frame


func _write_save(path: String, data: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(data)
	file.close()


func _run() -> void:
	var router := root.get_node("SceneRouter")
	var previous: Dictionary = router.launch_options.duplicate(true)
	for size in [Vector2i(640, 360), Vector2i(412, 915), Vector2i(840, 760)]:
		root.size = size
		router.launch_options = {"childKey": "puzzle-recovery-%s" % size.x}
		var game = (load(SCENE) as PackedScene).instantiate()
		root.add_child(game)
		await _frames(8)
		game.start()
		game.model.try_snap(0, game.model.target(0))
		game._show_selection()
		await _frames(8)
		var good: String = FileAccess.get_file_as_string(game.save_path)
		var live: String = JSON.stringify(game.model.to_data())
		var resume: Button
		for child in game.menu_box.get_children():
			if child is Button and child.text == RESUME:
				resume = child
				break
		_check(resume != null, "continue action exists after saving")
		if resume == null:
			game.queue_free()
			await _frames(4)
			continue
		for corrupt in ["{ abgeschnitten", "[1,2]", '{"version":99}', ""]:
			_write_save(game.save_path, corrupt)
			game.menu_scroll.scroll_vertical = int(game.menu_scroll.get_v_scroll_bar().max_value)
			await _frames(2)
			resume.pressed.emit()
			await _frames(8)
			var feedback: Label = game.menu_box.get_node_or_null("PuzzleResumeError") as Label
			_check(feedback != null and feedback.is_visible_in_tree()
				and game.menu_scroll.get_global_rect().grow(1).encloses(feedback.get_global_rect()),
				"save error must be readable inside the visible menu (%s)" % size)
			_check(game.menu.visible and game.paused, "invalid save leaves the menu open")
			_check(JSON.stringify(game.model.to_data()) == live,
				"invalid save preserves the current puzzle and its progress")
			_check(FileAccess.get_file_as_string(game.save_path) == corrupt,
				"continue never overwrites unreadable bytes")
		_write_save(game.save_path, good)
		resume.pressed.emit()
		await _frames(8)
		_check(not game.menu.visible and not game.paused, "valid retry opens the saved puzzle")
		_check(game.model.placed() == 1, "saved placement remains after retry")
		_check(game.menu_box.get_node_or_null("PuzzleResumeError") == null
			and game.status.text == "Dein Puzzle ist wieder da.", "successful retry clears old warning")
		DirAccess.remove_absolute(game.save_path)
		game.queue_free()
		await _frames(4)
	router.launch_options = previous
	print("PUZZLE_SAVE_RECOVERY_%s checks=%d" % ["PASS" if failures == 0 else "FAIL", checks])
	quit(0 if failures == 0 else 1)
