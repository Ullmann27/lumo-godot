extends SceneTree
## Unabhängige Abnahme (Bot 4, LUMO-Anruf-Auftrag 8.12.2026): 30 Wechsel
## Rennen → Ergebnis → Menü mit dem echten kart_island und dem neuen Hauptmenü.
## Nach JEDER Rückkehr: Kart sichtbar, Auswahl unverändert, LUMOs Hände/Finger
## am Lenkrad, Menüton läuft und Motoren schweigen, alle Menüziele vorhanden,
## sichtbar, im sicheren Bereich und mindestens 48 dp; reihum wird ein Ziel
## per echtem Touch geöffnet und wieder geschlossen.
## Auswahl wird EINMAL gesetzt und danach nie mehr vom Test überschrieben.
## Standard: beschleunigt (Ziel wird ausgelöst). --drive-races fährt echt.
const REFERENCE_DRIVER = preload("res://scripts/tests/kart_reference_input_driver.gd")
const MARK := "[KartReturn30]"
const TRIPS := 30
const STEP := 1.0 / 60.0
const MAX_RACE_STEPS := 24000
const WINDOWS := [Vector2i(1812, 2176), Vector2i(2176, 1812), Vector2i(1600, 2560), Vector2i(2560, 1600)]
## Sichtbare Leiste laut kart_neon_layout.NARROW_NAV; Home, Turniere und Event
## sind dort absichtlich ausgeblendet, weil sie als große Kacheln
## (Turnier, Wochenrennen) bzw. als aktuelle Seite schon da sind.
const NAV := ["Dock_race", "Open_garage", "Open_world", "Dock_season", "Dock_rewards", "Landing_settings"]
const OPENED := ["Dock_race", "Open_garage", "Open_world", "Dock_rewards", "Landing_settings", "PlayFeaturedTrack", "RotateKartRight"]
var checks := 0
var failures := 0
var driven := false
var game
var per_trip: Array = []
var worst_hand_mm := 0.0
var finger_samples := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(value: bool, label: String) -> bool:
	checks += 1
	if not value:
		failures += 1
		printerr(MARK, " FAIL: ", label)
	return value


func _frames(count: int = 5) -> void:
	for i in range(count):
		await process_frame


func _touch(control: Control) -> void:
	var pos := control.get_global_rect().get_center() * Vector2(root.size) / root.get_visible_rect().size
	for down in [true, false]:
		var tap := InputEventScreenTouch.new()
		tap.index = 0
		tap.pressed = down
		tap.position = pos
		Input.parse_input_event(tap)
		Input.flush_buffered_events()
		await process_frame
	await _frames()


func _snapshot() -> Dictionary:
	var s: Dictionary = game.garage.setup
	return {"driver": str(s.driver), "kart": str(s.kart), "track": str(s.track),
		"mode": str(s.mode), "difficulty": str(s.difficulty)}


func _run() -> void:
	driven = "--drive-races" in OS.get_cmdline_user_args()
	var host = root.get_node("HostBridge")
	host._options["displayDensity"] = 2.25
	host._options["soundEnabled"] = true
	host._options["childKey"] = "kart_return30_%s" % OS.get_process_id()
	root.size = WINDOWS[0]
	game = load("res://scenes/games/kart_island.tscn").instantiate()
	root.add_child(game)
	game.lightweight = true
	game.set_physics_process(false)
	await _frames(8)
	# Einmalige Auswahl wie ein Kind: LUMO, Gecko Velo, Zauberwald, Rennen.
	game.garage.setup.driver = "fox"
	game.garage.setup.kart = "gecko_velo"
	game.garage.setup.track = "zauberwald"
	game.garage.setup.mode = "race"
	game.garage.setup.difficulty = "gemuetlich"
	game._show_reference_landing(true)
	await _frames(8)
	var chosen := _snapshot()
	print(MARK, " Auswahl ", JSON.stringify(chosen))
	_check(game.garage.preview_kart.kart_style == "gecko_velo", "Vorschau zeigt gewähltes Kart vor dem ersten Rennen")
	var returns := 0
	for trip in range(TRIPS):
		root.size = WINDOWS[trip % WINDOWS.size()]
		await _frames(3)
		var start: Button = game.reference_landing.find_child("Mode_race", true, false)
		if not _check(start != null and start.is_visible_in_tree(), "Trip %d Startknopf da" % trip):
			break
		await _touch(start)
		await _frames(6)
		if not _check(is_instance_valid(game.world) and is_instance_valid(game.player)
				and game.track_id == chosen.track and game.mode == chosen.mode, "Trip %d echtes Rennen auf %s" % [trip, chosen.track]):
			break
		_check(str(game.player.kart_style) == chosen.kart, "Trip %d fährt gewähltes Kart" % trip)
		if driven:
			if not await _drive(trip):
				break
		else:
			game._end_preview()
			game.countdown = 0
			game.racing = true
			game.elapsed = 75.0
			game._finish(false)
		await _frames(3)
		var back: Node = game.modal_column.find_child("ResultSecondary", true, false)
		if not _check(is_instance_valid(back), "Trip %d Ergebnis mit Streckenwahl" % trip):
			break
		var old_race: WeakRef = weakref(game.race_root)
		back.pressed.emit()
		await _frames(5)
		_check(old_race.get_ref() == null, "Trip %d altes Rennen freigegeben" % trip)
		if not _check(is_instance_valid(game.garage), "Trip %d Garage da" % trip):
			break
		game.garage.back_button.pressed.emit()
		await _frames(8)
		var row: Dictionary = await _after_return(trip, chosen)
		# Ein Skriptfehler bricht die Coroutine ab und liefert kein Ergebnis:
		# das darf nicht still als bestanden durchgehen.
		_check(row.has("geoeffnet"), "Trip %d alle Prüfungen nach der Rückkehr gelaufen" % trip)
		per_trip.append(row)
		returns += 1
		print(MARK, " ", JSON.stringify(row))
	_check(returns == TRIPS, "30 vollständige Rückkehrten (%d)" % returns)
	game.queue_free()
	await _frames(4)
	print(MARK, " ", JSON.stringify({"checks": checks, "failures": failures, "returns": returns,
		"driven": driven, "display": DisplayServer.get_name(), "worst_hand_mm": snappedf(worst_hand_mm, 0.001),
		"finger_samples": finger_samples}))
	quit(1 if failures else 0)


