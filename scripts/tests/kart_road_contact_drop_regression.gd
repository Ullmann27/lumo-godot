extends SceneTree
## Race contact drop: kart_island keeps grounded karts 0.035 m above the road
## (gameplay height) and spawns them with the visible kart lowered by that
## amount; each race step then settles the drawn kart on the drawn deck
## (LumoRaceKart.settle_on_deck, bounds in kart_drawn_contact_bounds_regression).
## For every fleet kart the lowest tyre point must follow the drop (also a
## negative one, the lift at road kinks), the driver must keep its place
## relative to the kart body, a rebuild keeps the drop, drop 0 (garage, menu)
## restores the authored model, and the four contact corners lie at the
## authored tyre bottom. Headless geometry; the rendered side view is
## kart_wheel_contact_capture.gd.
const VEHICLE = preload("res://scripts/games/kart_vehicle.gd")
const FLEET = preload("res://scripts/games/kart_fleet.gd")
const ISLAND_SOURCE: String = "res://scripts/games/kart_island.gd"
const DROP: float = 0.035
const TOLERANCE: float = 0.0005

var failures: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func _tyre_bottom(vehicle: Node3D) -> float:
	var lowest: float = INF
	var inverse: Transform3D = vehicle.global_transform.affine_inverse()
	var stack: Array[Node] = [vehicle]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		stack.append_array(node.get_children())
		var mesh_node := node as MeshInstance3D
		if mesh_node == null or mesh_node.mesh == null or not mesh_node.is_visible_in_tree():
			continue
		if not str(mesh_node.name).contains("Wheel_") or not str(mesh_node.name).ends_with("_Mesh"):
			continue
		var to_vehicle: Transform3D = inverse * mesh_node.global_transform
		for point in mesh_node.mesh.get_faces():
			lowest = minf(lowest, (to_vehicle * point).y)
	return lowest


func _driver_to_body(vehicle) -> float:
	var body: Node3D = vehicle.find_child("ProductionKart", false, false)
	var driver: Node3D = vehicle.driver
	return driver.global_position.y - body.global_position.y


func _check(condition: bool, label: String) -> void:
	if not condition:
		failures.append(label)


func _run() -> void:
	var island: String = FileAccess.get_file_as_string(ISLAND_SOURCE)
	_check(island.count("set_road_contact_drop(GROUND_CLEARANCE)") == 5,
		"player, rivals and ghost spawn with the race drop; airborne player and flying rivals keep it")
	_check(island.count(".settle_on_deck(world, ") == 3, "player, rivals and ghost settle on the drawn deck")
	_check(island.count("_settle_drawn_contact()") == 2, "every race step settles the drawn contact")
	var checked: int = 0
	for id: String in FLEET.ids():
		var vehicle = VEHICLE.new()
		vehicle.configure("fox", Color("ff8a3d"), id)
		vehicle.set_graphics_quality("high")
		root.add_child(vehicle)
		await process_frame
		var authored: float = _tyre_bottom(vehicle)
		var seat: float = _driver_to_body(vehicle)
		_check(absf(authored) < TOLERANCE, "%s authored tyre bottom %.4f" % [id, authored])
		vehicle.set_road_contact_drop(DROP)
		vehicle.set_road_contact_drop(DROP)
		_check(absf(_tyre_bottom(vehicle) + DROP) < TOLERANCE, "%s dropped tyre bottom %.4f" % [id, _tyre_bottom(vehicle)])
		_check(absf(_driver_to_body(vehicle) - seat) < TOLERANCE, "%s driver stays seated" % id)
		_check(vehicle.contact_corners.size() == 4, "%s has four contact corners" % id)
		for corner: Vector3 in vehicle.contact_corners:
			_check(is_zero_approx(corner.y) and absf(corner.x) > 0.3 and absf(corner.z) > 0.3,
				"%s contact corner %s" % [id, corner])
		vehicle.set_road_contact_drop(-0.05)
		_check(absf(_tyre_bottom(vehicle) - 0.05) < TOLERANCE, "%s lifted tyre bottom %.4f" % [id, _tyre_bottom(vehicle)])
		_check(absf(_driver_to_body(vehicle) - seat) < TOLERANCE, "%s driver stays seated when lifted" % id)
		vehicle.set_road_contact_drop(DROP)
		vehicle.configure_variant(id)
		await process_frame
		_check(absf(_tyre_bottom(vehicle) + DROP) < TOLERANCE, "%s rebuild keeps drop %.4f" % [id, _tyre_bottom(vehicle)])
		vehicle.set_road_contact_drop(0.0)
		_check(absf(_tyre_bottom(vehicle)) < TOLERANCE, "%s drop 0 restores %.4f" % [id, _tyre_bottom(vehicle)])
		vehicle.free()
		checked += 1
	if failures.is_empty() and checked == FLEET.ids().size():
		print("[RoadContactDrop] PASS karts=%d drop=%.3f" % [checked, DROP])
		quit(0)
	else:
		print("[RoadContactDrop] FAIL ", failures.slice(0, 8))
		quit(1)
