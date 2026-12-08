extends SceneTree
# Diagnostic, no physical GPU or Android claims. Identical scripted workload
# can run before/after a proposed change on one engine and environment.
const EXPEDITION := preload("res://scenes/learning/space_expedition.tscn")
const SAMPLES := 2400

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	AudioServer.set_bus_mute(0, true)
	root.content_scale_size = Vector2i(1280, 720)
	root.size = root.content_scale_size
	root.get_node("SceneRouter").launch_options = {"reduceAnimations": true, "soundEnabled": false}
	var perf := root.get_node("PerformanceManager")
	var counts: Array[Dictionary] = []
	for profile in ["high", "medium", "low"]:
		perf.set_graphics_choice(profile, false)
		var init_start := Time.get_ticks_usec()
		var scene := EXPEDITION.instantiate()
		root.add_child(scene)
		var startup := Time.get_ticks_usec() - init_start
		await process_frame
		await process_frame
		var samples := PackedInt64Array()
		for i in range(-120, SAMPLES):
			var t := float(i)
			# Traverse near and far scenes repeatedly with identical physical poses,
			# including standard GDScript simulation, positions, collision and HUD.
			# The point at z >= 360 also exercises Floating Origin.
			var location := Vector3(sin(t * 0.006) * 55.0, 12.0, 140.0 + cos(t * 0.004) * 238.0)
			# Convert the fixed model route to the current floating origin.
			scene.camera.position = location - scene.flight.origin
			var start := Time.get_ticks_usec()
			scene._process(0.016)
			var cost := Time.get_ticks_usec() - start
			if i >= 0:
				samples.append(cost)
		samples.sort()
		counts.append({
			"profile": profile, "samples": SAMPLES, "startup_us": startup,
			"median_frame_us": samples[SAMPLES / 2], "p95_frame_us": samples[int(SAMPLES * 0.95)],
			"worst_frame_us": samples[-1],
			"viewport": str(scene.viewport.get_visible_rect().size),
			"static_memory_bytes": Performance.get_monitor(Performance.MEMORY_STATIC),
		})
		scene.queue_free()
		await process_frame
	print(JSON.stringify({"scope": "headless CPU script only, assets resident after warmup and no GPU rendering", "traces": counts}))
	quit(0)