func _after_return(trip: int, chosen: Dictionary) -> Dictionary:
	var garage: Control = game.garage
	var hub: Control = game.reference_landing
	var row := {"trip": trip, "window": "%dx%d" % [root.size.x, root.size.y]}
	_check(is_instance_valid(hub) and hub.is_visible_in_tree() and game.menu_active, "Trip %d Hauptmenü aktiv" % trip)
	# 1 Kart sichtbar
	var problem: String = garage.preview_problem()
	row.kart = problem if not problem.is_empty() else "sichtbar"
	_check(problem.is_empty(), "Trip %d Kart sichtbar: %s" % [trip, problem])
	# 2 Auswahl unverändert
	var now := _snapshot()
	row.auswahl = now == chosen
	_check(now == chosen, "Trip %d Auswahl unverändert %s" % [trip, JSON.stringify(now)])
	_check(is_instance_valid(garage.preview_kart) and garage.preview_kart.kart_style == chosen.kart, "Trip %d Vorschau-Kart = Auswahl" % trip)
	_check(hub.selected_track == chosen.track and hub.current_mode == chosen.mode, "Trip %d Menü zeigt Strecke/Modus" % trip)
	# 3 Hände und Finger am Lenkrad (unabhängig nachgemessen, nicht Adapterwert)
	row.hand_mm = await _grip(trip)
	# 4 Menüton und Motoren
	var audio = game.kart_audio
	var music_on := false
	for player in audio._music:
		if player.playing and not player.stream_paused and player.stream != null:
			music_on = true
	# Rivalenstimmen behalten nach dem Freigeben der Rennwelt ihre (freigegebenen)
	# Körper bis zur nächsten configure_motors(); die Produktion prüft das mit
	# is_instance_valid, der Test ebenso.
	var motors_on: bool = is_instance_valid(audio.player_motor.body) and audio.player_motor.body.playing
	var stale := 0
	for voice in audio.rival_motors:
		if is_instance_valid(voice.body):
			motors_on = motors_on or voice.body.playing
		else:
			stale += 1
	row.rivalenstimmen_freigegeben = stale
	row.menuton = str(audio._current)
	row.motoren_aus = not motors_on
	_check(audio._current == "garage" and music_on, "Trip %d Menümusik läuft (%s)" % [trip, audio._current])
	_check(not motors_on, "Trip %d keine Rennmotoren im Menü" % trip)
	# 5 Menüziele
	var window: Rect2 = game.safe_ui.get_global_rect().grow(1)
	var scale: float = hub._layout_scale
	var missing: Array = []
	for name in NAV:
		var tile: Control = hub._navigation.get_node_or_null(name)
		if tile == null or not tile.is_visible_in_tree() or not window.encloses(tile.get_global_rect()) \
				or tile.size.x / scale < 47.8 or tile.size.y / scale < 47.8:
			missing.append(name)
	for name in ["Mode_race", "PlayFeaturedTrack", "RotateKartLeft", "RotateKartRight"]:
		var c: Control = hub.find_child(name, true, false)
		if c == null or not c.is_visible_in_tree() or not window.encloses(c.get_global_rect()):
			missing.append(name)
	for key in ["cup", "parcours", "event"]:
		var t: Control = hub._mode_tiles[key]
		if not t.is_visible_in_tree() or not window.encloses(t.get_global_rect()):
			missing.append("tile_" + key)
	row.menuziele_fehlen = missing
	_check(missing.is_empty(), "Trip %d Menüziele: %s" % [trip, missing])
	row.geoeffnet = await _open_target(trip, OPENED[trip % OPENED.size()], chosen)
	return row


