extends SceneTree
## Record or inspect one six-second section using the actual released world,
## meshes, driver rigs, wheel/steering feedback and recorded motor controller.
## A sample is not a completed movie and never writes a full-film PASS record.

const WORLD = preload("res://scripts/games/kart_world.gd")
const VEHICLE = preload("res://scripts/games/kart_vehicle.gd")
const MOTOR = preload("res://scripts/games/kart_fx/kart_motor_voice.gd")
const AUDIO = preload("res://scripts/games/kart_audio.gd")
var story: Script
var world: Node3D
var camera: Camera3D
var cars: Array[Node3D] = []
var motors: Array = []
var effects: Node
var output := ""
var section := -1
var sample_frame := -1
var rows: Array[Dictionary] = []
var failures: Array[String] = []
var started_ms := 0


func _initialize() -> void:
	call_deferred("_capture")


func _check(value: bool, message: String) -> bool:
	if not value:
		failures.append(message)
		push_error("[KartActionCapture] " + message)
	return value


func _capture() -> void:
	started_ms = Time.get_ticks_msec()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="):
			output = arg.trim_prefix("--output=")
		elif arg.begins_with("--section="):
			section = int(arg.trim_prefix("--section="))
		elif arg.begins_with("--sample-frame="):
			sample_frame = int(arg.trim_prefix("--sample-frame="))
	story = load(get_script().resource_path.get_base_dir().path_join("action_storyboard.gd"))
	if not _check(story != null and section >= 0 and section < story.SECTIONS.size(), "Valid explicit section required"):
		quit(1)
		return
	if not _check(output.is_absolute_path() and not DirAccess.dir_exists_absolute(output), "A fresh absolute output directory is required"):
		quit(1)
		return
	if not _check(DisplayServer.get_name() != "headless", "A real authorized renderer is required; headless is not visual evidence"):
		quit(1)
		return
	if not _check(sample_frame < story.SECTION_FRAMES, "Sample frame is within the real section"):
		quit(1)
		return
	if sample_frame < 0 and not _check(OS.get_cmdline_args().has("--write-movie"), "Full recording requires Godot Movie Maker for synchronized audio"):
		quit(1)
		return
	if not _check(DirAccess.make_dir_recursive_absolute(output) == OK, "Create fresh recording output"):
		quit(1)
		return
	await _build_scene()
	if not failures.is_empty():
		await _finish()
		return
	var last: int = sample_frame if sample_frame >= 0 else story.SECTION_FRAMES - 1
	for frame in range(last + 1):
		var row := _pose(frame)
		if sample_frame >= 0 and frame != sample_frame:
			continue
		await process_frame
		await RenderingServer.frame_post_draw
		row["movie_frame"] = Engine.get_frames_drawn() - 1
		row["process_frame"] = Engine.get_process_frames()
		if rows.size() > 0 and sample_frame < 0:
			_check(int(row.movie_frame) == int(rows[-1].movie_frame) + 1, "No duplicate or missing recorded action frame")
		if sample_frame >= 0 or frame in [0, 36, 66, 108, 143]:
			var picture := root.get_texture().get_image()
			var path := output.path_join("frame-%03d.png" % frame)
			_check(picture != null and picture.get_size() == Vector2i(1280, 720), "Actual landscape raster has the required dimensions")
			if picture != null:
				_check(picture.save_png(path) == OK, "Save actual rendered action frame")
				row["picture"] = path.get_file()
				row["picture_sha256"] = FileAccess.get_sha256(path)
		rows.append(row)
	await _finish()


func _build_scene() -> void:
	root.size = Vector2i(1280, 720)
	root.content_scale_size = root.size
	root.msaa_3d = Viewport.MSAA_4X
	world = WORLD.new()
	world.name = "OriginalRaceWorld"
	root.add_child(world)
	world.build(false, str(story.SECTIONS[section].track))
	for index in range(story.CAST.size()):
		var cast: Dictionary = story.CAST[index]
		var kart := VEHICLE.new()
		kart.name = "OpeningKart%d" % index
		kart.set_preview_detail(true)
		kart.set_animated_lumo_enabled(str(cast.driver) == "fox")
		kart.configure(str(cast.driver), Color(str(cast.paint)), str(cast.style))
		kart.set_graphics_quality("high")
		world.add_child(kart)
		kart.set_process(false)
		cars.append(kart)
		var voice := MOTOR.new(kart, true)
		voice.configure(str(cast.style), kart.look)
		motors.append(voice)
		_check(voice.body.stream != null and voice.induction.stream != null, "Original motor recordings exist for " + str(cast.style))
	camera = Camera3D.new()
	camera.name = "OpeningCamera"
	camera.near = 0.085
	camera.far = 1600.0
	root.add_child(camera)
	camera.make_current()
	effects = AUDIO.new()
	root.add_child(effects)
	for warmup in range(4):
		await process_frame
	_check(is_instance_valid(cars[0].lumo_animation) and cars[0].lumo_animation.actor.is_usable(), "Original rigged Lumo is usable")
	for index in range(cars.size()):
		_check(is_instance_valid(cars[index].production_vehicle), "Production vehicle owner exists for cast %d" % index)


