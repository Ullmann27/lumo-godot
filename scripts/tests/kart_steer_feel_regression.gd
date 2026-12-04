extends SceneTree
## Fahrgefühl der Lenkung (3.12.2026): Kennlinie und Lenkträgheit als Rechnung, dazu
## der echte Rennweg mit Tasten, Gamepad und Daumen je Fahrstufe. Der Vergleich mit der
## früheren Kennlinie ist nur eine Ausgabe; geprüft werden die Eigenschaften der neuen.
## Headless gemessen: Das ersetzt kein Fahren am Gerät.

const ASSIST = preload("res://scripts/games/kart_child_assist.gd")
const POWERTRAIN = preload("res://scripts/games/kart_powertrain.gd")
const TEARDOWN = preload("res://scripts/tests/helpers/kart_scene_teardown.gd")
const STEP: float = 1.0 / 60.0
## Daumenweg bis zum Vollausschlag: früher 31 %, jetzt 40 % der Stickbreite.
const OLD_TRAVEL: float = 0.31
const NEW_TRAVEL: float = 0.40

var failures: PackedStringArray = []


func _initialize() -> void:
	call_deferred("_run")


func check(condition: bool, label: String) -> void:
	if not condition:
		failures.append(label)
		print("[KartSteerFeel] FAIL: ", label)


## Frühere Kennlinie (bis 2.12.2026), nur zum Vergleich.
func _old_axis(axis: float, speed: float, difficulty: String) -> float:
	if difficulty == "pro":
		return axis
	var deflection: float = clampf(inverse_lerp(0.12, 1.0, absf(axis)), 0.0, 1.0)
	var pace: float = smoothstep(12.0, 35.0, absf(speed))
	var response: float = lerpf(0.58, 0.30, pace) if difficulty == "gemuetlich" else lerpf(0.82, 0.60, pace)
	return signf(axis) * lerpf(deflection * deflection, deflection, response)


## Gierwinkel (rad) nach [seconds] mit gehaltenem Stickwert [raw] bei [speed].
func _yaw(raw: float, speed: float, difficulty: String, seconds: float, old: bool) -> float:
	var rate: float = POWERTRAIN.turn_rate({}, speed, false, false)
	var out: float = 0.0
	var yaw: float = 0.0
	for _frame in range(roundi(seconds / STEP)):
		if old:
			out = _old_axis(raw, speed, difficulty)
		else:
			out = ASSIST.follow(out, ASSIST.touch_axis(raw, speed, difficulty), speed, difficulty, STEP)
		yaw += out * rate * STEP
	return yaw