func _grip(trip: int) -> float:
	var kart: Node3D = game.garage.preview_kart
	var adapter = kart.get("lumo_animation")
	if not _check(is_instance_valid(adapter), "Trip %d LUMO sitzt im Kart" % trip):
		return -1.0
	var skeleton: Skeleton3D = adapter.actor.skeleton
	var wheel: Node3D = kart.get("steering_wheel")
	var anchors: Array = kart.get("wheel_rest_grips")
	var fingers: Array[int] = []
	for n in range(skeleton.get_bone_count()):
		if skeleton.get_bone_name(n).begins_with("Finger_"):
			fingers.append(n)
	_check(fingers.size() == 32, "Trip %d alle 32 Fingergelenke" % trip)
	var worst := 0.0
	var curled_bad := 0
	for sample in range(90):
		adapter.advance_tick(STEP)
		await process_frame
		if sample < 30:
			continue
		var both: bool = not adapter.victory or adapter.celebration_clip == "agree_nod"
		for i in range(2 if both else 1):
			var hand: Vector3 = skeleton.to_global(skeleton.get_bone_global_pose(skeleton.find_bone("Hand." + ("L" if i == 0 else "R"))).origin)
			worst = maxf(worst, hand.distance_to(wheel.to_global(anchors[i])))
		if not adapter.victory:
			finger_samples += 1
			for n in fingers:
				if adapter._wheel_finger_rotations.has(n) and \
						(adapter._wheel_finger_rotations[n] as Quaternion).angle_to(skeleton.get_bone_pose_rotation(n)) > 0.01:
					curled_bad += 1
	worst_hand_mm = maxf(worst_hand_mm, worst * 1000.0)
	_check(worst < 0.006, "Trip %d Hände am Lenkrad (%.2f mm)" % [trip, worst * 1000.0])
	_check(curled_bad == 0, "Trip %d Finger im Griff (%d Abweichungen)" % [trip, curled_bad])
	return snappedf(worst * 1000.0, 0.001)


func _open_target(trip: int, name: String, chosen: Dictionary) -> String:
	var hub: Control = game.reference_landing
	var c: Control = hub._navigation.get_node_or_null(name)
	if c == null:
		c = hub.find_child(name, true, false)
	if not _check(c != null, "Trip %d Ziel %s vorhanden" % [trip, name]):
		return name + ":fehlt"
	await _touch(c)
	var ok := false
	match name:
		"Dock_race":
			ok = hub._overlay.visible and hub._race_kinds.visible
			await _touch(hub._overlay.find_child("CloseOverlay", true, false))
			ok = ok and not hub._overlay.visible
		"Dock_rewards":
			ok = hub._overlay.visible
			await _touch(hub._overlay.find_child("CloseOverlay", true, false))
			ok = ok and not hub._overlay.visible
		"Open_garage":
			ok = game.garage.step == 2
			game._show_reference_landing(true)
		"Open_world", "PlayFeaturedTrack":
			ok = game.garage.step == 3
			game._show_reference_landing(true)
		"Landing_settings":
			ok = game.menu_settings_open and game.modal.visible
			game._close_menu_settings()
			ok = ok and not game.menu_settings_open
		"RotateKartRight":
			ok = hub.is_visible_in_tree() and not hub._overlay.visible
	await _frames(6)
	_check(ok, "Trip %d Ziel %s öffnet und schließt" % [trip, name])
	_check(_snapshot() == chosen, "Trip %d Auswahl nach %s unverändert" % [trip, name])
	_check(game.garage.preview_problem().is_empty(), "Trip %d Kart nach %s sichtbar" % [trip, name])
	return name + (":ok" if ok else ":FEHLER")


func _drive(trip: int) -> bool:
	var driver := REFERENCE_DRIVER.new(game)
	game.player.set_process(false)
	for rival in game.opponents:
		rival.set_process(false)
	var steps := 0
	while steps < MAX_RACE_STEPS and not game.finished:
		if game.racing:
			driver.drive()
		game._physics_process(STEP)
		game.player._process(STEP)
		for rival in game.opponents:
			rival._process(STEP)
		steps += 1
		if steps % 240 == 0:
			await process_frame
	var complete: bool = game.finished and game.completed_race and game.lap_times.size() == game.TOTAL_LAPS
	_check(complete, "Trip %d zwei Runden gefahren (steps=%d)" % [trip, steps])
	for i in range(600):
		if game.finish_cine_left <= 0.0:
			break
		game._physics_process(STEP)
	return complete
