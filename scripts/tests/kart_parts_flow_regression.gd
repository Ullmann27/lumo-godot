extends SceneTree
## Weg A (Auftrag 18.11.): Garage → Kart wählen → Radaufsatz ansehen → montieren →
## Auspuffblende wechseln (einmal verwerfen, einmal montieren) → Rennen starten (Teile am
## Rennfahrzeug) → zurück ins Menü → Spielstand neu laden (Teile wieder da). Dazu: Karten
## zeigen höchstens zwei beschriftete Werte, „Werte“ zeigt alle fünf, „Teile wechseln“ ist
## bei 0 Sternen erreichbar und ≥ 48 dp groß, alte Spielstände ohne Teile laden als Serie.
## Leistungsteile (19.11.): Sprintmotor antippen → Prüfstand zeigt gemessenes vorher → nachher
## → montieren → Fahrfaktoren ändern sich messbar; gesperrter Langstreckenmotor nennt die
## fehlenden Sterne und lässt sich mit verdienten Sternen freischalten; Reifen, Flügel, Turbo,
## Fahrwerk sitzen sichtbar am Kart und im Rennen; das Rennen fährt mit genau diesen Faktoren.
## Kopflos: godot --headless --path . --script res://scripts/tests/kart_parts_flow_regression.gd

const TUNING = preload("res://scripts/games/kart_tuning.gd")
const TEARDOWN = preload("res://scripts/tests/helpers/kart_scene_teardown.gd")
const FLEET = preload("res://scripts/games/kart_fleet.gd")
const CHILD := "parts_flow_child"
var failures: Array[String] = []
var checks := 0
var game
var _dp := 1.0


func _initialize() -> void:
	call_deferred("_run")


func _check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures.append(label)
		print("[KartPartsFlow] FAIL: ", label)


func _frames(count: int = 4) -> void:
	for _i in range(count):
		await process_frame


func _vehicle(kart):
	return kart.get("production_vehicle") if is_instance_valid(kart) else null


func _count_parts(vehicle, prefix: String) -> int:
	if vehicle == null:
		return 0
	return vehicle.find_children("Part_" + prefix + "*", "Node3D", true, false).size()


func _count_mounts(vehicle, node_name: String) -> int:
	if vehicle == null:
		return 0
	return vehicle.find_children("Mount_" + node_name + "*", "Node3D", true, false).size()


func _check_preview_fit(garage, bay) -> void:
	var stage: Rect2 = garage._visible_stage_region()
	var viewport := Vector2(garage.preview_viewport.size)
	var pixels := Rect2(stage.position * viewport, stage.size * viewport).grow(1.0)
	var full: Rect2 = garage.preview_container.get_global_rect()
	var visible := Rect2(full.position + stage.position * full.size, stage.size * full.size)
	_check(not visible.intersects(bay.panel.get_global_rect()), "Kartbühne bleibt neben dem Teileschubfach")
	var enclosed := true
	var vehicle = _vehicle(garage.preview_kart)
	_check(is_instance_valid(vehicle), "Vorschau besitzt ein echtes Kartmodell")
	if not is_instance_valid(vehicle):
		return
	for mesh in vehicle.find_children("*", "MeshInstance3D", true, false):
		if not mesh.is_visible_in_tree():
			continue
		for i in 8:
			var point: Vector3 = mesh.to_global(mesh.get_aabb().get_endpoint(i))
			enclosed = enclosed and pixels.has_point(garage.preview_camera.unproject_position(point))
	_check(enclosed, "Alle sichtbaren Kartteile liegen vollständig in der freien Bühne")


