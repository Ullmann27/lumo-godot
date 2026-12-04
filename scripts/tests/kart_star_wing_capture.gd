extends SceneTree
## Real renderer check of the Meshy "Sternflügel" (wing/stern): thumbnail of
## the part alone and three production karts with the wing mounted.
## godot --rendering-method gl_compatibility --script
##   res://scripts/tests/kart_star_wing_capture.gd -- --out=<dir> [--thumb=<png>]
const PRODUCTION = preload("res://scripts/games/kart_production_vehicle.gd")
const CATALOG = preload("res://scripts/games/kart_part_catalog.gd")

var out_dir: String = "user://kart_star_wing"
var thumb_path: String = ""
var failures: int = 0


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_dir = arg.trim_prefix("--out=")
		elif arg.begins_with("--thumb="):
			thumb_path = arg.trim_prefix("--thumb=")
	call_deferred("_run")


func _check(ok: bool, text: String) -> void:
	if not ok:
		failures += 1
		print("[StarWing] FAIL: " + text)


func _stage(background: Color, transparent: bool) -> Node3D:
	var stage := Node3D.new()
	root.add_child(stage)
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = background
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("e6f0ff")
	environment.ambient_light_energy = 0.7
	var world_environment := WorldEnvironment.new()
	world_environment.environment = environment
	stage.add_child(world_environment)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-42, -150, 0)
	key.light_energy = 1.3
	stage.add_child(key)
	root.transparent_bg = transparent
	return stage


func _shot(file: String) -> void:
	for frame in range(6):
		await process_frame
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	_check(image != null and image.save_png(file) == OK, "write " + file)
	print("[StarWing] wrote " + file)


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	var entry: Dictionary = CATALOG.option("wing", "stern")
	_check(str(entry.get("node", "")) == "Wing_Star", "catalog has the star wing")
	if not thumb_path.is_empty():
		root.size = Vector2i(256, 256)
		var stage := _stage(Color(0, 0, 0, 0), true)
		var packed := load(str(entry.file)) as PackedScene
		var part := packed.instantiate()
		stage.add_child(part)
		var camera := Camera3D.new()
		camera.fov = 30.0
		stage.add_child(camera)
		camera.look_at_from_position(Vector3(1.05, 0.75, 1.45), Vector3(0, 0.22, 0.04))
		camera.make_current()
		await _shot(thumb_path)
		stage.free()
	root.size = Vector2i(1280, 720)
	for id in ["comet", "terra", "phantom"]:
		var stage := _stage(Color("6c95b6"), false)
		var kart = PRODUCTION.new()
		stage.add_child(kart)
		_check(kart.build(id, {"wing": "stern"}, {}), id + " builds")
		kart.apply_parts({"wing": "stern"})
		var mounts: Array = kart.find_children("Mount_Wing_Star*", "Node3D", true, false)
		_check(mounts.size() == 1, id + " carries one star wing")
		var meshes: int = 0
		for mount in mounts:
			meshes += mount.find_children("*", "MeshInstance3D", true, false).size()
		_check(meshes >= 1, id + " star wing has a mesh")
		var camera := Camera3D.new()
		camera.fov = 38.0
		stage.add_child(camera)
		camera.look_at_from_position(Vector3(2.6, 1.7, 3.6), Vector3(0, 0.55, 0.3))
		camera.make_current()
		await _shot(out_dir.path_join("star_wing_%s.png" % id))
		stage.free()
	print("[StarWing] PASS" if failures == 0 else "[StarWing] FAIL")
	quit(0 if failures == 0 else 1)
