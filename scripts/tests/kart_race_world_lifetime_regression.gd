extends SceneTree
## Real race-owner replacement checks. This is not a driven race, a device-FPS
## benchmark, a graphics verdict or proof that a memory leak has been fixed.

var game: Variant
var quality: Variant
var output: String = "user://race_world_lifetime.json"
var track: String = "apex_lagune"
var initial_profile: String = "high"
var replacement_profile: String = "medium"
var failures: Array[String] = []
var checks: int = 0
var samples: Array[Dictionary] = []
var transitions: Array[Dictionary] = []
var active_transition: Dictionary = {}


func _initialize() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--output="):
			output = argument.trim_prefix("--output=")
		elif argument.begins_with("--track="):
			track = argument.trim_prefix("--track=")
		elif argument.begins_with("--graphics-profile="):
			initial_profile = argument.trim_prefix("--graphics-profile=")
		elif argument.begins_with("--replacement-profile="):
			replacement_profile = argument.trim_prefix("--replacement-profile=")
		else:
			_require(false, "Unknown argument " + argument)
	call_deferred("_run")


func _require(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures.append(description)
		printerr("[KartRaceLifetime] CHECK_FAIL " + description)


func _memory(label: String) -> Dictionary:
	var native: Dictionary = {"available": false}
	var status: FileAccess = FileAccess.open("/proc/self/status", FileAccess.READ)
	if status != null:
		# procfs reports length zero. Stream its real lines instead of relying on
		# FileAccess.get_file_as_string(), which returned an empty string in 4.6.3.
		while not status.eof_reached():
			var line: String = status.get_line()
			for key: String in ["VmRSS", "VmHWM"]:
				if line.begins_with(key + ":"):
					var fields: PackedStringArray = line.get_slice(":", 1).strip_edges().split(" ", false)
					if fields.size() >= 2 and fields[1] == "kB":
						native[key + "_bytes"] = fields[0].to_int() * 1024
		status.close()
		native["available"] = native.has("VmRSS_bytes") and native.has("VmHWM_bytes")
	var sample: Dictionary = {
		"label": label, "wall_ticks_usec": Time.get_ticks_usec(),
		"node_count": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		"orphan_node_count": int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)),
		"resource_count": int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)),
		"static_memory_bytes": int(Performance.get_monitor(Performance.MEMORY_STATIC)),
		"static_memory_peak_bytes": int(Performance.get_monitor(Performance.MEMORY_STATIC_MAX)),
		"process_memory": native,
	}
	samples.append(sample)
	print("[KartRaceLifetime] SAMPLE " + JSON.stringify(sample))
	return sample


func _select_profile(profile: String) -> void:
	quality.set_graphics_choice(profile, false)
	game.graphics_profile = profile
	game.lightweight = profile == "low"


func _vector(value: Vector3) -> Array:
	return [value.x, value.y, value.z]


func _transform(value: Transform3D) -> Dictionary:
	return {"origin": _vector(value.origin), "basis_columns": [_vector(value.basis.x), _vector(value.basis.y), _vector(value.basis.z)]}


func _pose_state() -> Dictionary:
	var pose: Dictionary = {
		"player_local_transform": _transform(game.player.transform),
		"player_global_transform": _transform(game.player.global_transform),
		"distance": game.distance, "lane": game.lane, "heading": game.player_heading,
		"speed": game.speed, "paused": game.paused, "racing": game.racing,
		"preview_left": game.preview_left, "countdown": game.countdown,
		"airborne": game.airborne, "loop_active": game.loop_state.active,
		"result_id": game.result_id, "world_profile": game.graphics_profile,
		"app_graphics_choice": quality.graphics_choice(),
		"grid_from_count": game.grid_from.size(), "grid_to_count": game.grid_to.size(),
	}
	if not game.grid_to.is_empty():
		pose["player_grid_target"] = _transform(game.grid_to[0])
	if is_instance_valid(game.drive_fx):
		pose["drive_fx_tilt_applied"] = game.drive_fx._tilt_applied
		pose["drive_fx_pitch"] = game.drive_fx.pitch
		pose["drive_fx_roll"] = game.drive_fx.roll
	return pose


func _child_entered(child: Node) -> void:
	if active_transition.is_empty() or child.name != &"ActiveRace":
		return
	active_transition["new_root_entry_count"] += 1
	active_transition["old_root_alive_at_new_entry"] = is_instance_id_valid(int(active_transition.old_root_id))
	active_transition["old_player_alive_at_new_entry"] = is_instance_id_valid(int(active_transition.old_player_id))
	active_transition["old_camera_alive_at_new_entry"] = is_instance_id_valid(int(active_transition.old_camera_id))
	active_transition["new_root_entry_memory"] = _memory(str(active_transition.name) + ":new_root_entry")


