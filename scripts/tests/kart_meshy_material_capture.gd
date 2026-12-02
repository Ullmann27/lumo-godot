extends SceneTree
## Isolated material diagnosis; does not claim to capture the full garage/APK.
## Supply --asset-dir=/absolute/directory containing comet/glider/phantom.glb
## and --output-dir=/absolute/directory. Uses the actual production adapter.

const ADAPTER = preload("res://scripts/games/kart_meshy_material.gd")
const ASSETS := [
	{"id": "comet", "factory": Color("2557d6")},
	{"id": "glider", "factory": Color("dff0ff")},
	{"id": "phantom", "factory": Color("1b1233")},
]
var output_dir := ""
var asset_dir := ""
var stage: Node3D
var camera: Camera3D
var floor_mesh: MeshInstance3D
var caption: Label
var report: Dictionary = {}


func _initialize() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--asset-dir="):
			asset_dir = argument.trim_prefix("--asset-dir=")
		elif argument.begins_with("--output-dir="):
			output_dir = argument.trim_prefix("--output-dir=")
	if asset_dir.is_empty() or output_dir.is_empty() or DisplayServer.get_name() == "headless":
		push_error("Material capture requires a real renderer, --asset-dir and --output-dir.")
		quit(2)
		return
	call_deferred("_run")


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(output_dir)
	root.size = Vector2i(1200, 800)
	root.content_scale_size = Vector2i(1200, 800)
	root.msaa_3d = Viewport.MSAA_4X
	_build_stage()
	report = {
		"scope": "isolated Meshy material diagnostic; no full-game or Android acceptance",
		"engine": Engine.get_version_info().string,
		"renderer": RenderingServer.get_current_rendering_method(),
		"adapter": RenderingServer.get_video_adapter_name(),
		"size": [1200, 800],
		"material_adapter_sha256": FileAccess.get_sha256("res://scripts/games/kart_meshy_material.gd"),
		"shader_sha256": FileAccess.get_sha256("res://assets/shaders/kart_meshy_paint.gdshader"),
		"captures": [],
	}
	for entry in ASSETS:
		if not await _capture_asset(str(entry.id), entry.factory):
			quit(1)
			return
	var file := FileAccess.open(output_dir.path_join("material-capture.json"), FileAccess.WRITE)
	if file == null:
		push_error("Cannot write material capture report.")
		quit(1)
		return
	file.store_string(JSON.stringify(report, "\t") + "\n")
	file.close()
	print("[MeshyMaterialCapture] PASS captures=%d" % report.captures.size())
	quit(0)


func _capture_asset(id: String, factory: Color) -> bool:
	var path := asset_dir.path_join(id + ".glb")
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	if document.append_from_file(path, state) != OK:
		push_error("Cannot load actual source: " + path)
		return false
	var asset := document.generate_scene(state) as Node3D
	if asset == null:
		return false
	stage.add_child(asset)
	var mesh := asset as MeshInstance3D
	if mesh == null:
		for candidate in asset.find_children("*", "MeshInstance3D", true, false):
			mesh = candidate as MeshInstance3D
			break
	if mesh == null or mesh.mesh == null:
		asset.queue_free()
		return false
	var bounds: AABB = mesh.global_transform * mesh.get_aabb()
	var center := bounds.get_center()
	var extent := maxf(bounds.size.x, maxf(bounds.size.y, bounds.size.z))
	camera.position = center + Vector3(-1.35, 0.88, 1.25) * extent
	camera.look_at(center + Vector3.UP * extent * 0.06)
	camera.size = extent * 1.72
	floor_mesh.position = Vector3(center.x, bounds.position.y - 0.015, center.z)
	var originals: Array[StandardMaterial3D] = []
	for surface in range(mesh.mesh.get_surface_count()):
		originals.append(mesh.mesh.surface_get_material(surface) as StandardMaterial3D)
	for mode in ["before", "factory_finish", "red_paint"]:
		for surface in range(originals.size()):
			var finish: Material = originals[surface]
			if mode != "before":
				finish = ADAPTER.create(originals[surface], factory, Color("b3202a") if mode == "red_paint" else factory)
			mesh.set_surface_override_material(surface, finish)
		caption.text = "LUMO · %s · %s\nMaterialdiagnose · Godot %s · identische Kamera und Beleuchtung" % [id, mode, Engine.get_version_info().string]
		for frame in range(4):
			await process_frame
			await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		var destination := output_dir.path_join(id + "_" + mode + ".png")
		if image == null or image.is_empty() or image.save_png(destination) != OK:
			push_error("Missing actual rendered image: " + destination)
			asset.queue_free()
			return false
		report.captures.append({
			"id": id, "mode": mode, "file": destination.get_file(),
			"source_sha256": FileAccess.get_sha256(path),
			"image_sha256": FileAccess.get_sha256(destination),
			"camera_transform": str(camera.transform), "camera_size": camera.size,
		})
	asset.queue_free()
	await process_frame
	await RenderingServer.frame_post_draw
	return true


func _build_stage() -> void:
	stage = Node3D.new()
	root.add_child(stage)
	var world := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("17202f")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.ambient_light_energy = 0.42
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	var sky_material := PanoramaSkyMaterial.new()
	var image := Image.create(256, 128, false, Image.FORMAT_RGB8)
	for y in range(128):
		for x in range(256):
			var colour := Color("68717a") if y < 64 else Color("253040")
			if y > 14 and y < 38 and x % 55 < 16:
				colour = Color("f8f5ee")
			image.set_pixel(x, y, colour)
	sky_material.panorama = ImageTexture.create_from_image(image)
	var sky := Sky.new()
	sky.sky_material = sky_material
	environment.sky = sky
	world.environment = environment
	stage.add_child(world)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-42, -35, 0)
	key.light_color = Color("ffead2")
	key.light_energy = 1.1
	stage.add_child(key)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-15, 145, 0)
	fill.light_color = Color("a8cfff")
	fill.light_energy = 0.48
	stage.add_child(fill)
	floor_mesh = MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(20, 20)
	floor_mesh.mesh = plane
	var floor_material := StandardMaterial3D.new()
	floor_material.albedo_color = Color("253345")
	floor_material.roughness = 0.65
	floor_mesh.material_override = floor_material
	stage.add_child(floor_mesh)
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	stage.add_child(camera)
	camera.make_current()
	var layer := CanvasLayer.new()
	root.add_child(layer)
	caption = Label.new()
	caption.position = Vector2(28, 24)
	caption.add_theme_font_size_override("font_size", 22)
	layer.add_child(caption)
