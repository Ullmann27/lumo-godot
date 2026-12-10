extends SceneTree
## Real World scene: the compass of seven lights is present from the first
## entry, reads the actual chapter and region models, is reachable through the
## action button and the map, takes the gift of shells only together with a
## save, celebrates once and survives re-entry. Progress fixtures are set on
## the real models; the regions' own tests prove how that progress is earned.
const PROFILE := "lumo_2140_world_goal_integration"
const GOAL = preload("res://scripts/creative/lumo_world_goal.gd")
const VIEW = preload("res://scripts/creative/lumo_world_goal_view.gd")
var checks := 0
var failures: Array[String] = []
var world_path := ""


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append(label)
		push_error("[LumoWorldGoalIntegration] " + label)


func _run() -> void:
	world_path = "user://lumo_world_" + PROFILE.sha256_text().substr(0, 32) + ".json"
	DirAccess.remove_absolute(world_path)
	root.size = Vector2i(720, 1280)
	var scene: Node = await _enter_world()
	_check(scene != null and not scene.save_blocked, "real router opens the World")
	if scene == null:
		_finish()
		return
	var goal: Node = scene.goal
	_check(is_instance_valid(goal) and goal.unlocked(), "the compass belongs to the World and is unlocked")
	_check(goal.gems.size() == 7 and goal.halos.size() == 7, "seven crystals stand above the compass")
	for id in GOAL.ids():
		_check(goal.gems.has(id) and not goal.halos[id].visible, "a new child sees a dark crystal: " + id)
	_check(not goal.beam.visible, "no festival beam before the goal")
	_check(is_instance_valid(goal.caption) and goal.caption.text == "Lichterkompass · 0/7", "the compass names its progress in the world")
	_check(goal.hud_text() == "Lichter 0/7" and _chip_lit(scene) == 0, "the HUD shows the overall goal from the first entry")
	var chip: Control = goal.chip
	_check(is_instance_valid(chip) and chip.visible and chip.get_parent() == scene.safe_ui, "the seven dots are part of the HUD")
	if is_instance_valid(chip):
		_check(scene.safe_ui.get_rect().encloses(chip.get_rect()), "the dots stay inside the safe area")
		_check(not chip.get_rect().intersects(scene.map_button.get_rect()) and not chip.get_rect().intersects(scene.build_button.get_rect()) and not chip.get_rect().intersects(scene.exit_button.get_rect()), "the dots cover no control")
		_check(chip.get_rect().end.y <= scene.status_label.position.y, "the dots do not cover the hint line")
		_check(chip.mouse_filter == Control.MOUSE_FILTER_IGNORE, "the dots are a display, not a small touch target")
	_check(goal.adopted == 0 and goal.model.seen.is_empty(), "a new profile adopts nothing")
	var counts: Dictionary = goal.counts()
	_check(int(counts.freunde.total) == 6 and int(counts.post.total) == 3 and int(counts.karten.total) == 9, "chapter, post and cards are counted from their models")
	_check(int(counts.hafen.total) == 5 and int(counts.wald.total) == 12 and int(counts.stadt.total) == 3, "all three regions are counted from their models")
	_check(int(counts[GOAL.FESTIVAL].done) == int(scene.sonnenhafen.wallet), "the gift reads the real shell wallet")

	# The compass stands on the solid pedestal beside the spawn and is in reach from the start.
	var space: PhysicsDirectSpaceState3D = scene.get_world_3d().direct_space_state
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(VIEW.COMPASS + Vector3.UP * 3.0, VIEW.COMPASS + Vector3.DOWN * 0.5))
	_check(not hit.is_empty() and absf(float(hit.position.y) - VIEW.COMPASS.y) < 0.15, "the crystals float above the measured pedestal top")
	_check(goal.ring.position.y - VIEW.COMPASS.y >= 1.0, "the ring leaves room above the pedestal")
	await _stand(scene, Vector3(VIEW.COMPASS.x, 0.15, VIEW.COMPASS.z + 2.4))
	_check(goal.available(scene.player.position), "standing at the pedestal reaches the compass")
	_check(not scene.action_button.disabled and scene.action_button.text == "Lichterkompass", "the action button names the compass")
	_check(not goal.available(Vector3(VIEW.COMPASS.x, 0.1, VIEW.COMPASS.z + VIEW.REACH + 0.5)), "outside the reach there is no compass action")
	_check(not goal.available(Vector3(NAN, 0, 0)), "a non-finite position has no compass action")
	scene.action_button.pressed.emit()
	await _frames(3)
	_check(scene.paused and scene.modal.visible, "the action button opens the overview")
	for id in GOAL.ids():
		_check(scene.modal_box.has_node("CompassLight_" + id), "the overview explains the light: " + id)
	var gift := scene.modal_box.get_node_or_null("CompassGiftButton") as Button
	_check(gift != null and gift.disabled, "with the starting shells the gift is not possible yet")
	_check(gift != null and gift.custom_minimum_size.y >= 48.0, "the gift button keeps a 48-dp target")
	scene._close_dialog()
	await _frames(2)

	# Map and pause menu lead to the same overview.
	scene.map_button.pressed.emit()
	await _frames(3)
	var from_map := scene.modal_box.get_node_or_null("WorldMapCompassButton") as Button
	_check(from_map != null and from_map.text == "Lichterkompass · Lichter 0/7", "the world map offers the compass with its progress")
	if from_map != null:
		from_map.pressed.emit()
		await _frames(3)
		_check(scene.modal_box.has_node("CompassLight_freunde"), "the map button opens the overview")
	scene._close_dialog()
	await _frames(2)

	# A finished chapter lights its crystal after the reading pause, once, and is saved.
	var stars_before := _progress_stars()
	scene.model.completed.assign(["meet_nelli", "safe_crossing", "school_numbers", "garden_delivery", "city_parcels", "friendship_picnic"])
	await _frames(20)
	_check(goal.model.seen.is_empty(), "the light waits while the task message is read")
	await _frames(220)
	_check(goal.model.seen == ["freunde"], "the Freundschaftslicht is celebrated once")
	_check(goal.halos.freunde.visible and goal.caption.text == "Lichterkompass · 1/7", "the crystal and the caption follow the progress")
	_check(scene.status_label.text.contains("Freundschaftslicht") and scene.status_label.text.contains("Postlicht"), "the message names the light and the next one")
	_check(_chip_lit(scene) == 1 and goal.chip.tooltip_text == "Lichter 1/7", "the HUD counts the new light")
	_check(scene.mission_label.text.contains("FREUNDEPOST"), "the open post keeps its place in the mission text")
	var file: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(world_path))
	_check(file.get("worldGoal") == JSON.parse_string(JSON.stringify(goal.to_data())), "the celebration is in the real World save")
	var seen_message: String = scene.status_label.text
	scene.status_label.text = "x"
	await _frames(240)
	_check(scene.status_label.text == "x" and goal.model.seen.size() == 1, "no second celebration for the same light")
	_check(seen_message.begins_with("Das Freundschaftslicht"), "the celebration reads as a sentence")

	# The gift: shells and light change together with the save.
	scene.sonnenhafen.wallet = GOAL.GIFT_SHELLS + 5
	await _stand(scene, Vector3(VIEW.COMPASS.x, 0.15, VIEW.COMPASS.z + 2.4))
	scene.action_button.pressed.emit()
	await _frames(3)
	gift = scene.modal_box.get_node_or_null("CompassGiftButton") as Button
	_check(gift != null and not gift.disabled, "with enough shells the gift is offered")
	if gift != null:
		gift.pressed.emit()
		await _frames(3)
	_check(int(scene.sonnenhafen.wallet) == 5 and goal.model.gift_given, "the gift takes exactly fifteen shells")
	_check(not scene.paused and scene.status_label.text.contains("20 − 15 = 5"), "the calculation is shown")
	file = JSON.parse_string(FileAccess.get_file_as_string(world_path))
	_check(bool(file.worldGoal.gift) and int(file.sonnenhafen.wallet) == 5, "wallet and Festlicht are saved together")
	await _frames(260)
	_check(GOAL.FESTIVAL in goal.model.seen and goal.halos[GOAL.FESTIVAL].visible, "the Festlicht shines and is celebrated")
	_check(not goal.beam.visible and not goal.model.festival_seen, "two lights are not the festival")

	# Re-entry restores lights, gift and shells exactly.
	var saved: Dictionary = goal.to_data().duplicate(true)
	_check(scene._save(), "the World saves")
	scene = await _enter_world()
	_check(scene != null and not scene.save_blocked, "the saved World reopens")
	if scene == null:
		_finish()
		return
	goal = scene.goal
	_check(goal.to_data() == saved and goal.adopted == 0, "lights and gift are restored exactly")
	_check(goal.halos.freunde.visible and goal.halos[GOAL.FESTIVAL].visible and goal.caption.text == "Lichterkompass · 2/7", "the crystals shine again after re-entry")
	_check(int(scene.sonnenhafen.wallet) == 5, "the given shells stay given")
	await _frames(240)
	_check(goal.model.seen.size() == 2, "re-entry celebrates nothing again")

	# All seven: the festival is the final state, shown once.
	goal.model.seen.assign(GOAL.ids())
	goal.cached = _everything(scene)
	var before_festival := _progress_stars()
	_check(goal.model.festival_due(goal.cached), "all seven lights make the festival due")
	goal._festival()
	await _frames(3)
	_check(goal.model.festival_seen and scene.paused and scene.modal.visible, "the festival opens once")
	_check(scene.modal_box.has_node("CompassLightsRow"), "the festival shows the seven lights")
	_check(_button(scene, "Welt weiter erkunden") != null, "the world stays open after the festival")
	file = JSON.parse_string(FileAccess.get_file_as_string(world_path))
	_check(bool(file.worldGoal.festival), "the festival is saved")
	_check(not goal.model.mark_festival(goal.cached), "the festival cannot be repeated")
	_check(_progress_stars() == stars_before and _progress_stars() == before_festival, "the compass issues no stars")
	scene._close_dialog()
	await _frames(2)

	# A damaged compass section is kept unchanged and blocks nothing else.
	var damaged: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(world_path))
	damaged["worldGoal"] = {"version": 99, "seen": ["freunde"], "gift": true, "festival": false}
	var writer := FileAccess.open(world_path, FileAccess.WRITE)
	writer.store_string(JSON.stringify(damaged))
	writer.close()
	scene = await _enter_world()
	_check(scene != null and not scene.save_blocked, "a damaged compass section does not block the World")
	if scene != null:
		_check(not scene.goal.save_valid and not scene.goal.unlocked(), "the damaged section is not used")
		_check(scene.goal.hud_text().is_empty() and scene.goal.action_label(VIEW.COMPASS).is_empty(), "no compass action on a damaged section")
		_check(scene._save(), "the World still saves")
		var kept: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(world_path))
		_check(kept.get("worldGoal") == JSON.parse_string(JSON.stringify(damaged.worldGoal)), "the damaged section is written back unchanged")
	DirAccess.remove_absolute(world_path)
	_finish()


