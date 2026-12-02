extends SceneTree
## Rendered side view of a production kart on normal Apex asphalt at the
## grounded game height (road.height + 0.035): without the race contact drop
## (former floating view) and with kart_island's drop. A thin magenta line lies
## on the sampled road surface. Desktop gl_compatibility render under Xvfb;
## not a Mobile-renderer or device acceptance.
## Usage: xvfb-run ... godot --path . --rendering-method gl_compatibility
##   --script res://scripts/tests/kart_wheel_contact_capture.gd -- --out=/dir
const WORLD = preload("res://scripts/games/kart_world.gd")
const VEHICLE = preload("res://scripts/games/kart_vehicle.gd")

var out_dir: String = ""
var distance: float = 1100.0
var kart: String = "nala_comet"


func _initialize() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--out="):
			out_dir = argument.trim_prefix("--out=")
		elif argument.begins_with("--distance="):
			distance = float(argument.trim_prefix("--distance="))
		elif argument.begins_with("--kart="):
			kart = argument.trim_prefix("--kart=")
	call_deferred("_run")


func _shot(label: String) -> void:
	for frame in range(8):
		await process_frame
	await RenderingServer.frame_post_draw
	var path: String = out_dir.path_join(label + ".png")
	var ok: bool = root.get_texture().get_image().save_png(path) == OK
	print("[WheelContactCapture] ", label, " saved=", ok, " ", path)


func _run() -> void:
	root.size = Vector2i(1280, 720)
	var world = WORLD.new()
	root.add_child(world)
	world.build(false, "apex_lagune")
	var road: Dictionary = world.sample_road(world.position_at(distance, 0.0), distance)
	var basis: Basis = road.basis
	var vehicle = VEHICLE.new()
	vehicle.configure("fox", Color("ff8a3d"), kart)
	vehicle.set_graphics_quality("high")
	world.add_child(vehicle)
	var camera := Camera3D.new()
	camera.fov = 22.0
	world.add_child(camera)
	var surface: Vector3 = road.position
	var side: Vector3 = basis.x
	# Debug marker: a thin unshaded line lying exactly on the sampled road
	# surface across the kart, so a wheel gap shows as asphalt between line
	# and tyre in the low side view.
	var marker := MeshInstance3D.new()
	var strip := BoxMesh.new()
	strip.size = Vector3(0.012, 0.004, 3.2)
	marker.mesh = strip
	var unshaded := StandardMaterial3D.new()
	unshaded.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	unshaded.albedo_color = Color(1.0, 0.1, 0.8)
	marker.material_override = unshaded
	world.add_child(marker)
	for entry: Array in [["without_contact_drop", 0.0], ["with_contact_drop", 0.035]]:
		vehicle.set_road_contact_drop(float(entry[1]))
		vehicle.global_transform = Transform3D(basis, surface + basis.y * 0.035)
		for view: Array in [["side", 0.30, 0.05], ["ground", 0.03, 0.0]]:
			var target: Vector3 = surface + basis.y * float(view[1])
			camera.global_position = target + side * 4.2 + basis.y * float(view[2])
			camera.look_at(target, basis.y)
			camera.make_current()
			# Marker on the surface, on the far side of the near wheels.
			marker.global_transform = Transform3D(basis, surface + basis.y * 0.002 - side * 0.05)
			await _shot("%s_%s_%s_d%d" % [kart, entry[0], view[0], int(distance)])
	print("[WheelContactCapture] DONE engine=", Engine.get_version_info().string,
		" renderer=", RenderingServer.get_current_rendering_method())
	quit(0)
