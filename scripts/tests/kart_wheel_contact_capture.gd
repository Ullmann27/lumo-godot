extends SceneTree
## Rendered side view of a production kart at the grounded race height
## (road.height + 0.035 in Y, road normal) on a reference course, in up to
## three drawn states: raw (no contact drop, the former floating view), fixed
## (constant 0.035 m drop of ef8a1705) and settled (LumoRaceKart.settle_on_deck
## as kart_island now calls it; skipped on code without it). --marker adds a
## thin magenta line on the sampled road line. Desktop gl_compatibility render
## under Xvfb; not a Mobile-renderer or device acceptance.
## Usage: xvfb-run ... godot --path . --rendering-method gl_compatibility
##   --script res://scripts/tests/kart_wheel_contact_capture.gd -- --out=/dir
##   [--track=apex_lagune] [--distance=1100] [--lateral=0] [--kart=nala_comet]
##   [--label=prefix] [--view-side=-1]
const WORLD = preload("res://scripts/games/kart_world.gd")
const VEHICLE = preload("res://scripts/games/kart_vehicle.gd")

var out_dir: String = ""
var distance: float = 1100.0
var lateral: float = 0.0
var kart: String = "nala_comet"
var track: String = "apex_lagune"
var label: String = ""
var marker_line: bool = false
## +1 views from the right of the road, -1 from the left (near a road edge).
var view_side: float = 1.0


func _initialize() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--out="):
			out_dir = argument.trim_prefix("--out=")
		elif argument.begins_with("--distance="):
			distance = float(argument.trim_prefix("--distance="))
		elif argument.begins_with("--kart="):
			kart = argument.trim_prefix("--kart=")
		elif argument.begins_with("--track="):
			track = argument.trim_prefix("--track=")
		elif argument.begins_with("--lateral="):
			lateral = float(argument.trim_prefix("--lateral="))
		elif argument.begins_with("--label="):
			label = argument.trim_prefix("--label=")
		elif argument == "--marker":
			marker_line = true
		elif argument.begins_with("--view-side="):
			view_side = signf(float(argument.trim_prefix("--view-side="))) if float(argument.trim_prefix("--view-side=")) != 0.0 else 1.0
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
	world.build(false, track)
	var road: Dictionary = world.sample_road(world.position_at(distance, lateral), distance)
	var basis: Basis = road.basis
	var vehicle = VEHICLE.new()
	vehicle.configure("fox", Color("ff8a3d"), kart)
	vehicle.set_graphics_quality("high")
	world.add_child(vehicle)
	var camera := Camera3D.new()
	camera.fov = 22.0
	world.add_child(camera)
	var surface: Vector3 = road.position
	var side: Vector3 = basis.x * view_side
	var marker := MeshInstance3D.new()
	var strip := BoxMesh.new()
	strip.size = Vector3(0.012, 0.004, 3.2)
	marker.mesh = strip
	var unshaded := StandardMaterial3D.new()
	unshaded.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	unshaded.albedo_color = Color(1.0, 0.1, 0.8)
	marker.material_override = unshaded
	marker.visible = marker_line
	world.add_child(marker)
	var states: Array = [["raw", 0.0], ["fixed", 0.035]]
	if vehicle.has_method("settle_on_deck"):
		states.append(["settled", NAN])
	var prefix: String = label + "_" if not label.is_empty() else ""
	for entry: Array in states:
		# kart_island: grounded height is road.height + 0.035 in Y.
		vehicle.global_transform = Transform3D(basis, surface + Vector3.UP * 0.035)
		if is_nan(float(entry[1])):
			vehicle.settle_on_deck(world, float(road.distance), 0.035)
		else:
			vehicle.set_road_contact_drop(float(entry[1]))
		print("[WheelContactCapture] state=", entry[0], " drop=", vehicle.road_contact_drop)
		for view: Array in [["side", 0.30, 0.05], ["ground", 0.03, 0.0]]:
			var target: Vector3 = surface + basis.y * float(view[1])
			camera.global_position = target + side * 4.2 + basis.y * float(view[2])
			camera.look_at(target, basis.y)
			camera.make_current()
			marker.global_transform = Transform3D(basis, surface + basis.y * 0.002 - side * 0.05)
			await _shot("%s%s_%s_%s_%s_d%d_l%d" % [prefix, track, kart, entry[0], view[0], int(distance * 10.0), int(lateral * 10.0)])
	print("[WheelContactCapture] DONE engine=", Engine.get_version_info().string,
		" renderer=", RenderingServer.get_current_rendering_method())
	quit(0)