func _run() -> void:
	var top: float = POWERTRAIN.top_speed({}, POWERTRAIN.race_pace())
	# 1) Ein kurzes Daumenzucken (37 dp Weg auf einem 200-dp-Stick, 0,2 s) bei vollem Tempo.
	var thumb_dp: float = 37.0
	for difficulty in ["gemuetlich", "flott"]:
		var before: float = _yaw(thumb_dp / (200.0 * OLD_TRAVEL), top, difficulty, 0.2, true)
		var after: float = _yaw(thumb_dp / (200.0 * NEW_TRAVEL), top, difficulty, 0.2, false)
		print(
			"[KartSteerFeel] %s: Zucken 37 dp / 0,2 s bei %.0f m/s dreht %.1f° statt %.1f° (Seitentempo %.1f statt %.1f m/s)."
			% [difficulty, top, rad_to_deg(after), rad_to_deg(before), top * sin(after), top * sin(before)]
		)
		check(after < before * 0.5, "%s: ein Daumenzucken dreht höchstens halb so weit wie früher" % difficulty)
		check(after > 0.0, "%s: kleine Korrekturen kommen weiter an" % difficulty)
	# 2) Vollausschlag bleibt voll: nach 0,3 s steht der ganze Lenkwert an.
	for difficulty in ["gemuetlich", "flott", "pro"]:
		var out: float = 0.0
		for _frame in range(18):
			out = ASSIST.follow(out, ASSIST.touch_axis(1.0, top, difficulty), top, difficulty, STEP)
		check(is_equal_approx(out, 1.0), "%s: Vollausschlag steht nach 0,3 s ganz an" % difficulty)
		# 3) Loslassen: nach 0,15 s ist das Kart wieder gerade gestellt.
		for _frame in range(9):
			out = ASSIST.follow(out, 0.0, top, difficulty, STEP)
		check(absf(out) < 0.05, "%s: Loslassen stellt in 0,15 s gerade" % difficulty)
	# 3a) Profi hat keine Lenkträgheit: jeder Wert steht im selben Bild an, egal woher
	# er kommt und wie schnell das Kart fährt.
	for pace: float in [0.0, 14.0, top]:
		for wanted: float in [1.0, -1.0, 0.37, 0.0]:
			for current: float in [-1.0, 0.0, 0.6]:
				check(
					is_equal_approx(ASSIST.follow(current, wanted, pace, "pro", STEP), wanted),
					"pro: Lenkwert %.2f steht bei %.0f m/s im selben Bild an" % [wanted, pace]
				)
	# 4) Gegenlenken läuft durch die Mitte, ohne zu springen.
	var swing: float = 1.0
	var biggest_step: float = 0.0
	for _frame in range(30):
		var next: float = ASSIST.follow(swing, -1.0, top, "flott", STEP)
		biggest_step = maxf(biggest_step, absf(next - swing))
		swing = next
	check(is_equal_approx(swing, -1.0), "Gegenlenken erreicht die andere Seite")
	check(biggest_step <= ASSIST.follow_rates(top, "flott").y * STEP + 0.0001, "Gegenlenken springt nicht")
	# 5) Kennlinie: stetig steigend, symmetrisch, Extrem bleibt direkt.
	for difficulty in ["gemuetlich", "flott"]:
		var last: float = 0.0
		for index in range(1, 101):
			var raw: float = float(index) / 100.0
			var value: float = ASSIST.touch_axis(raw, top, difficulty)
			check(value >= last - 0.000001, "%s: Kennlinie steigt stetig (%.2f)" % [difficulty, raw])
			check(is_equal_approx(ASSIST.touch_axis(-raw, top, difficulty), -value), "%s: symmetrisch" % difficulty)
			last = value
		check(is_equal_approx(last, 1.0), "%s: voller Stick = voller Lenkwert" % difficulty)
		var half: float = ASSIST.touch_axis(0.5, top, difficulty)
		check(half > 0.12 and half < 0.30, "%s: halber Stick lenkt fein (%.2f)" % [difficulty, half])
	check(is_equal_approx(ASSIST.touch_axis(0.37, top, "pro"), 0.37), "Extrem bleibt direkt")
	# 6) Die engste Signatur-Kurve (Radius 52 m) bleibt bei vollem Tempo fahrbar,
	# ohne den Stick ganz durchzudrücken.
	var needed: float = (top / 52.0) / POWERTRAIN.turn_rate({}, top, false, false)
	for difficulty in ["gemuetlich", "flott"]:
		var raw_needed: float = 1.0
		for index in range(1, 101):
			if ASSIST.touch_axis(float(index) / 100.0, top, difficulty) >= needed:
				raw_needed = float(index) / 100.0
				break
		print("[KartSteerFeel] %s: Radius 52 m bei vollem Tempo braucht %.0f %% Stickweg." % [difficulty, raw_needed * 100.0])
		check(raw_needed < 0.85, "%s: enge Kurve braucht keinen Vollausschlag" % difficulty)
	await _real_race()
	if failures.is_empty():
		print("[KartSteerFeel] PASS: Kennlinie, Lenkträgheit, Loslassen, Gegenlenken, enge Kurve, echter Rennweg je Eingabe.")
		quit(0)
	else:
		quit(1)


