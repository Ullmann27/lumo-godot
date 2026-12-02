extends SceneTree
## Real renderer smoke, separate from driven races and Android/device acceptance.
const TEARDOWN = preload("res://scripts/tests/helpers/kart_scene_teardown.gd")
const AUDIO_TEARDOWN = preload("res://scripts/tests/lumo_scene_teardown.gd")
const RULES = preload("res://scripts/games/kart_reference_rules.gd")
const SHADERS: Array[String] = ["kart_reference_stone", "kart_scenery_foliage",
	"kart_reference_bay_fire", "kart_reference_turf", "kart_reference_water",
	"kart_tyre_sparks", "kart_water_lane_marks", "kart_water_window_streams"]
var destination: String = "user://native_candidate_render"
var observations: Array[Dictionary] = []
var failures: Array[String] = []


func _initialize() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--report-directory="):
			destination = argument.trim_prefix("--report-directory=")
	call_deferred("_run")


func _check(ok: bool, detail: String) -> void:
	if not ok:
		failures.append(detail)
		push_error("[NativeCandidateRender] " + detail)


func _draw(label: String, details: Dictionary = {}) -> void:
	for _frame in range(3):
		await process_frame
		await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	_check(image != null and not image.is_empty(), label + ": actual renderer pixels")
	if image == null or image.is_empty():
		return
	_check(image.get_width() == 1280 and image.get_height() == 720, label + ": actual framebuffer size")
	_check(image.save_png(destination.path_join(label + ".png")) == OK, label + ": original framebuffer saved")
	var row: Dictionary = details.duplicate(true)
	row["id"] = label
	row["image"] = label + ".png"
	row["drawn_frames"] = 3
	row["width"] = image.get_width()
	row["height"] = image.get_height()
	observations.append(row)


func _shader_fixtures() -> void:
	var stage := Node3D.new()
	root.add_child(stage)
	var camera := Camera3D.new()
	stage.add_child(camera)
	camera.position = Vector3(0, 2, 13)
	camera.look_at(Vector3.ZERO)
	camera.current = true
	var sun := DirectionalLight3D.new()
	stage.add_child(sun)
	sun.rotation_degrees = Vector3(-35, -25, 0)
	for index in range(SHADERS.size()):
		var mesh := MeshInstance3D.new()
		mesh.mesh = BoxMesh.new()
		var material := ShaderMaterial.new()
		material.shader = load("res://assets/shaders/" + SHADERS[index] + ".gdshader") as Shader
		_check(material.shader != null, "Actual shader loads: " + SHADERS[index])
		mesh.material_override = material
		stage.add_child(mesh)
		mesh.position = Vector3((float(index % 4) - 1.5) * 2.3, (0.5 - float(index / 4)) * 2.3, 0)
	await _draw("changed_shader_fixtures", {"shaders": SHADERS, "scope": "visible placed boxes force shader pipelines"})
	_check(await TEARDOWN.release_scene(self, stage, "[NativeCandidateRender] shaders"), "Shader scene releases")


func _run() -> void:
	_check(DisplayServer.get_name() != "headless", "A real display renderer is required")
	_check(Engine.get_version_info().string.begins_with("4.6.3"), "Pinned Godot 4.6.3")
	if not failures.is_empty():
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(destination)
	root.size = Vector2i(1280, 720)
	var game: Variant = load("res://scenes/games/kart_island.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	await _draw("actual_main_menu", {"scope": "production Kart scene and initial menu"})
	for id: String in ["apex_lagune", "tiefenrausch"]:
		game.graphics_profile = "high"
		game.lightweight = false
		game._start_selected_race({"mode": "race", "driver": "fox", "kart": "comet", "track": id, "difficulty": "flott"})
		await process_frame
		_check(str(game.world.track_id) == id and str(game.track_id) == id, "Actual selected course: " + id)
		game.countdown = 0.0
		game.preview_left = 0.0
		game._update_camera(1.0 / 60.0, true)
		game._update_hud()
		var revision: String = str(RULES.data(game.world).get("revision", ""))
		_check(revision == ("20261129-r3" if id == "apex_lagune" else "20261129-r2"), "Actual course revision: " + id)
		await _draw("actual_" + id + "_start", {"track": id, "revision": revision, "scope": "production start camera; no lap claim"})
	game.abandoned = true
	_check(await TEARDOWN.release_scene(self, game, "[NativeCandidateRender] kart"), "Production scene releases")
	game = null
	await _shader_fixtures()
	_check(await AUDIO_TEARDOWN.release(self, "[NativeCandidateRender]"), "Global audio releases")
	var report: Dictionary = {"schema": "lumo.native-render-smoke/v1", "engine": Engine.get_version_info().string,
		"display_server": DisplayServer.get_name(), "rendering_method": RenderingServer.get_current_rendering_method(),
		"rendering_driver": RenderingServer.get_current_rendering_driver_name(), "adapter": RenderingServer.get_video_adapter_name(),
		"observations": observations, "failures": failures, "passed": failures.is_empty(),
		"release_accepted": false, "device_performance_measured": false, "whole_races_driven": false}
	var file := FileAccess.open(destination.path_join("render-smoke.json"), FileAccess.WRITE)
	_check(file != null, "Renderer report is writable")
	if file != null:
		file.store_string(JSON.stringify(report, "\t"))
	print("[NativeCandidateRender] PASS" if failures.is_empty() else "[NativeCandidateRender] FAIL")
	quit(0 if failures.is_empty() else 1)
