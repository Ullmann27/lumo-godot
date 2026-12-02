extends SceneTree
const WORLD = preload("res://scripts/games/kart_world.gd")
var failures: int = 0
func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error("[KartCinemaRock] " + message)
func _initialize() -> void:
	call_deferred("_run")
func _check(track: String, low: bool, cinema: bool) -> void:
	var w = WORLD.new()
	w.track_id = track
	w.low_detail = low
	root.add_child(w)
	w._prop("rock", Vector3(1,2,1), Vector3.ONE * 3.0, Color("b8b6a0"))
	w._prop("rock", Vector3(90,2,1), Vector3.ONE * 3.0, Color("94b4ce"))
	w._flush_instances()
	_expect(not w.has_meta(&"catalog_quality_pass"), "An unbuilt preview must not consume the course decoration pass")
	var found: int = 0
	var material: Material = null
	for child in w.get_children():
		if not child is MultiMeshInstance3D:
			continue
		_expect(child.multimesh.use_colors, "Rock batches retain their instance colors")
		if cinema:
			_expect(child.material_override is ShaderMaterial, "Harbor rocks require the cinematic shader")
			if not child.material_override is ShaderMaterial:
				continue
			_expect(child.material_override.shader.code.contains("COLOR.rgb"), "The cinematic shader uses instance color")
			if material != null:
				_expect(material == child.material_override, "Rock batches share one material")
			material = child.material_override
		else:
			_expect(child.material_override is StandardMaterial3D, "Mobile and other tracks retain their standard material")
			if not child.material_override is StandardMaterial3D:
				continue
			_expect(child.material_override.vertex_color_use_as_albedo, "The fallback material uses instance color")
		found += 1
	_expect(found == 2, "Both preview batches must remain present without roadside decorations")
	w.queue_free()
func _run() -> void:
	_check("sonnenhafen", false, true)
	_check("sonnenhafen", true, false)
	_check("zauberwald", false, false)
	for i in range(6):
		await process_frame
	if failures > 0:
		print("[KartCinemaRock] FAIL: ", failures)
		quit(1)
		return
	print("[KartCinemaRock] PASS: one shared shader, low mobile and non-harbor unchanged")
	quit(0)