func _performance_parts(garage, bay) -> void:
	var workshop = garage.workshop
	var base_factors: Dictionary = workshop.multipliers("comet")
	bay._on_open()
	bay._on_slot("engine")
	await _frames(2)
	_check(bay.slot_tabs.size() == TUNING.PART_SLOTS.size(), "Alle Steckplätze direkt in der Teileleiste")
	_check(bay.slot_tabs["engine"].button_pressed, "Motor-Tab ist markiert")
	_check(bay.slot_tabs["engine"].custom_minimum_size.y >= 48.0 * _dp - 0.5, "Direkter Tab hat mindestens 48 dp")
	bay.slot_tabs["tires"].pressed.emit()
	_check(bay.slot == "tires" and bay.slot_tabs["tires"].button_pressed, "Reifen direkt anwählbar")
	bay.slot_tabs["engine"].pressed.emit()
	_check(bay.slot == "engine" and not bay.slot_tabs["tires"].button_pressed, "Kategorien bleiben synchron")
	_check(bay.tiles.size() >= 3 and bay.tiles.has("serie"), "Motor: Serie + Varianten")
	var pictures := 0
	for id in bay.tiles:
		var picture: TextureRect = bay.tiles[id].find_child("PartPicture", true, false)
		if picture != null and picture.texture != null:
			pictures += 1
	_check(pictures == bay.tiles.size(), "jedes Motor-Teil hat ein gerendertes Teilebild")
	bay._on_tile("sprint")
	await _frames(4)
	var vehicle = _vehicle(garage.preview_kart)
	_check(_count_mounts(vehicle, "Engine_Sprint") == 1, "Sprintmotor sofort am Kart (Vorschau)")
	var preview_tag := bay.tiles["sprint"].find_child("PartTag", true, false) as Label
	_check(preview_tag != null and preview_tag.text == "Vorschau", "Nicht montierter Motor ist als Vorschau gekennzeichnet")
	var values: Dictionary = bay.dyno_values
	_check(
		values.has("top_kmh") and values.has("sprint_s"), "Prüfstand zeigt Endtempo und Anfahren"
	)
	if values.has("sprint_s") and values.has("top_kmh"):
		_check(
			float(values.sprint_s[1]) < float(values.sprint_s[0]) - 0.05,
			"Prüfstand: Sprintmotor fährt messbar schneller an"
		)
		_check(
			float(values.top_kmh[1]) < float(values.top_kmh[0]) - 1.0,
			"Prüfstand: Sprintmotor hat messbar weniger Endtempo (Abwägung)"
		)
	_check(
		"→" in bay.dyno_title.text and not bay.dyno_text.text.is_empty(),
		"Prüfstand nennt vorher → nachher und einen Satz"
	)
	_check_preview_fit(garage, bay)
	_check(bay.category.item_count == TUNING.PART_SLOTS.size(), "Jeder Steckplatz ist im Kategorienmenü erreichbar")
	var rect: Rect2 = bay.category.get_global_rect()
	_check(rect.size.y >= 48.0 * _dp - 0.5 and bay.panel.get_global_rect().encloses(rect),
		"Kategorienwahl ist sichtbar und mindestens 48 dp hoch")
	bay._on_mount()
	await _frames(4)
	var factors: Dictionary = workshop.multipliers("comet")
	_check(workshop.chosen("comet", "engine") == "sprint", "Sprintmotor gespeichert")
	_check(
		is_equal_approx(float(factors.accel), float(base_factors.accel) * 1.14),
		"Fahrfaktor Beschleunigung ändert sich messbar (×1,14)"
	)
	# Gesperrt: Langstreckenmotor kostet 10 Sterne, das Kind hat 0.
	bay._on_open()
	bay._on_slot("engine")
	bay._on_tile("dauer")
	await _frames(2)
	_check(
		bay.mount_button.disabled and bay.mount_button.text.begins_with("Noch"),
		"gesperrtes Teil nennt fehlende Sterne"
	)
	var tag: Label = bay.tiles["dauer"].find_child("PartTag", true, false)
	_check(tag != null and "★ 10" in tag.text, "Kachel zeigt den Sternpreis")
	workshop.report_lifetime(30)
	bay._refresh_dyno()
	_check(bay.mount_button.text.begins_with("Freischalten"), "mit Sternen: „Freischalten“")
	var before_stars: int = workshop.available()
	bay._on_mount()
	await _frames(2)
	_check(
		workshop.has_option("engine", "dauer") and workshop.available() == before_stars - 10,
		"Freischalten zieht genau 10 verdiente Sterne ab"
	)
	_check(
		bay.is_open() and bay.mount_button.text == "Montieren",
		"danach „Montieren“ (%s, %s)" % [bay.is_open(), bay.mount_button.text]
	)
	bay._on_mount()
	await _frames(4)
	_check(workshop.chosen("comet", "engine") == "dauer", "Langstreckenmotor montiert")
	var mounts: Dictionary = {
		"tires": ["haft", "Tire_Grip", 4],
		"wing": ["gross", "Wing_Big", 1],
		"booster": ["kurz", "Booster_Short", 2],
		"suspension": ["sprung", "Damper_Spring", 4],
		"steering": ["direkt", "Steer_Direct", 1],
		"brakes": ["sport", "Brake_SportDisc", 4],
		"gearbox": ["kurz", "Gear_Short", 1],
		"ballast": ["vorn", "Ballast_Front", 1],
	}
	for slot_id in mounts:
		bay._on_open()
		bay._on_slot(slot_id)
		bay._on_tile(str(mounts[slot_id][0]))
		await _frames(2)
		_check(bay.dyno_values.size() >= 2, "%s: Prüfstand zeigt Werte" % slot_id)
		bay._on_mount()
		await _frames(4)
		vehicle = _vehicle(garage.preview_kart)
		_check(
			_count_mounts(vehicle, str(mounts[slot_id][1])) == int(mounts[slot_id][2]),
			"%s sichtbar am Kart (%d×)" % [mounts[slot_id][1], mounts[slot_id][2]]
		)

	for variant in [["tires", "regen", "Tire_Rain", 4], ["wing", "tandem", "Wing_Tandem", 1]]:
		bay._on_open()
		bay._on_slot(variant[0])
		bay._on_tile(variant[1])
		await _frames(3)
		_check(_count_mounts(_vehicle(garage.preview_kart), variant[2]) == variant[3],
			"%s in der Garage montiert" % variant[2])
		bay._on_back()
		await _frames(3)

	# Retain both previews when changing slots; charge their combined price atomically.
	bay._on_open()
	bay._on_slot("tires")
	bay._on_tile("regen")
	bay._on_slot("wing")
	bay._on_tile("tandem")
	var dyno = preload("res://scripts/games/kart_dyno.gd")
	var measured: Dictionary = dyno.measure(workshop.multipliers_with("comet", {"tires":"regen", "wing":"tandem"}))
	for metric in bay.dyno_values:
		_check(is_equal_approx(measured[metric], bay.dyno_values[metric][1]), "Beide Vorschauen im Prüfstand: " + metric)
	_check(bay.mount_button.text.contains("20"), "Gesamtpreis beider Freischaltungen")
	workshop.report_lifetime(100)
	bay._refresh_dyno()
	var balance: int = workshop.available()
	bay._on_mount()
	_check(workshop.available() == balance - 20 and bay.is_open(), "Beide Teile gemeinsam freigeschaltet")
	bay._on_back()
	_check(workshop.chosen("comet","tires") == "haft" and workshop.chosen("comet","wing") == "gross", "Zurück behält vorher montierte Teile")


