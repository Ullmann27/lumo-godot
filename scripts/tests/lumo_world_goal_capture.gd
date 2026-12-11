extends SceneTree
## Actual playable-scene pictures of the compass of seven lights. Requires a
## real display/rendering driver. Uses an isolated profile; the lit states are
## fixtures on the real chapter and region models, not earned in this script.
const GOAL = preload("res://scripts/creative/lumo_world_goal.gd")
const VIEW = preload("res://scripts/creative/lumo_world_goal_view.gd")
const PROFILE := "lumo_world_goal_capture_20261210"
var output := "/tmp/lumo-world-goal-capture"
var scene: Node3D
var world_path := ""
var saved := 0


func _initialize() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--out="):
			output = argument.trim_prefix("--out=")
	_run.call_deferred()


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		_fail("A real GL/Vulkan renderer is required; headless cannot produce gameplay evidence")
		return
	if DirAccess.make_dir_recursive_absolute(output) != OK:
		_fail("Cannot create capture directory")
		return
	world_path = "user://lumo_world_" + PROFILE.sha256_text().substr(0, 32) + ".json"
	DirAccess.remove_absolute(world_path)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.msaa_3d = Viewport.MSAA_2X
	root.size = Vector2i(1280, 720)
	root.get_node("SceneRouter").launch_options = {"childKey": PROFILE, "grade": 2, "reduceAnimations": false}
	scene = load("res://scenes/creative/lumo_world.tscn").instantiate()
	root.add_child(scene)
	await _frames(30)
	if not scene.fox.is_real() or not is_instance_valid(scene.goal) or not scene.goal.unlocked():
		_fail("Original Lumo or the compass did not load")
		return
	var beside := Vector3(VIEW.COMPASS.x - 1.2, 0.2, VIEW.COMPASS.z + 3.0)
	await _place(beside, Vector2i(1280, 720), 0.35)
	if not await _shot("compass_start"):
		return
	# Portrait phone: the overview as the child opens it at the pedestal.
	await _place(beside, Vector2i(720, 1280), 0.35)
	scene.action_button.pressed.emit()
	await _frames(12)
	if not await _shot("compass_overview_portrait"):
		return
	scene._close_dialog()
	# Three lights and enough shells for the gift.
	scene.model.completed.assign(["meet_nelli", "safe_crossing", "school_numbers", "garden_delivery", "city_parcels", "friendship_picnic"])
	_finish_region(scene.sonnenhafen)
	_finish_region(scene.sternenstadt)
	scene.sonnenhafen.wallet = 22
	scene.goal.model.adopt(scene.goal.counts())
	await _place(beside, Vector2i(1280, 720), 0.35)
	await _frames(40)
	if not await _shot("compass_three_lights"):
		return
	await _place(beside, Vector2i(720, 1280), 0.35)
	scene.action_button.pressed.emit()
	await _frames(12)
	if not await _shot("compass_overview_three_portrait"):
		return
	scene._close_dialog()
	# All seven: beam and festival.
	scene.friend_post.model.completed.assign(["seeds_for_bruno", "invitation_for_tilda", "picnic_for_nelli"])
	_finish_region(scene.open_world)
	_finish_region(scene.waldheim)
	scene.goal.model.give(int(scene.sonnenhafen.wallet))
	scene.goal.model.adopt(scene.goal.counts())
	# Hold the festival back for the picture of the lit compass itself.
	scene.goal.model.festival_seen = true
	scene.status_label.text = ""
	await _place(Vector3(VIEW.COMPASS.x - 3.0, 0.2, VIEW.COMPASS.z + 7.5), Vector2i(1280, 720), 0.3)
	await _frames(40)
	if not await _shot("compass_seven_lights"):
		return
	scene.goal.model.festival_seen = false
	scene.goal.cached = scene.goal.counts()
	scene.goal._festival()
	await _frames(12)
	if not await _shot("compass_festival"):
		return
	scene._close_dialog()
	DirAccess.remove_absolute(world_path)
	print("[LumoWorldGoalCapture] PASS views=", saved, " renderer=", RenderingServer.get_current_rendering_method())
	quit(0)


func _finish_region(region: Node) -> void:
	for mission_id in region.model.mission_ids():
		region.model.progress[mission_id] = region.model.mission(mission_id).steps.size()
	region.model.tracked = ""


func _place(at: Vector3, size: Vector2i, yaw: float) -> void:
	root.size = size
	scene.player.position = at
	scene.player.velocity = Vector3.ZERO
	scene.last_safe = at
	scene.camera_yaw = yaw
	scene._layout()
	await _frames(50)


func _shot(view: String) -> bool:
	await RenderingServer.frame_post_draw
	var pixels := root.get_texture().get_image()
	if pixels.is_empty():
		_fail("Empty viewport for " + view)
		return false
	if pixels.save_png(output.path_join("goal-" + view + ".png")) != OK:
		_fail("Cannot save " + view)
		return false
	saved += 1
	print("[LUMO_WORLD_GOAL_CAPTURE] goal-", view, ".png")
	return true


func _frames(count: int) -> void:
	for index in range(count):
		await process_frame


func _fail(message: String) -> void:
	printerr("[LumoWorldGoalCapture] FAIL ", message)
	if not world_path.is_empty():
		DirAccess.remove_absolute(world_path)
	quit(1)
