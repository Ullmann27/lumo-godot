extends SceneTree
## Original imported fox rig, actual selected vehicle, steady menu pose.
var failures := 0
var checks := 0

func _initialize() -> void:
	call_deferred("_run")

func _require(test: bool, label: String) -> void:
	checks += 1
	if not test:
		failures += 1
		printerr("[KartGrip] ", label)

func _run() -> void:
	root.size = Vector2i(1845, 1940)
	root.get_node("HostBridge")._options["displayDensity"] = 2.625
	var garage: Control = load("res://scripts/games/kart_spatial_menu.gd").new()
	root.add_child(garage)
	garage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	garage.set_landing_active(true)
	var kart: Node3D = garage.preview_kart
	kart.set_process(false)
	var adapter: Node3D = kart.lumo_animation
	if not is_instance_valid(adapter):
		_require(false, "Original rig is required")
		quit(1)
		return
	var skeleton: Skeleton3D = adapter.actor.skeleton
	var local_rotations: Dictionary = {}
	var fingers: Array[int] = []
	for n in range(skeleton.get_bone_count()):
		if skeleton.get_bone_name(n).begins_with("Finger_"):
			fingers.append(n)
	_require(fingers.size() == 32, "All 32 original finger joints are sampled")
	adapter.clear_celebration()
	for sample in range(60):
		adapter.advance_tick(1.0 / 60.0)
	for n in fingers:
		local_rotations[n] = skeleton.get_bone_pose_rotation(n)
	var worst_angular := 0.0
	var worst_contact := 0.0
	for sample in range(360):
		adapter.advance_tick(1.0 / 60.0)
		worst_contact = maxf(worst_contact, adapter.maximum_contact_error)
		for n in fingers:
			var current := skeleton.get_bone_pose_rotation(n)
			worst_angular = maxf(worst_angular, (local_rotations[n] as Quaternion).angle_to(current))
	_require(worst_angular < 0.002, "Finger grip orientation drifts after settling")
	_require(worst_contact < 0.006, "Wheel contacts stay within 6 mm")
	print("[KartGrip] checks=", checks, " max_finger_deg=", rad_to_deg(worst_angular),
		" max_contact_mm=", 1000.0 * worst_contact, " failures=", failures)
	garage.queue_free()
	await process_frame
	quit(1 if failures else 0)
