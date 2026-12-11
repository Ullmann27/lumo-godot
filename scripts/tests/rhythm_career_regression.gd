extends SceneTree
## Regression: Stimmung/Sternenfieber und Fan-Karriere der Rhythm Party.
## Fieber und Fans dürfen Punkte, Sterne und XP nicht verändern; der Karriere-
## Abschnitt ist additiv und zählt jede Runde nur einmal.

const STATE = preload("res://scripts/creative/rhythm_state.gd")
const CAREER = preload("res://scripts/creative/rhythm_career.gd")
var checks := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, text: String) -> void:
	checks += 1
	if not condition:
		push_error("[RhythmCareer] FAIL: " + text)
		assert(condition, text)
		quit(1)


func _perfect(model: RefCounted) -> void:
	for note in model.notes:
		model.time = float(note.time)
		model.press(int(note.lane))
		if str(note.kind) == "slide":
			model.time = float(note.time) + float(note.length)
			model.press(int(note.target))
		elif str(note.kind) == "hold":
			model.time = float(note.time) + float(note.length)
			model.release(int(note.lane))
		model.advance(0.0)
	model.time = model.duration
	model.advance(0.0)


func _run() -> void:
	var plain := STATE.new()
	plain.setup(0)
	_check(is_zero_approx(plain.mood) and not plain.fever_active(), "Runde beginnt ohne Stimmung")
	_perfect(plain)
	_check(plain.hits == 40, "Perfekte Runde trifft alle 40 Töne (%d)" % plain.hits)
	_check(plain.fever_count >= 1, "Perfekte Runde löst Sternenfieber aus")
	_check(plain.fever_hits > 0 and plain.fever_hits < 40, "Fieber-Treffer sind ein Teil der Runde")
	_check(plain.total_score() == int(plain.score) + int(plain.combo_bonus), "Fieber ändert keine Punkte")
	_check(plain.stars() == 3, "Sterne folgen weiter nur der Trefferquote")
	var missed := STATE.new()
	missed.setup(1, 2)
	missed.time = missed.duration
	missed.advance(0.0)
	_check(missed.hits == 0 and missed.fever_count == 0 and is_zero_approx(missed.mood), "Ohne Treffer kein Fieber")
	_check(CAREER.fans_for(0, 0, 0, 0, 0) == 0, "Keine Treffer, keine Fans")
	_check(CAREER.fans_for(40, 10, 40, 3, 0) == 80 + 20 + 40 + 30, "Fans-Formel Entdecken")
	_check(CAREER.fans_for(40, 99, 99, 9, 2) == 160 + 160 + 40 + 30, "Fans-Formel begrenzt Eingaben")
	var career := CAREER.new()
	_check(career.rank_title() == "Probenraum-Talent" and career.fans_to_next() == 150, "Startrang")
	var first: Dictionary = career.record("sternentanz", 0, plain, "result-1")
	_check(bool(first.accepted) and int(first.fans) > 0 and int(first.medal) == 3, "Runde zählt")
	_check(bool(first.medal_new), "Erste Medaille ist neu")
	var total := career.fans
	_check(not bool(career.record("sternentanz", 0, plain, "result-1").accepted), "Gleiche Runde zählt nicht doppelt")
	_check(career.fans == total, "Fans bleiben nach Doppelmeldung gleich")
	_check(not bool(career.record("sternentanz", 0, plain, "").accepted), "Runde ohne Kennung zählt nicht")
	var open := STATE.new()
	open.setup(0)
	_check(not bool(career.record("sternentanz", 0, open, "result-2").accepted), "Abgebrochene Runde zählt nicht")
	var config := ConfigFile.new()
	config.set_value("sternentanz", "best", 1234)
	config.set_value("tour_v1", "cleared_0", 2)
	career.write_to(config)
	_check(int(config.get_value("sternentanz", "best", 0)) == 1234, "Bestwert bleibt unberührt")
	_check(int(config.get_value("tour_v1", "cleared_0", 0)) == 2, "Tourstand bleibt unberührt")
	var ids: Array = []
	for song in STATE.SONGS:
		ids.append(str(song.id))
	var loaded := CAREER.new()
	loaded.read_from(config, ids)
	_check(loaded.fans == total and loaded.medal("sternentanz", 0) == 3, "Karriere wird wieder gelesen")
	_check(loaded.last_result == "result-1", "Letzte Runde bleibt gemerkt")
	var broken := ConfigFile.new()
	broken.set_value(CAREER.SECTION, "fans", "viele")
	broken.set_value(CAREER.SECTION, "medal_sternentanz_0", 99)
	var safe := CAREER.new()
	safe.read_from(broken, ids)
	_check(safe.fans == 0 and safe.medal("sternentanz", 0) == 3, "Unlesbare Werte sind harmlos")
	var older := CAREER.new()
	older.fans = 20
	older.medals["wolkenwalzer_1"] = 2
	loaded.merge(older)
	_check(loaded.fans == total and loaded.medal("wolkenwalzer", 1) == 2, "Zusammenführen verliert nichts")
	var top := CAREER.new()
	top.fans = 3500
	_check(top.rank_title() == "Tour-Legende" and top.fans_to_next() == 0, "Höchster Rang")
	print("[RhythmCareer] PASS checks=%d: fever keeps score, fans once per round, additive save" % checks)
	quit(0)
