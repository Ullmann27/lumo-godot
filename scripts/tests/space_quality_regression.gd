extends SceneTree
# Budgets count index-buffer triangles, not actual GPU queries.
const EXPEDITION := preload("res://scenes/learning/space_expedition.tscn")
var checks := 0
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("[Space quality] FAIL: " + message)

func _meshes_in_scene(scene: Node) -> Array[MeshInstance3D]:
	var meshes: Array[MeshInstance3D] = []
	for n in scene.solar_nodes:
		if n is MeshInstance3D and n.mesh is SphereMesh:
			meshes.append(n)
	return meshes

func _triangle_count(meshes: Array[MeshInstance3D]) -> int:
	var faces := 0
	for body in meshes:
		var array_data: Array = body.mesh.get_mesh_arrays() if body.mesh is PrimitiveMesh else body.mesh.surface_get_arrays(0)
		faces += int(array_data[Mesh.ARRAY_INDEX].size() / 3)
	return faces

func _set_profile(profile: String) -> void:
	root.get_node("PerformanceManager").set_graphics_choice(profile, false)
	for _frame in 5:
		await process_frame

func _check_touch_axes(scene: Node) -> void:
	var safe := Vector3(92, 63, 180)
	var actions := {Vector3.FORWARD: scene.throttle}
	for control: Button in scene.motion_buttons:
		actions[scene.motion_buttons[control]] = control
	_check(actions.size() == 6, "all six movement directions are reachable from native touch controls")
	for direction: Vector3 in actions:
		scene.flight.stop_motion()
		scene.camera.transform = Transform3D(Basis.IDENTITY, safe)
		scene.flight.ship_basis = Basis.IDENTITY
		scene.flight.view_basis = Basis.IDENTITY
		var point: Vector2 = actions[direction].get_global_rect().get_center()
		var finger := InputEventScreenTouch.new()
		finger.pressed = true
		finger.position = point
		scene._input(finger)
		for _frame in 12:
			scene._process(0.025)
		finger.pressed = false
		scene._input(finger)
		var move: Vector3 = scene.camera.position - safe
		_check(move.dot(direction) > 0.3 and move.normalized().dot(direction) > 0.999 and scene.fingers.is_empty(), "native touch translates along " + str(direction))
	scene.flight.stop_motion()

