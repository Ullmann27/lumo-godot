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
	menu.contest_tab.pressed.emit()
	menu.find_child("SoccerModes",true,false).pressed.emit()
	check(menu.find_child("soccer",true,false).is_visible_in_tree() and not menu._live_start.visible,"Spielart ohne fremden Startknopf")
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
		if rule == "blitz":
			ball.state.saves = 7
			ball.state.v = Vector3.BACK*16
			ball._strike(game,0,Vector3.FORWARD,Vector3.ZERO,false)
			check(ball.state.saves == 8 and ball.state.side == -1, "Parade öffnet die andere Hälfte")
			check(ball.state.v.length() <= 26.001 and ball.depth*2 / ball.state.v.length() >= 1.5, "Flugzeit bei Höchsttempo")
			ball.tick(game,DT)
			check(ball.state.side == -1,"Offene Hälfte bleibt stabil")
			ball.state.side = 1
		if rule == "assist":
			ball.state.v = Vector3.BACK*10
			ball.state.last = 1
			ball.state.touch = 0.0
			ball._strike(game,0,Vector3.FORWARD,Vector3.ZERO,false)
			check(ball.state.bonus == 0,"Vorlage erkannt")
			ball.state.clock += 0.3
			ball._strike(game,0,Vector3.FORWARD,Vector3.ZERO,true)
			check(ball.state.bonus == -1 and ball.state.v.length() > 32,"Abschlussbonus")
			ball.state.clock += 0.3
			ball._strike(game,0,Vector3.FORWARD,Vector3.ZERO,true)
			check(ball.state.bonus == -1 and ball.state.v.length() <= 32.001,"Kein doppelter Bonus")
		ball.state.clock = 119.995
		ball.state.p = Vector3(3,ball.R,-ball.depth-ball.R+0.2)
		ball.state.v = Vector3(0,0,-23)
		ball.tick(game,DT)
		check(ball.state.limit==150 and ball.state.score[0]==0, "Verlängerung ohne verspätetes Tor")
		ball.tick(game,DT)
		check(ball.state.over and ball.state.score[0]==1, "Entscheidung durch ein Tor")
		if rule == "blitz":
			check(ball.state.saves == 0,"Nach Tor wieder Stufe eins")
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