func _fx_exiting() -> void:
	active_transition["fx_exit_seen"] = true
	active_transition["player_valid_during_fx_exit"] = is_instance_id_valid(int(active_transition.old_player_id))
	active_transition["camera_valid_during_fx_exit"] = is_instance_id_valid(int(active_transition.old_camera_id))
	active_transition["darkride_unbound_during_fx_exit"] = game.darkride_event._tunnel == null
	active_transition["audio_unbound_during_fx_exit"] = game.kart_audio._ambience == null
	active_transition["hud_camera_unbound_during_fx_exit"] = game.item_hud.camera == null


func _transition(name: String) -> void:
	var caller_state: Dictionary = {}
	if name == "graphics":
		# The real graphics button belongs to the existing pause menu. Pausing an
		# active grid preview intentionally rolls the kart onto its actual grid
		# spot; compare the subsequent rebuild against that real caller state.
		caller_state["before_pause"] = _pose_state()
		game._pause()
		caller_state["after_pause"] = _pose_state()
		_require(bool(game.paused), "Graphics change enters the actual pause owner first")
		_require(is_zero_approx(float(game.preview_left)), "Actual pause ends the grid preview before comparison")
	var old_root: Node = game.race_root
	var saved_transform: Transform3D = game.player.transform
	var saved_distance: float = game.distance
	var saved_result: String = game.result_id
	active_transition = {
		"name": name, "old_root_id": old_root.get_instance_id(),
		"old_player_id": game.player.get_instance_id(), "old_camera_id": game.camera.get_instance_id(),
		"new_root_entry_count": 0, "fx_exit_seen": false,
		"before": _memory(name + ":before"),
		"caller_state": caller_state, "pose_before": _pose_state(),
	}
	game.drive_fx.tree_exiting.connect(_fx_exiting, CONNECT_ONE_SHOT)
	var started: int = Time.get_ticks_usec()
	if name == "restart":
		game._restart_setup()
	else:
		_select_profile(replacement_profile)
		game._rebuild_graphics()
	active_transition["synchronous_wall_usec"] = Time.get_ticks_usec() - started
	active_transition["returned_memory"] = _memory(name + ":returned")
	active_transition["pose_after"] = _pose_state()
	active_transition["player_origin_delta_metres"] = game.player.transform.origin.distance_to(saved_transform.origin)
	active_transition["basis_column_delta_max"] = maxf(game.player.basis.x.distance_to(saved_transform.basis.x), maxf(game.player.basis.y.distance_to(saved_transform.basis.y), game.player.basis.z.distance_to(saved_transform.basis.z)))
	_require(int(active_transition.new_root_entry_count) == 1, name + " enters exactly one new ActiveRace")
	_require(not bool(active_transition.get("old_root_alive_at_new_entry", true)), name + " frees old world before new root enters tree")
	_require(not bool(active_transition.get("old_player_alive_at_new_entry", true)), name + " releases old player before new root enters tree")
	_require(not bool(active_transition.get("old_camera_alive_at_new_entry", true)), name + " releases old camera before new root enters tree")
	_require(bool(active_transition.fx_exit_seen), name + " executes actual DriveFx exit-tree cleanup")
	for key: String in ["player_valid_during_fx_exit", "camera_valid_during_fx_exit", "darkride_unbound_during_fx_exit", "audio_unbound_during_fx_exit", "hud_camera_unbound_during_fx_exit"]:
		_require(bool(active_transition.get(key, false)), name + " " + key)
	_require(not is_instance_valid(old_root), name + " old root is invalid when synchronous call returns")
	_require(is_instance_valid(game.race_root) and game.race_root.get_parent() == game, name + " new world belongs to race owner")
	_require(is_instance_valid(game.player) and game.player.is_inside_tree(), name + " new player is in actual scene tree")
	_require(is_instance_valid(game.camera) and game.camera.is_inside_tree(), name + " new camera is in actual scene tree")
	_require(str(game.world.track_id) == track, name + " keeps the selected actual course")
	var active_roots: int = 0
	for child: Node in game.get_children():
		if child.name == &"ActiveRace":
			active_roots += 1
	_require(active_roots == 1, name + " has only one attached ActiveRace")
	if name == "graphics":
		_require(game.player.transform.is_equal_approx(saved_transform), "Graphics rebuild preserves actual player transform")
		_require(is_equal_approx(float(game.distance), saved_distance), "Graphics rebuild preserves progress")
		_require(str(game.result_id) == saved_result, "Graphics rebuild preserves result identity")
		_require(str(game.graphics_profile) == replacement_profile, "Graphics rebuild uses requested world profile")
		_require(str(quality.graphics_choice()) == replacement_profile, "Graphics rebuild uses requested application profile")
	else:
		_require(is_zero_approx(float(game.distance)), "Restart returns to the actual starting progress")
	await process_frame
	active_transition["after_first_process_frame"] = _memory(name + ":frame_1")
	await process_frame
	active_transition["after_second_process_frame"] = _memory(name + ":frame_2")
	transitions.append(active_transition.duplicate(true))
	active_transition.clear()


