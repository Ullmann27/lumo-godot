extends SceneTree
# Runtime integration including representations, picking, free fly-by, orbit assist,
# explicit teaching view, an in-space cache rebase and camera preservation.
const EXPEDITION := preload("res://scenes/learning/space_expedition.tscn")
const FLOW := preload("res://scripts/learning/weltraum/space_flight.gd")
const APPEARANCE := preload("res://scripts/learning/weltraum/astronomy_appearance.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("[Space catalogue] FAIL: " + message)

func _run() -> void:
	AudioServer.set_bus_mute(0, true)
	var router := root.get_node("SceneRouter")
	router.launch_options = {"reduceAnimations": true, "soundEnabled": false}
	root.content_scale_size = Vector2i(960, 432)
	root.size = root.content_scale_size
	var expedition := EXPEDITION.instantiate()
	root.add_child(expedition)
	for _frame in 5:
		await process_frame
	var labels := {9: "Mond", 10: "Vesta"}
	_check(expedition.bodies.size() == 8 and expedition.sun.name == "Sonne", "legacy eight planets and Sun remain")
	var sun_at: Vector3 = expedition.flight.center(8)
	var mars_dist: float = expedition.flight.center(3).distance_to(sun_at)
	var jupiter_dist: float = expedition.flight.center(4).distance_to(sun_at)
	var vesta_dist: float = expedition.flight.center(10).distance_to(sun_at)
	_check(mars_dist < vesta_dist and vesta_dist < jupiter_dist, "Vesta is drawn beyond Mars but inside Jupiter's distance")
	for id: int in labels:
		var world_name: String = labels[id]
		var mesh := expedition.viewport.get_node_or_null(world_name) as MeshInstance3D
		_check(mesh != null and mesh.mesh != null, "true independent 3D node: " + world_name)
		expedition._toggle_atlas()
		var control := expedition.atlas.find_child("SolarDestination" + str(id), true, false) as Button
		_check(control != null and control.is_visible_in_tree() and control.text.contains(world_name), "reachable Atlas control: " + world_name)
		if control == null or mesh == null:
			expedition._toggle_atlas()
			continue
		var initial: Transform3D = expedition.camera.transform
		control.pressed.emit()
		_check(expedition.beacon_target == id and not expedition.atlas.visible and expedition.camera.transform.is_equal_approx(initial), "Atlas only sets beacon: " + world_name)
		_check(mesh.position.is_equal_approx(expedition.flight.center(id)), "mesh and collision centre agree: " + world_name)
		expedition.guided.pressed.emit()
		_check(expedition.planet == id and expedition.flight.mode == FLOW.Mode.ORBIT, "separately enabled reduced-motion assist: " + world_name)
		var visited: Transform3D = expedition.camera.transform
		expedition.spotlight_button.pressed.emit()
		_check(expedition.celestial_readout.visible and expedition.celestial_readout.text.contains(world_name) and expedition.celestial_readout.text.contains("Modell"), "local explanation and scale disclosure: " + world_name)
		if id == 9:
			root.content_scale_size = Vector2i(360, 640)
			root.size = root.content_scale_size
			for _frame in 5:
				await process_frame
			_check(root.get_visible_rect().encloses(expedition.celestial_scroll.get_global_rect()) and root.get_visible_rect().encloses(expedition.spotlight_button.get_global_rect()), "reading and dismissing still fit a narrow view")
			root.content_scale_size = Vector2i(960, 432)
			root.size = root.content_scale_size
			for _frame in 5:
				await process_frame
			visited = expedition.camera.transform
		expedition.return_to_menu()
		_check(not expedition.celestial_readout.visible and expedition.camera.transform.is_equal_approx(visited), "Android Back closes the facts without changing the exact view: " + world_name)
		expedition.flight.enter_free(expedition.camera)
		expedition._set_beacon_target(-1)
		expedition._pick_body(expedition.camera.unproject_position(mesh.position))
		_check(expedition.beacon_target == id, "visible mesh picking sets the same independent beacon: " + world_name)
		var centre: Vector3 = expedition.flight.center(id)
		var radius: float = expedition.flight.radius(id)
		expedition.camera.position = centre + Vector3.UP * (radius + 0.6)
		expedition.camera.basis = Basis.IDENTITY
		expedition.flight.ship_basis = Basis.IDENTITY
		expedition.flight.view_basis = Basis.IDENTITY
		expedition.flight.translation = Vector3.DOWN
		expedition.flight.velocity = Vector3.DOWN * 680.0
		expedition.flight.step(expedition.camera, 0.05, false)
		_check(expedition.flight.contact == id and expedition.camera.position.distance_to(centre) >= radius and is_zero_approx(expedition.flight.speed), "high speed contacts the body without tunnelling: " + world_name)
		var at_contact: Vector3 = expedition.camera.position
		expedition.flight.translation = Vector3.UP
		for _frame in 15:
			expedition.flight.step(expedition.camera, 0.025, false)
		_check((expedition.camera.position - at_contact).dot(Vector3.UP) > 0.3 and expedition.flight.mode == FLOW.Mode.FREE, "retreat manually with no track: " + world_name)
		expedition.flight.stop_motion()
		expedition.reduced = false
		expedition.select_planet(2)
		for _frame in 320:
			expedition.flight.step(expedition.camera, 0.025, false)
		_check(expedition.planet == 2 and expedition.flight.mode == FLOW.Mode.ORBIT, "returns independently to Earth: " + world_name)
		expedition.reduced = true

	var belt := expedition.viewport.get_node_or_null("Hauptguertel") as MultiMeshInstance3D
	_check(belt != null and belt.multimesh != null and belt.multimesh.instance_count >= 24, "main belt reads as sparse, true animated-camera 3D scenery")
	if belt != null:
		var layout := APPEARANCE.asteroid_belt_layout(sun_at, expedition.flight.center(10))
		var independent := layout.size() == belt.multimesh.instance_count
		for instance: Transform3D in layout:
			var local := instance.origin
			independent = independent and Vector2(local.x, local.z).length() > mars_dist and Vector2(local.x, local.z).length() < jupiter_dist
		_check(independent, "every illustrated belt body lives between the compressed Mars and Jupiter radii")
		expedition._set_scale(1)
		_check(not belt.visible and not expedition.viewport.get_node("Mond").visible and not expedition.viewport.get_node("Vesta").visible, "solar bodies do not bleed into the galactic sector")
		expedition._set_scale(0)
		_check(belt.visible and expedition.viewport.get_node("Mond").visible and expedition.viewport.get_node("Vesta").visible, "return restores all solar meshes")
		expedition.flight.enter_free(expedition.camera)
		expedition.camera.position = Vector3(100, 4, 380)
		var range_before: Array[Vector3] = []
		for object_name in ["Hauptguertel", "Mond", "Vesta"]:
			range_before.append(expedition.viewport.get_node(object_name).position - expedition.camera.position)
		expedition._rebase_flight_frame()
		for i in 3:
			var object := expedition.viewport.get_node(["Hauptguertel", "Mond", "Vesta"][i]) as Node3D
			_check((object.position - expedition.camera.position).is_equal_approx(range_before[i]), "relative position survives origin rebase: " + String(object.name))
		for id: int in labels:
			_check(expedition.viewport.get_node(labels[id]).position.is_equal_approx(expedition.flight.center(id)), "post-rebase collision and mesh: " + labels[id])
	expedition.queue_free()
	await process_frame
	print("[Space catalogue] checks=%d failures=%d" % [checks, failures])
	quit(1 if failures else 0)