func _pose(frame: int) -> Dictionary:
	var t := float(frame) / float(story.FPS)
	var states: Array[Dictionary] = []
	var origin: float = float(story.SECTIONS[section].start_m)
	for index in range(cars.size()):
		var state: Dictionary = story.vehicle_sample(t, index)
		var distance: float = origin + float(state.distance)
		var pose: Transform3D = world.reset_transform(distance, float(state.lane))
		pose.basis = pose.basis * Basis(Vector3.UP, float(state.yaw))
		cars[index].transform = pose
		cars[index].set_motion(float(state.speed), float(state.steer), bool(state.boost), bool(state.drift))
		cars[index].set_braking(float(state.brake))
		cars[index].set_drift_spark_tier(1 if bool(state.drift) else 0)
		cars[index]._process(1.0 / float(story.FPS))
		var voice = motors[index]
		voice.advance(1.0 / float(story.FPS), float(state.speed), float(bool(state.throttle)),
			float(state.brake), bool(state.boost), false, AUDIO.EFFECT_DB - 5.0)
		state["driver"] = str(story.CAST[index].driver)
		state["style"] = str(story.CAST[index].style)
		state["track_distance"] = distance
		state["transform"] = _transform(cars[index].global_transform)
		state["motor"] = {"style": voice.style_id, "gear": voice.gear, "upshifts": voice.shifts,
			"downshifts": voice.downshifts, "rpm": voice.rpm, "load": voice.load_amount,
			"body_pitch": voice.body.pitch_scale, "body_db": voice.body.volume_db}
		states.append(state)
	var shot: Dictionary = story.camera_sample(t)
	var hero: Transform3D = cars[0].global_transform
	camera.fov = float(shot.fov)
	camera.look_at_from_position(hero * shot.eye, hero * shot.aim, hero.basis.y)
	effects.set_loop("squeal", 0.24 if bool(states[0].drift) else 0.0, 0.92)
	effects.set_loop("turbo", 0.30 if bool(states[0].boost) else 0.0, 1.0)
	effects.set_loop("wind", clampf(float(states[0].speed) / 160.0, 0.0, 0.28), 0.9)
	return {"frame": frame, "time_seconds": t, "shot": str(shot.shot), "cars": states,
		"camera": {"transform": _transform(camera.global_transform), "fov": camera.fov}}


func _transform(value: Transform3D) -> Array:
	return [value.basis.x.x, value.basis.x.y, value.basis.x.z,
		value.basis.y.x, value.basis.y.y, value.basis.y.z,
		value.basis.z.x, value.basis.z.y, value.basis.z.z,
		value.origin.x, value.origin.y, value.origin.z]


func _finish() -> void:
	var voice_rows: Array = []
	for voice in motors:
		voice_rows.append({"style": voice.style_id, "upshifts": voice.shifts, "downshifts": voice.downshifts})
		voice.dispose()
	motors.clear()
	if is_instance_valid(effects):
		effects.stop_loops()
		effects.queue_free()
	if is_instance_valid(world):
		world.queue_free()
	if is_instance_valid(camera):
		camera.queue_free()
	for drain in range(8):
		await process_frame
	var result := {"schema": "lumo.kart-action-section/v1", "section": section,
		"track": str(story.SECTIONS[section].track), "sample_only": sample_frame >= 0,
		"fps": story.FPS, "required_action_frames": story.SECTION_FRAMES,
		"actual_action_frames": rows.size(), "frames": rows, "motors": voice_rows,
		"failures": failures, "elapsed_ms": Time.get_ticks_msec() - started_ms,
		"full_movie_accepted": false, "renderer": RenderingServer.get_current_rendering_method(),
		"capture_sha256": FileAccess.get_sha256(get_script().resource_path),
		"storyboard_sha256": FileAccess.get_sha256(story.resource_path)}
	var report := FileAccess.open(output.path_join("capture.json"), FileAccess.WRITE)
	if report == null:
		quit(1)
		return
	report.store_string(JSON.stringify(result, "\t") + "\n")
	report.close()
	if failures.is_empty():
		print("[KartActionCapture] SAMPLE" if sample_frame >= 0 else "[KartActionCapture] SECTION", " track=", result.track, " frames=", rows.size())
	quit(0 if failures.is_empty() else 1)