func _run() -> void:
	var version: Dictionary = Engine.get_version_info()
	_require(version.major == 4 and version.minor == 6 and version.patch == 3 and version.status == "stable" and version.build == "official" and version.hash == "7d41c59c457bd5a245092b4e7eb2d833e3b3f8c3", "Exact official Godot 4.6.3")
	_require(initial_profile in ["low", "medium", "high"], "Known initial quality profile")
	_require(replacement_profile in ["low", "medium", "high"], "Known replacement quality profile")
	_require(initial_profile != replacement_profile, "Actual graphics-profile change is requested")
	if not failures.is_empty():
		_finish()
		return
	quality = load("res://scripts/systems/render/lumo_quality.gd")
	var tracks: Variant = load("res://scripts/games/kart_tracks.gd")
	_require(track in tracks.IDS, "Known actual course")
	if not failures.is_empty():
		_finish()
		return
	root.size = Vector2i(1280, 720)
	_memory("before_game")
	game = load("res://scenes/games/kart_island.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	await process_frame
	_select_profile(initial_profile)
	game.race_seed = 20261129
	var garage_id: int = game.garage.get_instance_id()
	game._start_selected_race({"mode": "race", "driver": "fox", "kart": "comet", "track": track, "difficulty": "flott"})
	await process_frame
	await process_frame
	_memory("initial_world_settled")
	_require(not is_instance_id_valid(garage_id), "Garage signal owner has completed its original queued release")
	game.child_entered_tree.connect(_child_entered)
	await _transition("restart")
	await _transition("graphics")
	game.queue_free()
	await process_frame
	await process_frame
	_memory("after_game_release")
	_finish()


func _finish() -> void:
	var directory_error: int = DirAccess.make_dir_recursive_absolute(output.get_base_dir())
	if directory_error != OK:
		printerr("[KartRaceLifetime] FAIL cannot create report directory: " + str(directory_error))
		quit(1)
		return
	var file: FileAccess = FileAccess.open(output, FileAccess.WRITE)
	if file == null:
		printerr("[KartRaceLifetime] FAIL cannot open original lifetime report: " + str(FileAccess.get_open_error()))
		quit(1)
		return
	var sources: Dictionary = {}
	for path: String in ["project.godot", "scripts/games/kart_island.gd", "scripts/games/kart_fx/kart_drive_fx.gd", "scripts/games/kart_audio.gd", "scripts/tests/kart_race_world_lifetime_regression.gd"]:
		if FileAccess.file_exists("res://" + path):
			sources[path] = FileAccess.get_sha256("res://" + path)
	var report: Dictionary = {
		"schema": 1, "engine": Engine.get_version_info(), "source_sha256": sources,
		"track": track, "initial_profile": initial_profile, "replacement_profile": replacement_profile,
		"rendering_method": RenderingServer.get_current_rendering_method(),
		"scope": "Actual production-owner initial race, synchronous restart and graphics rebuild; physics ticking disabled to isolate lifetime.",
		"checks": checks, "passed": failures.is_empty(), "failures": failures,
		"transitions": transitions, "memory_samples": samples,
		"memory_reduction_proven": false, "memory_leak_fixed_proven": false,
		"visual_acceptance": false, "device_performance_measured": false,
	}
	file.store_string(JSON.stringify(report, "\t") + "\n")
	var write_error: int = file.get_error()
	file.close()
	if write_error != OK:
		printerr("[KartRaceLifetime] FAIL cannot write original lifetime report: " + str(write_error))
		quit(1)
		return
	if failures.is_empty():
		print("[KartRaceLifetime] PASS " + str(checks) + " checks; no leak or device-performance claim")
	else:
		printerr("[KartRaceLifetime] FAIL " + str(failures.size()) + " checks")
	quit(0 if failures.is_empty() else 1)
