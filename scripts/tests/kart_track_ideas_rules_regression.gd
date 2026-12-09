extends SceneTree
## Bot 2 (8.12.2026): Regel-Test der Strecken-Ideen auf den ECHTEN Strecken (geometry_only).
## Für jede Katalog-Strecke: Plan liegt frei, Warnung kommt vor dem Abschnitt, die gute Linie
## löst die Belohnung bzw. das Ausweichen aus, die schlechte Linie den Nachteil bzw. nichts.
## Die Fahrerlinie ist hier synthetisch (Querlage direkt gesetzt) – das echte Fahren prüft
## kart_track_ideas_live_regression.gd.
const CATALOG = preload("res://scripts/games/kart_catalog.gd")
const WORLD = preload("res://scripts/games/kart_world.gd")
const IDEAS = preload("res://scripts/games/kart_strecken/kart_track_ideas.gd")
const RUNTIME = preload("res://scripts/games/kart_strecken/kart_track_ideas_runtime.gd")
const LINES = preload("res://scripts/tests/helpers/kart_track_ideas_lines.gd")
const STEP := 1.0 / 60.0
## Gemessen im echten Rennen (Live-Test): 38–48 m/s.
const SPEED := 45.0
const POSITIVE := ["leuchtturm", "gluehwuermchen", "neon_code", "kristall_echo", "schalter",
	"turbinen_sog", "sternschnuppen", "ueberholhilfe", "schwerkraft", "lavazug", "kaugummi_brause"]
var checks := 0
var failures: Array[String] = []
var rows: Array = []


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		failures.append(text)
		printerr("[TrackIdeasRules] FAIL ", text)


func _drive(rt, kind: String, good: bool, t0: float, lap: int) -> Dictionary:
	var state: Dictionary = {}
	var length: float = float(rt.world.length)
	var start: float = float(rt.idea.start)
	var span: float = float(rt.idea.end) - start
	var total := {"reward": 0, "hit": 0, "dodge": 0, "progress": 0, "warned": 0, "entered": 0,
		"factor_min": 1.0, "push_max": 0.0, "shield": 0.0, "boost": 0.0}
	var x: float = -IDEAS.WARNING_LEAD_M - 15.0
	var t: float = t0
	var rivals: Array = []
	while x <= span + 6.0:
		var lateral: float = LINES.line(rt, kind, good, state, t, lap, x)
		var d_total: float = float(lap) * length + start + x
		if kind == "ueberholhilfe" and good:
			rivals = [Vector2(d_total + 15.0, 0.0)]
		var out: Dictionary = rt.step(state, d_total, lateral, t, STEP, length, false, false, rivals)
		var event: String = str(out.event)
		if total.has(event):
			total[event] += 1
		if bool(out.warned):
			total.warned += 1
		if bool(out.entered):
			total.entered += 1
		total.factor_min = minf(float(total.factor_min), float(out.factor))
		total.push_max = maxf(float(total.push_max), absf(float(out.push)) + absf(float(out.impulse)))
		total.shield = maxf(float(total.shield), float(out.shield))
		total.boost = maxf(float(total.boost), float(out.boost))
		x += SPEED * STEP
		t += STEP
	return total


## Sucht über Startzeiten 0 … 6 s (zeitgesteuerte Ideen) den ersten Lauf mit dem Ergebnis.
func _find(rt, kind: String, good: bool, lap: int, predicate: Callable) -> Dictionary:
	var last: Dictionary = {}
	for k in range(25):
		last = _drive(rt, kind, good, float(k) * 0.25, lap)
		last["t0"] = float(k) * 0.25
		if predicate.call(last):
			return last
	last["found"] = false
	return last


