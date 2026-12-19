extends SceneTree
const DROP = preload("res://scripts/tests/helpers/kart_scene_teardown.gd")
const BOARD := "res://scenes/games/kart_island.tscn"
const DT := 1.0/60.0
var errors: Array[String] = []
var checks := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, detail: String) -> void:
	checks += 1
	if not ok:
		errors.append(detail)
		push_error(detail)


func run() -> void:
	root.size = Vector2i(1280,720)
	var game = load(BOARD).instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	await process_frame
	game.lightweight = true
	for course in game.CATALOG.TRACKS:
		var id: String = course.id
		game._start_selected_race({"mode":"training","explore":true,"track":id,"driver":"fox","kart":"comet"})
		await process_frame
		var route = game.outing
		check(is_instance_valid(route),id+" training scene")
		if not is_instance_valid(route):
			continue
		var d: float = route.start - 4.0
		game.lane = route.centre(d)
		game.distance = d
		game.previous_road_distance = d
		game.player.transform = game.world.reset_transform(d,game.lane)
		game.player_heading = game._heading(d)
		game.physical_velocity = -game.player.basis.z*16
		game.speed = 16
		game.countdown = 0
		game.preview_left = 0
		game.racing = true
		game.auto_gas = true
		game.gas_held = true
		var visited := {}
		for frame in 1100:
			var ahead: float = game.previous_road_distance + 9
			var offset: Vector3 = game.world.position_at(ahead,route.centre(ahead)) - game.player.position
			game.steering = clampf(-angle_difference(game.player_heading,atan2(-offset.x,-offset.z))*2.4,-1,1)
			game._physics_process(DT)
			if route.entered:
				visited[route.station] = true
			if game.previous_road_distance > route.start+route.SPAN+1:
				break
		print("Outing ",id," ",route.start," ",route.arc[-1]," ",visited," ",game.reset_count," exit ",game.previous_road_distance)
		check(visited.size()==3 and not route.entered and game.reset_count==0,id+" continuous outing")
		if id == "tiefenrausch":
			game.elapsed = 70
			game._finish(false)
			check(game.result_payload.stars==0 and not game.result_payload.has("trackPass"),"Keine Erkundungsprämie")
	for i in 6:
		await process_frame
	check(await DROP.release_scene(self,game,"[Outing]"),"Freigabe")
	print("OUTING_%s checks=%d failures=%d" % ["PASS" if errors.is_empty() else "FAIL", checks, errors.size()])
	quit(0 if errors.is_empty() else 1)
