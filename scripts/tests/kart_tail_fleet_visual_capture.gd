extends "res://scripts/tests/kart_tail_fleet_capture.gd"
## Real engine review views of the same production rigs and driven poses as the
## geometric capture. These are labelled review cameras, never race footage.
const REVIEW_VIEWS: Dictionary = {
    "rear": Vector3(0.0, 1.45, 3.7),
    "side": Vector3(-3.5, 1.25, 0.15),
    "rear_quarter": Vector3(-2.7, 1.75, 3.1),
    "cockpit": Vector3(-0.35, 2.8, -1.2),
}
var visual_rows: Array[Dictionary] = []


func _run() -> void:
    _arguments()
    var explicit_lods := false
    for argument: String in OS.get_cmdline_user_args():
        explicit_lods = explicit_lods or argument.begins_with("--lods=")
    if not explicit_lods:
        selected_lods = [0]
    if DisplayServer.get_name() == "headless":
        push_error("Driver image evidence requires a real display renderer, for example Xvfb.")
        quit(1)
        return
    root.size = Vector2i(1280, 720)
    DirAccess.make_dir_recursive_absolute(output_directory)
    var stage := Node3D.new()
    stage.name = "ActualProductionDriverReview"
    root.add_child(stage)
    var environment := WorldEnvironment.new()
    environment.environment = Environment.new()
    environment.environment.background_mode = Environment.BG_COLOR
    environment.environment.background_color = Color(0.14, 0.19, 0.25)
    environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    environment.environment.ambient_light_color = Color(0.82, 0.89, 1.0)
    environment.environment.ambient_light_energy = 0.25
    stage.add_child(environment)
    var key_light := DirectionalLight3D.new()
    key_light.rotation_degrees = Vector3(-42.0, -32.0, 0.0)
    key_light.light_energy = 0.65
    key_light.shadow_enabled = true
    stage.add_child(key_light)
    var fill := DirectionalLight3D.new()
    fill.rotation_degrees = Vector3(-25.0, 145.0, 0.0)
    fill.light_energy = 0.15
    stage.add_child(fill)
    var floor_mesh := MeshInstance3D.new()
    var plane := PlaneMesh.new()
    plane.size = Vector2(12.0, 12.0)
    floor_mesh.mesh = plane
    var floor_material := StandardMaterial3D.new()
    floor_material.albedo_color = Color(0.18, 0.23, 0.29)
    floor_material.roughness = 0.9
    floor_mesh.material_override = floor_material
    stage.add_child(floor_mesh)
    var camera := Camera3D.new()
    camera.fov = 43.0
    camera.near = 0.04
    camera.current = true
    stage.add_child(camera)
    for design: String in selected_designs:
        var kart: Node3D = VEHICLE.new()
        kart.configure("fox", Color.WHITE, design)
        kart.set_animated_lumo_enabled(true)
        stage.add_child(kart)
        kart.set_process(false)
        if not is_instance_valid(kart.production_vehicle) or not is_instance_valid(kart.production_lumo_seat):
            failures.append(design + " missing actual production hull or original driver")
            kart.free()
            continue
        if kart.lumo_animation.actor.model_load_kind != "imported_packed_scene":
            failures.append(design + " original driver was not loaded from the imported production asset")
            kart.free()
            continue
        for phase: String in selected_phases:
            _drive_pose(kart, phase)
            for level: int in selected_lods:
                kart.production_vehicle.set_lod(level)
                var family := _family_evidence(kart, "%s_%s_lod%d" % [design, phase, level])
                for view: String in REVIEW_VIEWS:
                    camera.position = REVIEW_VIEWS[view]
                    camera.look_at(Vector3(0.0, 0.36, -0.20) if view == "cockpit" else Vector3(0.0, 0.65, 0.12), Vector3.UP)
                    await process_frame
                    await RenderingServer.frame_post_draw
                    var key := "%s_%s_lod%d_%s" % [design, phase, level, view]
                    var picture: Image = root.get_texture().get_image()
                    if picture == null or picture.is_empty() or picture.save_png(output_directory + "/" + key + ".png") != OK:
                        failures.append(key + " image could not be saved")
                        continue
                    visual_rows.append({"key": key, "file": key + ".png", "design": design,
                        "phase": phase, "lod": level, "view": view, "lod_family": family, "resolution": [picture.get_width(), picture.get_height()],
                        "shell": kart.production_vehicle.shell_path, "meshy_shell": kart.production_vehicle.meshy_shell_path,
                        "shell_sha256": FileAccess.get_sha256(kart.production_vehicle.shell_path),
                        "meshy_sha256": FileAccess.get_sha256(kart.production_vehicle.meshy_shell_path) if not kart.production_vehicle.meshy_shell_path.is_empty() else "",
                        "original_lumo_sha256": FileAccess.get_sha256(kart.lumo_animation.actor.visual.scene_file_path),
                        "driver_airborne": kart.driver_airborne, "hit_amount": kart.lumo_animation.hit_amount,
                        "landing_amount": kart.lumo_animation.landing_amount})
        kart.free()
    var expected_images: int = selected_designs.size() * selected_phases.size() * selected_lods.size() * REVIEW_VIEWS.size()
    if expected_images == 0 or visual_rows.size() != expected_images:
        failures.append("Incomplete image matrix: expected %d, captured %d" % [expected_images, visual_rows.size()])
    var report := FileAccess.open(output_directory + "/visual_index.json", FileAccess.WRITE)
    if report == null:
        push_error("Driver image index could not be saved")
        quit(1)
        return
    report.store_string(JSON.stringify({"status": "CAPTURED_FOR_VISUAL_REVIEW" if failures.is_empty() else "FAIL",
        "scope": "Actual Godot production meshes and original evaluated driver; four fixed review cameras, including visible seat/pedal support. No gameplay or device-performance claim.",
        "engine": Engine.get_version_info().string, "display": DisplayServer.get_name(),
        "review_lighting": {"revision": "driver_studio_balanced_r02",
            "ambient_energy": 0.25, "key_energy": 0.65, "fill_energy": 0.15,
            "reason": "Preserve visible white fur and inner-cockpit surface detail; original asset materials are unchanged."},
        "seat_sha256": FileAccess.get_sha256("res://scripts/games/kart_production_lumo_seat.gd"),
        "expected_images": expected_images, "samples": visual_rows, "failures": failures}, "\t"))
    report.close()
    print("[TailFleetVisual] ", "CAPTURE PASS" if failures.is_empty() else "FAIL", " images=", visual_rows.size())
    quit(0 if failures.is_empty() else 1)