func _run() -> void:
	var seen_kinds: Dictionary = {}
	for entry in CATALOG.TRACKS:
		var id: String = str(entry.id)
		var world = WORLD.new()
		root.add_child(world)
		world.build(true, id)
		var rt = RUNTIME.new()
		world.add_child(rt)
		rt.setup(world, true, true)
		_check(rt.active(), id + ": hat eine eigene Idee")
		if not rt.active():
			world.queue_free()
			await process_frame
			continue
		var kind: String = str(rt.idea.kind)
		_check(not seen_kinds.has(kind), id + ": Idee '%s' ist nicht von %s kopiert" % [kind, seen_kinds.get(kind, "")])
		seen_kinds[kind] = id
		var start: float = float(rt.idea.start)
		var length: float = float(world.length)
		_check(start > 140.0 and float(rt.idea.end) < length - 80.0, id + ": Abschnitt nicht am Start/Ziel")
		var overlap: float = IDEAS.overlap_m(world, rt.idea)
		_check(overlap <= 0.0, id + ": Abschnitt %.0f–%.0f liegt frei (Überlappung %.0f m)" % [float(rt.idea.start), float(rt.idea.end), overlap])
		var good: Dictionary
		var bad: Dictionary
		if kind in POSITIVE:
			good = _find(rt, kind, true, 0, func(r): return int(r.reward) >= 1 or float(r.shield) > 0.0)
			bad = _drive(rt, kind, false, 0.0, 0)
			_check(int(good.reward) >= 1 or float(good.shield) > 0.0, id + ": gute Linie belohnt " + JSON.stringify(good))
			_check(int(bad.reward) == 0 and float(bad.shield) == 0.0, id + ": falsche Linie ohne Belohnung " + JSON.stringify(bad))
			if kind == "kaugummi_brause":
				_check(float(bad.factor_min) < 1.0, id + ": Kaugummi-Spur bremst")
			if kind in ["schwerkraft", "kaugummi_brause"]:
				_check(maxf(float(good.push_max), float(bad.push_max)) > 0.0, id + ": Schub wirkt")
		elif kind == "kronenbruecke":
			good = _drive(rt, kind, true, 0.0, 0)
			bad = _drive(rt, kind, false, 0.0, 0)
			_check(float(good.push_max) > 0.0 and float(good.push_max) < float(bad.push_max) * 0.5, id + ": Mitte schwankt weniger " + JSON.stringify([good.push_max, bad.push_max]))
			_check(int(good.dodge) >= 1, id + ": Brücke überquert")
		elif kind == "blitzableiter":
			good = _find(rt, kind, true, 0, func(r): return int(r.reward) >= 1)
			bad = _find(rt, kind, false, 0, func(r): return int(r.hit) >= 1)
			_check(int(good.reward) >= 1, id + ": nach dem Blitz Turbo " + JSON.stringify(good))
			_check(int(bad.hit) >= 1, id + ": vor dem Blitz Funken " + JSON.stringify(bad))
		elif kind == "langhals":
			good = _find(rt, kind, true, 0, func(r): return int(r.reward) >= 1)
			bad = _find(rt, kind, false, 0, func(r): return int(r.hit) >= 1)
			_check(int(good.reward) >= 1, id + ": Schwanz unten = Rampe " + JSON.stringify(good))
			_check(int(bad.hit) >= 1, id + ": Schwanz oben bremst " + JSON.stringify(bad))
		else:
			good = _find(rt, kind, true, 0, func(r): return int(r.hit) == 0 and (int(r.dodge) >= 1 or kind in ["sandwirbel", "giesskanne"]))
			bad = _find(rt, kind, false, 0, func(r): return int(r.hit) >= 1)
			_check(int(good.hit) == 0, id + ": Ausweichspur ohne Nachteil " + JSON.stringify(good))
			_check(int(bad.hit) >= 1 and float(bad.factor_min) < 1.0, id + ": Gefahr bremst " + JSON.stringify(bad))
			_check(float(bad.factor_min) >= 0.75, id + ": Bremsfaktor kindgerecht (>= 0,75)")
		_check(int(good.warned) == 1, id + ": Warnung genau einmal vor dem Abschnitt")
		_check(int(good.entered) == 1, id + ": Einfahrt erkannt")
		_check(float(good.boost) <= 0.7, id + ": Turbo höchstens 0,7 s")
		if kind == "gezeiten":
			var lap2: Dictionary = _drive(rt, kind, false, 0.0, 2)
			var lap0: Dictionary = _drive(rt, kind, false, 0.0, 0)
			_check(float(lap2.factor_min) < float(lap0.factor_min), id + ": Flut steigt mit der Runde")
		# Reproduzierbarkeit: gleicher Seed, gleiche Folge.
		var again: Dictionary = _drive(rt, kind, true, float(good.get("t0", 0.0)), 0)
		_check(int(again.reward) == int(good.reward) and int(again.hit) == int(good.hit), id + ": reproduzierbar")
		rows.append({"track": id, "kind": kind, "start_m": snappedf(start, 0.1), "end_m": snappedf(float(rt.idea.end), 0.1),
			"ready": bool(rt.idea.ready), "warning_m": snappedf(float(rt.idea.warning_at), 0.1), "overlap_m": snappedf(overlap, 0.1), "half_m": snappedf(float(rt.idea.half), 0.1),
			"good": good, "bad": bad})
		world.queue_free()
		await process_frame
	print("TRACK_IDEAS_RULES_JSON " + JSON.stringify(rows))
	print("TRACK_IDEAS_RULES_%s tracks=%d kinds=%d checks=%d failures=%d" % ["PASS" if failures.is_empty() else "FAIL", rows.size(), seen_kinds.size(), checks, failures.size()])
	quit(0 if failures.is_empty() else 1)