func _run() -> void:
	var path := TUNING.path_for(CHILD)
	DirAccess.remove_absolute(path)
	DirAccess.remove_absolute("user://kart_preferences.cfg")
	# Alter Spielstand ohne Teile-Einträge (Lack bleibt erhalten, Teile = Serie).
	var legacy := ConfigFile.new()
	legacy.set_value("meta", "version", 1)
	legacy.set_value("meta", "lifetime", 0)
	legacy.set_value("kart_comet", "rims", "chrom")
	legacy.save(path)
	var parts_asset := ResourceLoader.exists("res://assets/kart/production/parts/kart_parts.glb")
	_check(parts_asset, "Teile-Modell kart_parts.glb ist importiert")
	root.size = Vector2i(1080, 2340)
	game = load("res://scenes/games/kart_island.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	await _frames(8)
	var garage = game.garage
	_check(garage != null, "Garage vorhanden")
	if garage == null:
		_finish()
		return
	garage.workshop = TUNING.new(CHILD, 0)
	game.workshop = garage.workshop
	_check(
		garage.workshop.chosen("comet", "wheel_cover") == "serie",
		"alter Spielstand: Radaufsatz = Serie"
	)
	_check(garage.workshop.chosen("comet", "rims") == "chrom", "alter Spielstand: Felgen bleiben")
	garage.step = 2
	garage._select("kart", "comet")
	garage._refresh()
	garage._apply_responsive_layout()
	await _frames(6)
	var bay = garage.parts_bay
	_check(
		bay != null and bay.open_button.is_visible_in_tree(),
		"„Teile wechseln“ sichtbar bei 0 Sternen"
	)
	if bay == null:
		_finish()
		return
	var dp: float = garage._preview_dp_scale() if garage.has_method("_preview_dp_scale") else 1.0
	_dp = dp
	var button_rect: Rect2 = bay.open_button.get_global_rect()
	_check(
		button_rect.size.y >= 48.0 * dp - 0.5 and button_rect.size.x >= 48.0 * dp,
		"„Teile wechseln“ ≥ 48 dp"
	)
	_check(
		button_rect.end.y <= garage._selection_surface.get_global_rect().position.y + 1.0,
		"„Teile wechseln“ steht beim Kart über der Kartauswahl"
	)
	# Karten: höchstens zwei beschriftete Werte.
	var cards: Array = garage.find_children("*", "Button", true, false).filter(
		func(c): return c.get("bars") != null and c.get("item") is Dictionary
	)
	_check(not cards.is_empty(), "Kartkarten vorhanden")
	for card in cards:
		_check(
			card.bars.only_keys.size() <= 2 and card.bars.show_labels,
			"Karte %s: höchstens zwei beschriftete Werte" % str(card.item.get("id", ""))
		)
	bay._on_stats()
	_check(
		(
			bay.stats_panel.visible
			and bay.stats_bars._keys().size() == 5
			and bay.stats_bars.show_labels
		),
		"„Werte“ zeigt alle fünf beschrifteten Werte"
	)
	bay.stats_panel.hide()
	# Räder: Vorschau → montieren.
	bay._on_open()
	await _frames(2)
	_check(bay.is_open() and bay.panel.is_visible_in_tree(), "Konfigurator geöffnet")
	bay._on_slot("wheel_cover")
	_check(bay.tiles.size() >= 3 and bay.tiles.has("serie"), "Räder: Serie + zwei Formen")
	var pictures := 0
	for id in bay.tiles:
		var picture: TextureRect = bay.tiles[id].find_child("PartPicture", true, false)
		if picture != null and picture.texture != null:
			pictures += 1
	_check(pictures == bay.tiles.size(), "jedes Rad-Teil hat ein gerendertes Teilebild")
	_check(
		garage.get_global_rect().grow(1).encloses(bay.panel.get_global_rect()),
		"Konfigurator bleibt in der sicheren Anzeige"
	)
	_check_preview_fit(garage, bay)
	bay._on_tile("turbine")
	await _frames(30)
	var vehicle = _vehicle(garage.preview_kart)
	_check(
		vehicle != null and vehicle.mounted_parts.get("wheel_cover") == "turbine",
		"Turbinenrad sofort am Kart (Vorschau)"
	)
	_check(_count_parts(vehicle, "WheelCover_Turbine") == 4, "Turbinenrad an allen vier Rädern")
	_check_preview_fit(garage, bay)
	_check(
		garage.workshop.chosen("comet", "wheel_cover") == "serie",
		"Vorschau ist noch nicht gespeichert"
	)
	bay._on_tile("stern")
	await _frames(2)
	vehicle = _vehicle(garage.preview_kart)
	_check(
		(
			_count_parts(vehicle, "WheelCover_Star") == 4
			and _count_parts(vehicle, "WheelCover_Turbine") == 0
		),
		"Wechsel auf Sternrad ersetzt das Turbinenrad"
	)
	bay._on_tile("turbine")
	bay._on_mount()
	await _frames(6)
	_check(not bay.is_open(), "Montieren schließt den Konfigurator")
	_check(garage.workshop.chosen("comet", "wheel_cover") == "turbine", "Turbinenrad gespeichert")
	vehicle = _vehicle(garage.preview_kart)
	_check(
		_count_parts(vehicle, "WheelCover_Turbine") == 4,
		"Turbinenrad nach Neuaufbau der Garage noch am Kart"
	)
	# Auspuff: einmal verwerfen, dann montieren.
	bay._on_open()
	bay._on_slot("exhaust")
	_check(bay.tiles.size() >= 3, "Auspuff: Serie + zwei Formen")
	bay._on_tile("rakete")
	await _frames(2)
	vehicle = _vehicle(garage.preview_kart)
	_check(
		_count_parts(vehicle, "ExhaustTip_Rocket") == 2,
		"Raketendüse links und rechts in der Vorschau"
	)
	bay._on_back()
	await _frames(4)
	vehicle = _vehicle(garage.preview_kart)
	_check(
		(
			garage.workshop.chosen("comet", "exhaust") == "serie"
			and _count_parts(vehicle, "ExhaustTip_Rocket") == 0
		),
		"„Zurück“ verwirft die Vorschau"
	)
	_check(_count_parts(vehicle, "WheelCover_Turbine") == 4, "„Zurück“ lässt montierte Räder dran")
	bay._on_open()
	bay._on_slot("exhaust")
	bay._on_tile("doppel")
	bay._on_mount()
	await _frames(4)
	_check(garage.workshop.chosen("comet", "exhaust") == "doppel", "Doppelrohr gespeichert")
	await _performance_parts(garage, bay)
	var previous_stars: int = garage.stars
	garage.stars = 1000
	for kart_id in FLEET.ids():
		garage._select("kart", kart_id)
		await _frames(3)
		_check(garage.setup.kart == kart_id, "Freigeschaltete Karosserie gewählt: " + kart_id)
		bay._on_open()
		bay._on_slot("brakes")
		bay._on_tile("sport")
		await _frames(3)
		_check_preview_fit(garage, bay)
		bay._on_back()
	garage._select("kart", "comet")
	await _frames(3)
	garage.stars = previous_stars
	# Rennen starten: Teile am Rennfahrzeug.
	game.selected_kart = "comet"
	garage.start_requested.emit(garage.setup.duplicate(true))
	await _frames(12)
	var race_kart = _vehicle(game.player)
	_check(race_kart != null, "Rennfahrzeug ist das gebaute Kart")
	if race_kart != null:
		_check(
			(
				race_kart.mounted_parts.get("wheel_cover") == "turbine"
				and race_kart.mounted_parts.get("exhaust") == "doppel"
			),
			"Rennfahrzeug trägt Turbinenrad und Doppelrohr"
		)
		_check(
			(
				_count_parts(race_kart, "WheelCover_Turbine") == 4
				and _count_parts(race_kart, "ExhaustTip_Twin") == 2
			),
			"Teile sind am Rennfahrzeug sichtbar angebaut"
		)
		_check(
			(
				race_kart.mounted_parts.get("engine") == "dauer"
				and _count_mounts(race_kart, "Engine_Long") == 1
				and _count_mounts(race_kart, "Tire_Grip") == 4
				and _count_mounts(race_kart, "Wing_Big") == 1
				and _count_mounts(race_kart, "Booster_Short") == 2
				and _count_mounts(race_kart, "Damper_Spring") == 4
			),
			"Leistungsteile am Rennfahrzeug sichtbar"
		)
	game._refresh_kart_factors()
	var expected: Dictionary = game.workshop.multipliers("comet")
	_check(
		(
			is_equal_approx(float(game._factor("speed")), float(expected.speed))
			and is_equal_approx(float(game._factor("boost_power")), float(expected.boost_power))
			and is_equal_approx(float(game._factor("landing")), 0.35)
		),
		"Rennen fährt mit den Faktoren der montierten Teile"
	)
	# Directly exercise the real on-track physics after loading each equipped setup.
	var samples := {}
	for engine in ["serie", "sprint"]:
		game.workshop.choose("comet", "engine", engine)
		game._refresh_kart_factors()
		game.distance = 12.0
		game.previous_road_distance = 12.0
		game.player.transform = game.world.reset_transform(12.0)
		game.player_heading = game._heading(12.0)
		game.speed = 0.0
		game.physical_velocity = Vector3.ZERO
		game.auto_gas = true
		game.airborne = false
		game.boost_time = 0.0
		for tick in 18:
			game._drive_player(1.0 / 60, 0, 0)
		samples[engine] = game.speed
	_check(samples.sprint > samples.serie * 1.05, "Rennsteuerung: Sprintmotor nach 18 echten Fahr-Ticks schneller %s" % samples)
	print("[KartPartsFlow] Anfahrt 0,3 s in m/s: ", samples)
	game.workshop.choose("comet", "engine", "dauer")
	var dyno = preload("res://scripts/games/kart_dyno.gd")
	var previous_mode: String = game.mode
	game.mode = "time_trial"
	game.workshop.buy_option("suspension", "panzer")
	var contact_speeds := {}
	for suspension in ["serie", "panzer"]:
		game.workshop.choose("comet", "suspension", suspension)
		game._refresh_kart_factors()
		var top := dyno.race_top(game.kart_factors)
		game.distance = 12.0
		game.previous_road_distance = 12.0
		game.player.transform = game.world.reset_transform(12.0)
		game.player_heading = game._heading(12.0)
		game.speed = top
		game.physical_velocity = game.world.forward(12.0) * top
		game.hit_timer = 0.25
		for tick in 15:
			game._drive_player(1.0 / 60, 0, 0)
		var retained: float = game.speed * 100.0 / top
		var measured := dyno.measure(game.kart_factors)
		_check(absf(retained - float(measured.bump_pct)) < 0.1, "Rennkontakt und Prüfstand stimmen überein: %s" % suspension)
		contact_speeds[suspension] = retained
	_check(contact_speeds.panzer > contact_speeds.serie, "Schwerfahrwerk hält Tempo beim echten Rennkontakt")
	print("[KartPartsFlow] Resttempo nach 15 Kontakt-Ticks in Prozent: ", contact_speeds)
	game.workshop.choose("comet", "suspension", "sprung")
	game.mode = previous_mode
	if game.has_method("_leave_race_for_menu"):
		game._leave_race_for_menu()
		await _frames(8)
	# Neu laden wie nach App-Neustart: Spielstand von der Platte.
	var reloaded = TUNING.new(CHILD, 0)
	_check(
		(
			reloaded.chosen("comet", "wheel_cover") == "turbine"
			and reloaded.chosen("comet", "exhaust") == "doppel"
		),
		"nach Neustart wieder da (pro Kind und Kart)"
	)
	_check(reloaded.chosen("glider", "wheel_cover") == "serie", "anderes Kart bleibt Serie")
	_check(
		(
			reloaded.chosen("comet", "engine") == "dauer"
			and reloaded.chosen("comet", "suspension") == "sprung"
			and reloaded.chosen("glider", "engine") == "serie"
			and reloaded.has_option("engine", "dauer")
		),
		"Leistungsteile und Freischaltung nach Neustart wieder da"
	)
	_check(
		TUNING.new("anderes_kind", 0).chosen("comet", "engine") == "serie",
		"anderes Kinderprofil fährt Serie-Motor"
	)
	_check(
		TUNING.new("anderes_kind", 0).chosen("comet", "wheel_cover") == "serie",
		"anderes Kinderprofil bleibt Serie"
	)
	_check(
		(
			reloaded.chosen("comet", "rims") == "chrom"
			and reloaded.available() == game.workshop.available()
		),
		"Felgen und Sterne unverändert nach Neustart"
	)
	DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(TUNING.path_for("anderes_kind"))
	_finish()


func _finish() -> void:
	if is_instance_valid(game):
		_check(await TEARDOWN.release_scene(self, game, "[KartPartsFlow]"), "Kart-Szene und aktiver Ton freigegeben")
	if failures.is_empty():
		print("[KartPartsFlow] PASS %d checks" % checks)
	else:
		print("[KartPartsFlow] FAIL %d of %d checks" % [failures.size(), checks])
	quit(0 if failures.is_empty() else 1)
