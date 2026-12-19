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


const COMBAT = preload("res://scripts/games/kart_combat.gd")


func run() -> void:
	var rules := COMBAT.new(6, true)
	for loadout in COMBAT.PRESETS:
		check(COMBAT.cost(loadout) == 4, "Vier Energiepunkte")
	check(COMBAT.cost(["arc","pulse","jet"]) < 0, "Überlast")
	check(COMBAT.cost(["jet","wing","arc"]) < 0, "Falsche Plätze")
	check(rules.hit(0,0,1,1,0,0) == "module", "Modul vor Herz")
	check(rules.hit(0,0,1,1,0) == "blocked", "Salve nur einmal")
	check(rules.hit(0,0,1,2,0) == "heart", "Kontakt")
	check(rules.hit(1,0,1,3,1) == "blocked", "Schutz")
	check(rules.hit(1.5,0,1,4,1) == "heart", "Zweiter Kontakt")
	check(rules.heal(2,1,1) and not rules.heal(18,1,1), "Eine Zelle pro Einsatz")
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
	menu.find_child("WorkshopModes",true,false).pressed.emit()
	check(menu.find_child("Kit2",true,false).is_visible_in_tree() and not menu._live_start.visible,"Spielart ohne fremden Startknopf")
	menu.find_child("Kit2", true, false).pressed.emit()
	menu.find_child("Workshop", true, false).pressed.emit()
	await process_frame
	game.countdown = 0.0
	game.racing = true
	check(game.arena_time_limit()==120 and game.combat.states[0].parts[2]=="drone","Start Tüftler")
	for i in 3:
		game.elapsed = i*1.6
		game.battle._hit(game,0,1)
		game.battle._hit(game,0,1)
		check(game.arena_scores==int(i==2), "Nur Abschuss zählt")
	game._save_session()
	game.combat = COMBAT.new(6,true)
	check(game._restore_session() and game.combat.down(1), "Einsatz wiederhergestellt")
	game.elapsed += 1.55
	game.battle.tick(game,DT)
	check(game.combat.states[1].hearts==3 and game.opponents[0].visible,"Rückkehr")
	check(game.combat.hit(9,0,1,112,3)=="blocked","Altes Geschoss")
	for frame in 7100:
		if frame % 80 == 0:
			game._use_item()
		game._physics_process(DT)
		if game.finished:
			break
	check(game.finished and game.result_payload.get("arenaRule") == "workshop", "Duellende")
	check(game.elapsed == 120.0,"Exaktes Spielende")
	print("Workshop scores ",game.arena_scores,game.opponent_scores)
	game._start_selected_race({"mode":"race","race_rule":"hearts","track":"tiefenrausch","driver":"fox","kart":"comet"})
	game.countdown = 0
	game.racing = true
	var event := {"type":"hit","target":-1,"source":0,"pair":2,"item":"star_rocket","spin":1.0}
	game._apply_item_event(event)
	check(game.combat.states[0].hearts == 3, "Startschutz")
	game.elapsed = 9
	for d in range(10, 1600, 10):
		if game.rocket_fairness.danger_at(game.world,d).is_empty():
			game.distance = d
			break
	print("Rule probe ",game.distance," ",game.rocket_fairness.hit_allowed(game,-1)," ",game.player_grace_time)
	game._apply_item_event(event)
	check(game.combat.states[0].hearts == 2 and game.player_spin_time == 0, "Herz statt Dreher")
	game._save_session()
	game.combat = COMBAT.new(6,false)
	game.rules_regulator = null
	check(game._restore_session() and game.rules_regulator != null and game.combat.states[0].hearts == 2, "Gates und Herzen")
	game.elapsed = 20
	event.pair = 3
	game._apply_item_event(event)
	check(game.combat.states[0].hearts == 2,"12 Sekunden Schutz")
	for i in 2:
		game.elapsed = 22 + i*13
		event.pair = 4+i
		game._apply_item_event(event)
	check(game.combat.down(0) and game._gameplay_speed_factor() == 0.45,"Notfahrt")
	game.elapsed += 1.25
	game._tick_hearts()
	check(game.combat.states[0].hearts == 3 and game.shield_time >= 4,"Erholung")
	for i in 6:
		await process_frame
	check(await DROP.release_scene(self, game, "[Contest]"), "Freigabe")
	print("CONTEST_%s checks=%d failures=%d" % ["PASS" if errors.is_empty() else "FAIL", checks, errors.size()])
	quit(0 if errors.is_empty() else 1)