func _everything(scene: Node) -> Dictionary:
	var counts: Dictionary = scene.goal.counts()
	for id in counts:
		counts[id].done = counts[id].total
	return counts


func _chip_lit(scene: Node) -> int:
	var lit := 0
	if not is_instance_valid(scene.goal.chip):
		return -1
	for dot in scene.goal.chip.find_children("Dot_*", "Panel", true, false):
		if not dot.is_queued_for_deletion() and bool(dot.get_meta("lit", false)):
			lit += 1
	return lit


func _progress_stars() -> int:
	var progress: Node = root.get_node_or_null("ProgressStore")
	return int(progress.get("stars")) if progress != null and progress.get("stars") != null else -1


func _enter_world() -> Node:
	var router: Node = root.get_node("SceneRouter")
	router.launch_options = {"childKey": PROFILE, "grade": 2, "reduceAnimations": true}
	router.goto("world")
	await _frames(90)
	return current_scene if is_instance_valid(current_scene) and current_scene.name == "LumoWorld" else null


func _stand(scene: Node, at: Vector3) -> void:
	if scene.paused:
		scene._close_dialog()
	scene.joystick.target = Vector2.ZERO
	scene.joystick.axis = Vector2.ZERO
	scene.player.position = at
	scene.player.velocity = Vector3.ZERO
	scene.last_safe = at
	await _frames(4)


func _button(scene: Node, label: String) -> Button:
	for node in scene.modal_box.find_children("*", "Button", true, false):
		if node.text == label and not node.is_queued_for_deletion():
			return node
	return null


func _frames(count: int) -> void:
	for index in range(count):
		await physics_frame
		await process_frame


func _finish() -> void:
	_check(await preload("res://scripts/tests/lumo_scene_teardown.gd").release(self, "[LumoWorldGoalIntegration]"), "production scene and audio playbacks are released")
	print("[LumoWorldGoalIntegration] %s %d checks" % ["PASS" if failures.is_empty() else "FAIL", checks])
	quit(0 if failures.is_empty() else 1)
