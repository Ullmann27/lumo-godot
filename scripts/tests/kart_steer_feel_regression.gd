extends SceneTree
## Fahrgefühl der Lenkung (3.12.2026): Kennlinie und Lenkträgheit als reine Rechnung,
## ohne Rennen. Der Vergleich mit der früheren Kennlinie ist nur eine Ausgabe; geprüft
## werden die Eigenschaften der neuen. Eine Rechnung ersetzt kein Fahren am Gerät.

const ASSIST = preload("res://scripts/games/kart_child_assist.gd")
const POWERTRAIN = preload("res://scripts/games/kart_powertrain.gd")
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
	if failures.is_empty():
		print("[KartSteerFeel] PASS: Kennlinie, Lenkträgheit, Loslassen, Gegenlenken, enge Kurve.")
		quit(0)
	else:
		quit(1)
