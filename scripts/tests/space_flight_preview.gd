extends SceneTree

const SCENE := preload("res://scenes/learning/space_expedition.tscn")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var router := root.get_node("SceneRouter")
	router.launch_options = {"reduceAnimations": true, "soundEnabled": false}
	var expedition := SCENE.instantiate()
	root.add_child(expedition)
	var output := OS.get_environment("LUMO_PREVIEW_DIR")
	if output.is_empty():
		printerr("LUMO_PREVIEW_DIR is required")
		quit(2)
		return
	for entry in [[2, "01-erde"], [5, "02-saturn"], [7, "03-neptun"], [-1, "04-milchstrasse"], [-2, "05-kosmisches-netz"]]:
		if entry[0] < 0:
			expedition._set_scale(-entry[0])
		else:
			expedition.select_planet(entry[0])
		for _frame in 5:
			await RenderingServer.frame_post_draw
		var frame := root.get_texture().get_image()
		if frame == null or frame.is_empty():
			printerr("No rendered image")
			quit(3)
			return
		var result := frame.save_png(output.path_join(entry[1] + ".png"))
		if result != OK:
			printerr("PNG save failed: ", result)
			quit(4)
			return
	quit(0)
