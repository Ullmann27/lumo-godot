extends SceneTree
var output_dir: String = ""
func _initialize() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("Pilot capture needs an actual renderer")
		quit(2)
		return
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--output-dir="):
			output_dir = arg.trim_prefix("--output-dir=")
	if output_dir.is_empty():
		quit(2)
		return
	call_deferred("_run")
func _run() -> void:
	root.size = Vector2i(1200, 900)
	root.msaa_3d = Viewport.MSAA_4X
	DirAccess.make_dir_recursive_absolute(output_dir)
	var scene: Node3D = load("res://scenes/prototypes/sternenretter_showroom.tscn").instantiate()
	scene.auto_rotate = false
	root.add_child(scene)
	var records: Array[Dictionary] = []
	for lod: int in range(3):
		scene.set_lod(lod)
		for frame: int in range(5):
			await process_frame
			await RenderingServer.frame_post_draw
		var image: Image = root.get_texture().get_image()
		var file: String = output_dir.path_join("sternenretter_lod%d.png" % lod)
		if image == null or image.is_empty() or image.save_png(file) != OK:
			quit(1)
			return
		records.append({"lod": lod, "file": file.get_file(), "sha256": FileAccess.get_sha256(file)})
	var report := FileAccess.open(output_dir.path_join("sternenretter-capture.json"), FileAccess.WRITE)
	report.store_string(JSON.stringify({"engine": Engine.get_version_info().string, "renderer": RenderingServer.get_current_rendering_method(), "scope": "actual imported pilot, no race or Android acceptance", "captures": records}, "\t")+"\n")
	report.close()
	print("[SternenretterCapture] PASS frames=3")
	scene.queue_free()
	await process_frame
	quit(0)