func _run() -> void:
	AudioServer.set_bus_mute(0, true)
	root.content_scale_size = Vector2i(960, 432)
	root.size = root.content_scale_size
	root.get_node("SceneRouter").launch_options = {"reduceAnimations": true, "soundEnabled": false}
	await _set_profile("high")
	var scene := EXPEDITION.instantiate()
	root.add_child(scene)
	for _frame in 5:
		await process_frame
	var meshes := _meshes_in_scene(scene)
	var earth := meshes[2]
	var high: int = _triangle_count(meshes)
	var earth_map: Resource = earth.mesh.material
	var pose: Transform3D = scene.camera.transform
	var origin: Vector3 = scene.flight.origin
	var original_sky: WorldEnvironment = scene.viewport.get_node("AstronomischerSternhimmel")
	_check(meshes.size() == 10 and high > 1_000, "eight planets, Sun and Moon remain actual mesh spheres")
	_check(scene.stage.stretch_shrink == 1, "High cabin uses native resolution")
	_check(scene.stage.get_global_rect().size == Vector2(960, 432), "unchanged full view area")
	var original_aspect: Vector2 = scene.viewport.get_visible_rect().size
	await _set_profile("low")
	var low: int = _triangle_count(meshes)
	_check(scene.stage.stretch_shrink == 2, "Low only halves the 3D render target per axis")
	_check(scene.viewport.get_visible_rect().size.is_equal_approx(original_aspect * 0.5), "actual target dimensions change; effective pixel count is one quarter")
	_check(scene.stage.get_global_rect().size == Vector2(960, 432) and scene.throttle.get_global_rect().size.y >= 48, "UI controls remain native-size and readable")
	_check(low < high, "Low indices drop without removing bodies")
	_check(earth.mesh.material == earth_map and scene.viewport.get_node("AstronomischerSternhimmel") == original_sky, "same Earth map, light and star background remain")
	_check(scene.camera.transform.is_equal_approx(pose) and scene.flight.origin.is_equal_approx(origin), "changing profile cannot move the ship or its origin")
	var low_touch: Vector2 = scene.camera.unproject_position(scene.flight.center(2)) * scene.stage.size / scene.viewport.get_visible_rect().size
	scene._set_beacon_target(-1)
	var press := InputEventScreenTouch.new()
	press.index = 3
	press.pressed = true
	press.position = low_touch
	scene.stage.gui_input.emit(press)
	press.pressed = false
	scene.stage.gui_input.emit(press)
	_check(scene.beacon_target == 2, "selecting Earth at low resolution maps visible touch to world ray")

	var low_fov: float = scene.camera.fov
	var pose_before_low_glance: Basis = scene.camera.basis
	var heading_before_low_glance: Vector3 = scene.flight.forward()
	scene._drag(Vector2(70.0, -40.0))
	_check(not scene.camera.basis.is_equal_approx(pose_before_low_glance) and scene.flight.forward().is_equal_approx(heading_before_low_glance) and is_equal_approx(scene.camera.fov, low_fov), "low keeps the same free-look and ship-heading contract")
	scene._center_cockpit_look()
	await _set_profile("high")
	_check(scene.stage.stretch_shrink == 1 and scene.viewport.get_visible_rect().size.is_equal_approx(original_aspect), "raising quality restores native 3D sampling without restarting the scene")
	if scene.get("space_quality") != null:
		_check(scene.space_quality._select_level(44.0, 0) == 0 and scene.space_quality._select_level(44.0, 1) == 1, "hysteresis prevents mid-distance flicker")
		_check(scene.space_quality._select_level(110.0, 1) == 1 and scene.space_quality._select_level(110.0, 2) == 2, "hysteresis prevents near-detail flicker")
	else:
		_check(false, "hysteresis prevents mid-distance flicker")
		_check(false, "hysteresis prevents near-detail flicker")
	var sky_near: int = _triangle_count(meshes)
	var orbit_point := Vector3(80, 40, 160)
	scene.camera.position = orbit_point
	for _frame in 20:
		scene._process(0.025)
	var sky_far: int = _triangle_count(meshes)
	_check(sky_far < sky_near / 2, "far spheres are materially cheaper, not hidden behind the camera")
	_check(scene.camera.position.is_equal_approx(orbit_point), "automatic LOD must not move or steer")
	var moving: Vector3 = scene.flight.center(2) + Vector3.BACK * scene.flight.radius(2) * 2.7
	scene.camera.position = moving
	for _frame in 20:
		scene._process(0.025)
	_check(_triangle_count(meshes) > sky_far and earth.mesh.material == earth_map, "return to Earth recovers high detail and the same material")
	_check(earth.mesh.radius == scene.flight.radius(2) and earth.position.is_equal_approx(scene.flight.center(2)), "geometry LOD and real collision bounds coincide")
	await _set_profile("low")
	_check_touch_axes(scene)
	scene._set_scale(1)
	_check(scene.stage.stretch_shrink == 2, "galaxy sector retains the cheap render target")
	_check_touch_axes(scene)
	scene._set_scale(0)
	_check(scene.stage.stretch_shrink == 2 and scene.flight.mode == scene.FLIGHT.Mode.FREE, "solar return preserves low quality and manual flight")
	print("[Space quality] triangle budgets: high=%d low=%d high_far=%d viewport_high=%s viewport_low=%s" % [high, low, sky_far, str(original_aspect), str(original_aspect * 0.5)])
	scene.queue_free()
	await process_frame
	print("[Space quality] checks=%d failures=%d" % [checks, failures])
	quit(1 if failures else 0)
