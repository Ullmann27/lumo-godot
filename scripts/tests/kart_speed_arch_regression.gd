extends SceneTree

func _initialize() -> void:
	var gate := preload("res://scripts/games/kart_speed_arch.gd").build()
	var ok := gate.multimesh.instance_count == 36 and gate.get_child_count() == 0
	for i in range(gate.multimesh.instance_count):
		var pose := preload("res://scripts/games/kart_speed_arch.gd").segment_pose(floori(i / 12.0), -1.0 if i % 12 < 6 else 1.0, i % 6)
		if DisplayServer.get_name() != "headless":
			ok = ok and gate.multimesh.get_instance_transform(i).is_equal_approx(pose)
		ok = ok and pose.is_finite() and absf(pose.origin.x) > 1.2 and pose.origin.y > 0.6
	gate.free()
	quit(0 if ok else 1)
