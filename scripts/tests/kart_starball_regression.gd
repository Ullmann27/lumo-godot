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
	game._show_reference_landing()
	await process_frame
	var menu = game.reference_landing
	menu._open_overlay("race")
	menu.find_child("soccer", true, false).pressed.emit()
	await process_frame
	var ball = game.ball
	check(game.opponents.size()==3 and game.combat==null and game.gems.is_empty(), "2 gegen 2")
	var z: float = ball.depth+ball.R
	check(ball.crossing(Vector3(0,2,z-3),Vector3(0,2,z-0.1))==-1,"Nur teilweise")
	check(ball.crossing(Vector3(0,2,z-1),Vector3(0,2,z+0.5))==1,"Voll über Linie")
	check(ball.crossing(Vector3(0,2,z),Vector3(0,2,z-1))==-1,"Rückprall")
	check(ball.crossing(Vector3(0,4,z-1),Vector3(0,4,z+1))==-1,"Latte")
	check(ball.crossing(Vector3(0,2,z-1),Vector3(12,2,z+1))==-1,"Schräg am Pfosten")
	game.countdown = 0.0
	game.racing = true
	game._use_item()
	check(ball.state.v.is_zero_approx(),"Keine Fernwirkung")
	ball.state.p = game.player.position + Vector3(0,1.3,-2)
	game.item_button.pressed.emit()
	check(ball.state.v.z < -10,"Stoß am Ball")
	game._save_session()
	ball.state.v = Vector3.ZERO
	check(game._restore_session() and ball.state.v.z < -10,"Ball wiederhergestellt")
	game.paused = true
	var save: Dictionary = ball.state.duplicate(true)
	game._physics_process(DT)
	check(ball.state == save,"Pause")
	game.paused = false
	for i in 9100:
		game._physics_process(DT)
		if game.finished:
			break
	check(game.finished and game.result_payload.get("arenaRule") == "soccer", "Partie abgeschlossen")
	print("Sternenball ",ball.score_text()," @ ", game.elapsed)
	for rule in ["assist","blitz","ball_module"]:
		game._start_selected_race({"mode":"arena","arena_rule":rule,"track":"sonnenhafen","driver":"fox","kart":"comet"})
		await process_frame
		ball = game.ball
		ball.state.clock = 119.995
		ball.state.p = Vector3(3,ball.R,-ball.depth-ball.R+0.2)
		ball.state.v = Vector3(0,0,-23)
		ball.tick(game,DT)
		check(ball.state.limit==150 and ball.state.score[0]==0, "Verlängerung ohne verspätetes Tor")
		ball.tick(game,DT)
		check(ball.state.over and ball.state.score[0]==1, "Entscheidung durch ein Tor")
		ball.state.over = false
		ball.state.score = [2,2]
		ball.state.limit = 120
		ball.state.clock = 50
		ball.state.p = Vector3(3,ball.R,ball.depth+ball.R-0.05)
		ball.state.v = Vector3(0,0,20)
		ball.tick(game,DT)
		check(ball.state.over and ball.state.score[1]==3, "Drei Tore")
	for frame in 6:
		await process_frame
	check(await DROP.release_scene(self,game,"[Ball]"),"Freigabe")
	print("BALL_%s checks=%d failures=%d" % ["PASS" if errors.is_empty() else "FAIL", checks, errors.size()])
	quit(0 if errors.is_empty() else 1)
