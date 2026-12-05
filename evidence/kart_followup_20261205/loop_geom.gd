extends SceneTree
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	var game = load("res://scenes/games/kart_island.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	game.lightweight = true
	await process_frame
	game._start_selected_race({"mode": "race", "driver": "fox", "kart": "comet", "track": "sonnenhafen", "difficulty": "pro"})
	game._end_preview()
	await process_frame
	var w = game.world
	var L = w.STUNT.LOOP
	var d: Dictionary = w.loop_layout
	var ref_y: float = w.position_at(float(d.start)).y
	var lane_y: float = w.position_at(float(d.start), float(d.lane)).y
	var top := -INF
	var top_u := 0.0
	var ys := []
	for i in range(0, 2001):
		var u := float(i) / 2000.0
		var p: Vector3 = L.point(w, d, u)
		if p.y > top:
			top = p.y; top_u = u
	for u in [0.0, 0.25, 0.5, 0.75, 1.0]:
		ys.append("%.2f:%.3f" % [u, L.point(w, d, u).y])
	var ring_base: Vector3 = L.point(w, d, 0.25)
	print("[GEOM] ref_y(start,lane0)=%.3f y(start,lane)=%.3f ring_base_y(u=.25)=%.3f top_y=%.3f at u=%.4f | top-ref=%.3f top-ringbase=%.3f radius=%.2f | y@u %s" % [ref_y, lane_y, ring_base.y, top, top_u, top - ref_y, top - ring_base.y, L.radius_of(d), str(ys)])
	print("[GEOM] road y at ring start lane outer: %.3f ; road y at start lane0 %.3f ; at start+26 lane0 %.3f" % [w.position_at(float(d.start) + 26.0, 18.0).y, ref_y, w.position_at(float(d.start) + 26.0).y])
	quit(0)