## Der gefahrene Lenkwert im echten Rennen, Bild für Bild: derselbe Code wie auf dem
## Gerät (kart_island.gd), gespeist über die echten Eingabewege. Tasten und Gamepad
## laufen über ui_left/ui_right, der Daumen über den gehaltenen Stick.
func _real_race() -> void:
	# Die Rennszene speichert Stufe und Grafikwahl. Vorher und nachher aufräumen, damit
	# weder alte Einstellungen diese Messung färben noch "low"/"pro" in andere Prüfungen laufen.
	_forget_race_settings()
	root.get_node("SceneRouter").launch_options = {"childKey": "steer-feel-regression"}
	var game = load("res://scenes/games/kart_island.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	game.lightweight = true
	game.graphics_profile = "low"
	await process_frame
	var devices: Array = [
		{"name": "Tasten", "full": 1.0, "nudge": 1.0},
		{"name": "Gamepad", "full": 1.0, "nudge": 0.5},
		{"name": "Daumen", "full": 1.0, "nudge": 0.5},
	]
	print("[KartSteerFeel] Echter Rennweg bei vollem Tempo, 60 Bilder/s. Gezählt sind Rennbilder bis zum Zielwert; 1 = im Bild der Eingabe.")
	print("[KartSteerFeel] Stufe      Eingabe  Impuls 0,1 s: Spitze, zurück   Halten bis voll   Gegenlenken       Loslassen")
	for difficulty: String in ["gemuetlich", "flott", "pro"]:
		game._start_selected_race(
			{"mode": "training", "driver": "fox", "kart": "comet", "track": "sonnenhafen", "difficulty": difficulty}
		)
		game.countdown = 0.0
		game.preview_left = 0.0
		game.racing = true
		game.paused = false
		await process_frame
		var top: float = POWERTRAIN.top_speed(game.kart_factors, POWERTRAIN.race_pace())
		for device: Dictionary in devices:
			var label: String = "%s/%s" % [difficulty, device.name]
			_feed(game, device.name, 0.0)
			game.steer_out = 0.0
			game.steer_shaped = false
			# Kurzer Impuls: 6 Bilder (0,1 s) halber bzw. voller Ausschlag, dann los.
			var peak: float = 0.0
			for _frame in range(6):
				peak = maxf(peak, absf(_tick(game, device.name, device.nudge, top)))
			var impulse_back: int = _frames_until(game, label, device.name, 0.0, top, 0.0)
			# Gehaltener Vollausschlag aus der Mitte.
			var hold: int = _frames_until(game, label, device.name, device.full, top, 1.0)
			# Gegenlenken von ganz rechts nach ganz links.
			var before: float = game.steer_out
			var jump: float = absf(_tick(game, device.name, -device.full, top) - before)
			var swing: int = 1
			if not is_equal_approx(game.steer_out, -1.0):
				swing += _frames_until(game, label, device.name, -device.full, top, -1.0)
			# Loslassen aus dem Vollausschlag.
			var release: int = _frames_until(game, label, device.name, 0.0, top, 0.0)
			print(
				"[KartSteerFeel] %-10s %-8s %3.0f %%, %d Bilder (%3d ms)        %2d Bilder (%3d ms)  %2d Bilder (%3d ms)  %d Bilder (%3d ms)"
				% [
					difficulty, device.name, peak * 100.0, impulse_back, _ms(impulse_back),
					hold, _ms(hold), swing, _ms(swing), release, _ms(release)
				]
			)
			if difficulty == "pro":
				check(is_equal_approx(peak, device.nudge), "%s: Impuls kommt unverändert an (%.2f)" % [label, peak])
				check(
					impulse_back == 1 and hold == 1 and swing == 1 and release == 1,
					"%s: Halten, Gegenlenken und Loslassen wirken im Bild der Eingabe" % label
				)
			else:
				check(peak > 0.0 and peak < device.nudge, "%s: ein kurzer Impuls wird gedämpft, kommt aber an (%.2f)" % [label, peak])
				check(hold >= 6 and hold <= 16, "%s: Vollausschlag steht nach höchstens 16 Bildern (%d)" % [label, hold])
				check(jump < 0.2, "%s: Gegenlenken springt nicht (%.2f im ersten Bild)" % [label, jump])
				check(swing <= 24, "%s: Gegenlenken ist nach höchstens 24 Bildern ganz drüben (%d)" % [label, swing])
				check(release >= 2 and release <= 9, "%s: Loslassen stellt in höchstens 9 Bildern gerade (%d)" % [label, release])
			_feed(game, device.name, 0.0)
	Input.action_release("ui_left")
	Input.action_release("ui_right")
	check(await TEARDOWN.release_scene(self, game, "[KartSteerFeel]"), "Rennszene wird wieder freigegeben")
	_forget_race_settings()


func _forget_race_settings() -> void:
	for file: String in ["user://kart_preferences.cfg", "user://kart_sonnenhafen_session.cfg"]:
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(file)


func _ms(frames: int) -> int:
	return roundi(float(frames) * STEP * 1000.0)


## Legt den Eingabewert so an, wie ihn das Gerät liefert.
func _feed(game, device: String, value: float) -> void:
	Input.action_release("ui_left")
	Input.action_release("ui_right")
	game.joystick.touch_id = -1
	game.steering = 0.0
	if device == "Daumen":
		game.joystick.touch_id = 0 if not is_zero_approx(value) else -1
		game.steering = value
	elif value > 0.0:
		Input.action_press("ui_right", value)
	elif value < 0.0:
		Input.action_press("ui_left", -value)


## Ein Rennbild bei [pace] mit [value] am Eingang; gibt den gefahrenen Lenkwert zurück.
func _tick(game, device: String, value: float, pace: float) -> float:
	_feed(game, device, value)
	game.speed = pace
	game._physics_process(STEP)
	return game.steer_out


## Rennbilder, bis der gefahrene Lenkwert [target] erreicht (höchstens 2 s).
## 1 heißt: Der Wert steht schon im Bild der Eingabe an.
func _frames_until(game, label: String, device: String, value: float, pace: float, target: float) -> int:
	for frame in range(1, 121):
		if is_equal_approx(_tick(game, device, value, pace), target):
			return frame
	check(false, "%s: Lenkwert %.2f wird nicht erreicht" % [label, target])
	return 120
