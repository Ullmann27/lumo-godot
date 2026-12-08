extends Node3D
## Laufzeit der Strecken-Ideen (Bot 2, 8.12.2026). Kind der Rennwelt, Name "TrackIdeas".
## Der Renn-Controller ist die einzige Uhr: advance(game, delta) direkt nach dem Straßenrand-
## Lasso. Spieler und Rivalen laufen durch DIESELBE Regel (step); Rivalen bekommen nur den
## Tempofaktor (kein Turbo, kein Schub, kein Teleport). KI-Ausweichen entscheidet Bot 3
## über hazard_at().

const IDEAS = preload("res://scripts/games/kart_strecken/kart_track_ideas.gd")
const SPEED_META: StringName = &"roadside_speed_factor"
const LANE_NAMES: Array[String] = ["Pink links", "Blau Mitte", "Gelb rechts"]
const LANE_COLORS: Array[Color] = [Color("ff5fd2"), Color("43d9ff"), Color("ffe14a")]
const PENDULUM_AT_M: float = 22.0

var world
var plan: Array[Dictionary] = []
var idea: Dictionary = {}
var phase_seed: int = 0
var stats: Dictionary = {}
var events: Array[Dictionary] = []
var _player: Dictionary = {}
var _rivals: Array[Dictionary] = []
var _views: Array[Node3D] = []
var _sign: Node3D
var _materials: Dictionary = {}
var _last_t: float = 0.0
var _last_lap: int = 0


func setup(race_world, geometry_only: bool = false) -> void:
	world = race_world
	plan = IDEAS.plan(world)
	idea = plan[0] if not plan.is_empty() else {}
	phase_seed = int(idea.get("seed", 0))
	stats = {"warned": 0, "entered": 0, "triggered": 0, "rewarded": 0, "hazard_hits": 0,
		"dodged": 0, "rival_hits": 0}
	events.clear()
	_player = {}
	_rivals.clear()
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_views.clear()
	set_process(false)
	set_physics_process(false)
	set_meta("track_idea_kind", str(idea.get("kind", "")))
	set_meta("track_idea_id", str(idea.get("id", "")))
	if not idea.is_empty() and not geometry_only:
		_build_views()


## Renn-Seed als Salt (Zeitfahren immer fest, damit Bestzeiten vergleichbar bleiben).
func bind_seed(race_seed: int, time_trial: bool) -> void:
	if idea.is_empty():
		return
	phase_seed = int(idea.get("seed", 0)) + (0 if time_trial or race_seed < 0 else race_seed)


func active() -> bool:
	return not idea.is_empty()


func advance(game, delta: float) -> void:
	if idea.is_empty() or not game.racing or game.paused or game.finished or game.mode == "arena" or delta <= 0.0:
		return
	var track_length: float = float(world.length)
	var t: float = float(game.elapsed)
	_last_t = t
	# Spieler
	var d_now: float = float(game.distance)
	var flying: bool = bool(game.airborne) or bool(game.loop_state.active) or not game.spatial_flight.is_empty()
	var protected: bool = game.shield_time > 0.0
	var rivals_ahead: Array = []
	for index in range(game.opponents.size()):
		rivals_ahead.append(Vector2(float(game.opponent_distances[index]), float(game.opponent_lanes[index])))
	var result: Dictionary = step(_player, d_now, float(game.lane), t, delta, track_length, protected, flying, rivals_ahead)
	_last_lap = floori(d_now / track_length)
	var factor: float = float(result.factor)
	if factor < 1.0:
		game.player.set_meta(SPEED_META, float(game.player.get_meta(SPEED_META, 1.0)) * factor)
	if not flying:
		var push: float = float(result.push) * delta + float(result.impulse)
		if push != 0.0:
			game.physical_velocity += world.frame(fposmod(d_now, track_length)).x * push
	if float(result.boost) > 0.0:
		game._award_boost("track_idea", float(result.boost), str(result.text))
	if float(result.shield) > 0.0:
		game.shield_time = maxf(game.shield_time, float(result.shield))
	if not str(result.text).is_empty() and float(result.boost) <= 0.0:
		game.message.text = str(result.text)
	if str(result.event) == "hit":
		game._sound_effect("collision")
	_count(result, false)
	# Rivalen: gleiche Regel, nur Tempofaktor.
	_rivals.resize(game.opponents.size())
	for index in range(game.opponents.size()):
		if _rivals[index] == null:
			_rivals[index] = {}
		var rival = game.opponents[index]
		var rival_flying: bool = _active_meta(rival, &"lumo_ballistic_flight") or _active_meta(rival, &"lumo_physical_loop")
		var rr: Dictionary = step(_rivals[index], float(game.opponent_distances[index]),
			float(game.opponent_lanes[index]), t, delta, track_length,
			game.opponent_shield_times[index] > 0.0, rival_flying, [], false)
		if float(rr.factor) < 1.0:
			rival.set_meta(SPEED_META, float(rival.get_meta(SPEED_META, 1.0)) * float(rr.factor))
		_count(rr, true)
	_present(t, game.reduced_motion)


func _count(result: Dictionary, rival: bool) -> void:
	var event: String = str(result.event)
	if event.is_empty() and not bool(result.warned) and not bool(result.entered):
		return
	if rival:
		if event == "hit":
			stats.rival_hits += 1
		return
	if bool(result.warned):
		stats.warned += 1
	if bool(result.entered):
		stats.entered += 1
	match event:
		"reward":
			stats.rewarded += 1
			stats.triggered += 1
		"hit":
			stats.hazard_hits += 1
			stats.triggered += 1
		"dodge":
			stats.dodged += 1
			stats.triggered += 1
		"progress":
			stats.triggered += 1
	if not event.is_empty():
		events.append({"event": event, "text": str(result.text), "t": snappedf(_last_t, 0.01)})


func _active_meta(racer: Node3D, key: StringName) -> bool:
	if not racer.has_meta(key):
		return false
	var state = racer.get_meta(key)
	return state != null and bool(state.active)


# ------------------------------------------------------------------ Regel (pur, testbar)

static func _lane3(lateral: float, half: float) -> int:
	if lateral < -half / 3.0:
		return -1
	if lateral > half / 3.0:
		return 1
	return 0


static func _tri(x: float) -> float:
	# Dreieckswelle -1 … 1, Periode 1.
	var f: float = fposmod(x, 1.0)
	return 4.0 * f - 1.0 if f < 0.5 else 3.0 - 4.0 * f


func _pick(salt: int, lap: int, index: int) -> int:
	# Reproduzierbar je Strecke/Seed, Runde und Element: -1, 0 oder 1.
	return posmod(phase_seed * 7 + salt * 13 + lap * 5 + index * 11 + (phase_seed >> 3), 3) - 1


## Eine Fahrt-Tick-Auswertung für einen Fahrer. state wird je Fahrer gehalten.
## rivals: Vector2(Strecke kumulativ, Querlage) – nur für Tiefschnee-Spuren genutzt.
func step(state: Dictionary, distance_total: float, lateral: float, t: float, delta: float,
		track_length: float, protected: bool, flying: bool, rivals: Array, is_player: bool = true) -> Dictionary:
	var out := {"factor": 1.0, "boost": 0.0, "shield": 0.0, "push": 0.0, "impulse": 0.0,
		"event": "", "text": "", "warned": false, "entered": false}
	if idea.is_empty():
		return out
	var lap: int = floori(distance_total / track_length)
	var d: float = fposmod(distance_total, track_length)
	var prev: float = float(state.get("prev", -1.0))
	var prev_lap: int = int(state.get("lap", -999))
	if prev_lap != lap:
		var keep_hazard: float = float(state.get("hazard_left", 0.0))
		var keep_factor: float = float(state.get("hazard_factor", 1.0))
		state.clear()
		state["lap"] = lap
		state["hazard_left"] = keep_hazard
		state["hazard_factor"] = keep_factor
		prev = d if prev_lap == -999 else -1.0
	# Laufende Bremswirkung (z. B. nass, getroffen) klingt ab.
	var left: float = float(state.get("hazard_left", 0.0))
	if left > 0.0:
		state["hazard_left"] = maxf(0.0, left - delta)
		out.factor = float(state.get("hazard_factor", 1.0))
	state["cooldown"] = maxf(0.0, float(state.get("cooldown", 0.0)) - delta)
	var start: float = float(idea.start)
	var span: float = float(idea.end) - start
	var half: float = float(idea.half)
	var x: float = d - start
	var x_prev: float = prev - start
	var dd: float = maxf(0.0, d - prev) if prev >= 0.0 and d >= prev and d - prev < 60.0 else 0.0
	state["prev"] = d
	var crossed := func(p: float) -> bool:
		return prev >= 0.0 and dd > 0.0 and x_prev < p and x >= p
	if crossed.call(float(idea.warning_at) - start):
		out.warned = true
		out.text = _warning_text(lap)
	if crossed.call(0.0):
		out.entered = true
	var inside: bool = x >= 0.0 and x <= span
	if flying:
		return out
	match str(idea.kind):
		"leuchtturm":
			if inside and not bool(state.get("done", false)):
				var beam: float = sin(TAU * (t + _phase(4.0)) / 4.0) * 0.7 * half
				if absf(lateral - beam) < 1.8:
					state["light"] = float(state.get("light", 0.0)) + delta
					if float(state.light) >= 1.0:
						state["done"] = true
						_reward(out, 0.5, "Im Leuchtturm-Licht · Turbo!")
		"gluehwuermchen":
			for i in range(5):
				var p: float = 10.0 + float(i) * 30.0
				if crossed.call(p):
					var orb: float = _orb_lateral(i, lap, half)
					if absf(lateral - orb) < 1.6 and int(state.get("chain", 0)) == i:
						state["chain"] = i + 1
						if i == 4:
							_reward(out, 0.6, "Alle 5 Glühwürmchen · Turbo!")
						else:
							out.event = "progress"
							out.text = "Glühwürmchen %d von 5" % (i + 1)
					elif int(state.get("chain", 0)) == i:
						state["chain"] = -99
						out.event = "dodge"
						out.text = "Glühwürmchen verpasst – nächste Runde neu!"
		"wasserfall":
			for i in range(3):
				var p: float = 15.0 + float(i) * 40.0
				if crossed.call(p):
					if _lane3(lateral, half) != _open_lane(i, lap):
						_hit(out, state, protected, 0.82, 0.8, "Platsch! Wasserfall – nimm die helle Lücke.")
					else:
						out.event = "dodge"
						out.text = "Durch die Lücke!"
		"neon_code":
			for i in range(3):
				var p: float = 15.0 + float(i) * 40.0
				if crossed.call(p):
					var need: int = _pick(4, lap, i)
					if _lane3(lateral, half) == need:
						state["code"] = int(state.get("code", 0)) + 1
						out.event = "progress"
						out.text = "Neon-Code %d von 3 richtig" % int(state.code)
					else:
						out.event = "dodge"
						out.text = "Falsche Farbe – gesucht war %s" % LANE_NAMES[need + 1]
					if i == 2 and int(state.get("code", 0)) == 3:
						_reward(out, 0.65, "Neon-Code geknackt · Turbo!")
		"kristall_echo":
			if inside and absf(lateral) > 0.55 * half and not bool(state.get("done", false)):
				state["echo"] = float(state.get("echo", 0.0)) + dd
				var rings: int = mini(4, floori(float(state.echo) / 18.0))
				if rings > int(state.get("rings", 0)):
					state["rings"] = rings
					if rings >= 4:
						state["done"] = true
						_reward(out, 0.5, "Die Kristallwand singt · Turbo!")
					else:
						out.event = "progress"
						out.text = "Kristall klingt %d von 4" % rings
		"tempelpendel":
			if crossed.call(PENDULUM_AT_M):
				if absf(lateral - pendulum_lateral(t, half)) < 1.5:
					_hit(out, state, protected, 0.75, 0.6, "Vom Pendel gestreift! Warte auf die Lücke.")
				else:
					out.event = "dodge"
					out.text = "Am Pendel vorbei!"
		"kaugummi_brause":
			if inside:
				if lateral < -half / 3.0:
					out.factor = minf(float(out.factor), 0.86 if not protected else 1.0)
					if not bool(state.get("sticky_told", false)):
						state["sticky_told"] = true
						out.event = "hit"
						out.text = "Kaugummi klebt! Zur Mitte oder rechts."
				elif lateral > half / 3.0:
					out.push = sin(TAU * t * 1.6) * 2.2
					state["fizz"] = float(state.get("fizz", 0.0)) + dd
			if crossed.call(span) and float(state.get("fizz", 0.0)) >= 0.6 * span:
				_reward(out, 0.45, "Brause-Turbo!")
		"geysir_folge":
			for i in range(3):
				var p: float = 15.0 + float(i) * 30.0
				if crossed.call(p):
					var g: float = [-0.6, 0.0, 0.6][i] * half
					if geyser_state(i, t) == 2 and absf(lateral - g) < 1.8:
						_hit(out, state, protected, 0.75, 0.7, "Geysir! Achte auf das Grollen.")
					elif absf(lateral - g) < 1.8:
						out.event = "dodge"
						out.text = "Geysir ruhig – durch!"
		"tiefschnee":
			if inside:
				var groomed: float = groomed_lateral(lap, half)
				var in_track: bool = absf(lateral - groomed) < 1.4
				if not in_track:
					for r in rivals:
						var gap: float = float(r.x) - distance_total
						if gap > 4.0 and gap < 25.0 and absf(float(r.y) - lateral) < 1.0:
							in_track = true
							break
				if not in_track and not protected:
					out.factor = minf(float(out.factor), 0.9)
					state["deep"] = float(state.get("deep", 0.0)) + dd
					if not bool(state.get("deep_told", false)) and float(state.deep) > 12.0:
						state["deep_told"] = true
						out.event = "hit"
						out.text = "Tiefschnee bremst – fahr in der Spur!"
			if crossed.call(span) and float(state.get("deep", 0.0)) < 15.0:
				out.event = "dodge"
				out.text = "Sauber in der Spur geblieben!"
		"schwerkraft":
			var well: float = well_lateral(lap, half)
			if inside:
				out.push = signf(well - lateral) * 2.4 * (1.0 - clampf(absf(lateral - well) / (2.0 * half), 0.0, 1.0))
			if crossed.call(span):
				if absf(lateral - well) < 0.4 * half:
					_reward(out, 0.55, "Swing-by am Planeten · Turbo!")
				else:
					out.event = "dodge"
					out.text = "Schwerkraft-Brunnen durchquert"
		"sandwirbel":
			if inside and float(state.get("cooldown", 0.0)) <= 0.0:
				var devil: float = whirl_lateral(t, half)
				if absf(lateral - devil) < 1.8:
					state["cooldown"] = 1.5
					out.impulse = (1.0 if lateral >= devil else -1.0) * 3.5
					_hit(out, state, protected, 0.85, 0.5, "Sandwirbel! Er schiebt dich zur Seite.")
		"schalter":
			if crossed.call(10.0):
				if absf(lateral - button_lateral(lap, half)) < 1.5:
					state["armed"] = true
					out.event = "progress"
					out.text = "Schalter gedrückt – Turbo-Schleuse offen!"
			if crossed.call(120.0) and bool(state.get("armed", false)) and absf(lateral) < 1.8:
				_reward(out, 0.7, "Turbo-Schleuse!")
		"kronenbruecke":
			if inside:
				var calm: float = 0.35 if absf(lateral) < 0.25 * half else 1.0
				out.push = sin(TAU * t / 2.4) * 4.0 * calm
				if crossed.call(span):
					out.event = "dodge"
					out.text = "Über die Wackelbrücke!"
		"giesskanne":
			if inside and float(state.get("cooldown", 0.0)) <= 0.0:
				var drop: Dictionary = drop_state(t, half)
				if bool(drop.impact) and absf(lateral - float(drop.lateral)) < 1.6:
					state["cooldown"] = 1.2
					_hit(out, state, protected, 0.85, 0.6, "Riesentropfen! Schatten heißt: gleich platscht's.")
		"turbinen_sog":
			if inside and not bool(state.get("done", false)):
				var band: float = (0.5 if floori(x / 35.0) % 2 == 0 else -0.5) * half
				var charge: float = float(state.get("charge", 0.0))
				if absf(lateral - band) < 1.6:
					charge += dd / 60.0
				else:
					charge = maxf(0.0, charge - dd / 120.0)
				state["charge"] = charge
				if charge >= 1.0:
					state["done"] = true
					_reward(out, 0.6, "Windkraft voll · Turbo!")
				elif floori(charge * 4.0) > int(state.get("quarter", 0)):
					state["quarter"] = floori(charge * 4.0)
					out.event = "progress"
					out.text = "Windkraft %d %%" % (int(state.quarter) * 25)
		"lavazug":
			# Jeder Fahrer hat seinen eigenen Zug-Zeitpunkt: er startet 20 m vor ihm.
			# Der sichtbare Zug fährt nur für den Spieler; Rivalen bleiben davon unberührt.
			if crossed.call(0.0) and is_player:
				state["train"] = 20.0
			if inside and state.has("train"):
				state["train"] = float(state.train) + 22.0 * delta
				var gap: float = float(state.train) - x
				var lane_line: float = 0.6 * half
				if absf(lateral - lane_line) < 1.6:
					if gap > 3.0 and gap < 14.0:
						state["draft"] = float(state.get("draft", 0.0)) + delta
						if float(state.draft) >= 0.9 and not bool(state.get("done", false)):
							state["done"] = true
							_reward(out, 0.6, "Windschatten vom Lava-Express · Turbo!")
					elif gap >= 0.0 and gap <= 3.0 and float(state.get("cooldown", 0.0)) <= 0.0:
						state["cooldown"] = 1.0
						_hit(out, state, protected, 0.8, 0.5, "Zu nah am Lava-Express!")
		"blitzableiter":
			for i in range(3):
				var p: float = 15.0 + float(i) * 45.0
				if crossed.call(p):
					var rod: float = (-0.5 if i % 2 == 0 else 0.5) * half
					if absf(lateral - rod) < 1.8:
						var s: int = lightning_state(i, t)
						if s == 2:
							_reward(out, 0.35, "Blitz-Ladung · Turbo!")
						elif s == 1 or s == 0:
							_hit(out, state, protected, 0.85, 0.5, "Funken! Erst nach dem Blitz durch.")
		"gezeiten":
			if inside and not protected:
				var level: int = mini(lap, 2)
				var flooded: bool = lateral > half / 3.0 if level == 0 else lateral > -half / 3.0
				if flooded:
					out.factor = minf(float(out.factor), [0.88, 0.84, 0.8][level])
					if not bool(state.get("wet_told", false)):
						state["wet_told"] = true
						out.event = "hit"
						out.text = "Flut! Links bleibt es trocken."
			if crossed.call(span) and not bool(state.get("wet_told", false)):
				out.event = "dodge"
				out.text = "Trocken durch die Flut!"
		"sternschnuppen":
			for i in range(3):
				var p: float = 15.0 + float(i) * 35.0
				if crossed.call(p):
					if absf(lateral - star_lateral(i, lap, half)) < 1.6:
						state["stars"] = int(state.get("stars", 0)) + 1
						out.event = "progress"
						out.text = "Sternschnuppe %d von 3" % int(state.stars)
					if i == 2 and int(state.get("stars", 0)) >= 3:
						out.shield = 2.5
						out.event = "reward"
						out.text = "Wunsch erfüllt: Sternen-Schild!"
		"ueberholhilfe":
			if crossed.call(0.0):
				for r in rivals:
					var gap: float = float(r.x) - distance_total
					if gap > 0.0 and gap < 28.0:
						state["drs"] = true
						out.event = "progress"
						out.text = "Überhol-Zone aktiv!"
						break
			if crossed.call(30.0) and bool(state.get("drs", false)):
				_reward(out, 0.45, "Überhol-Schub!")
		"lorenkreuzung":
			if crossed.call(50.0):
				var lore: Dictionary = lore_state(t, half)
				if bool(lore.crossing) and absf(lateral - float(lore.lateral)) < 2.0:
					_hit(out, state, protected, 0.75, 0.7, "Lore! Bei der Glocke warten oder vorbei.")
				else:
					out.event = "dodge"
					out.text = "Gleis frei!"
		"langhals":
			if crossed.call(40.0):
				var tail: float = 0.4 * half
				if absf(lateral - tail) < 2.5:
					if tail_down(t):
						_reward(out, 0.6, "Über den Langhals-Schwanz · Turbo!")
					else:
						_hit(out, state, protected, 0.8, 0.5, "Der Schwanz ist oben – nimm die andere Seite!")
	return out


func _reward(out: Dictionary, seconds: float, text: String) -> void:
	out.boost = seconds
	out.event = "reward"
	out.text = text


func _hit(out: Dictionary, state: Dictionary, protected: bool, factor: float, seconds: float, text: String) -> void:
	if protected:
		out.event = "dodge"
		out.text = "Schild schützt dich!"
		return
	state["hazard_left"] = seconds
	state["hazard_factor"] = factor
	out.factor = minf(float(out.factor), factor)
	out.event = "hit"
	out.text = text


func _phase(period: float) -> float:
	return float(posmod(phase_seed, 1000)) / 1000.0 * period


func _orb_lateral(i: int, lap: int, half: float) -> float:
	return [-0.5, 0.5, -0.5, 0.5, 0.0][i] * half * (1.0 if lap % 2 == 0 else -1.0)


func _open_lane(i: int, lap: int) -> int:
	return _pick(3, lap, i)


func pendulum_lateral(t: float, half: float) -> float:
	return sin(TAU * (t + _phase(3.2)) / 3.2) * 0.75 * half


## 0 ruhig, 1 grollt (Warnung), 2 Ausbruch.
func geyser_state(i: int, t: float) -> int:
	var c: float = fposmod(t + _phase(3.0) - float(i) * 1.0, 3.0)
	return 2 if c >= 2.2 else (1 if c >= 1.3 else 0)


func groomed_lateral(lap: int, half: float) -> float:
	return 0.5 * half * (1.0 if lap % 2 == 0 else -1.0)


func well_lateral(lap: int, half: float) -> float:
	return 0.9 * half * (1.0 if lap % 2 == 0 else -1.0)


func whirl_lateral(t: float, half: float) -> float:
	return _tri((t + _phase(5.0)) / 5.0) * 0.75 * half


func button_lateral(lap: int, half: float) -> float:
	return 0.55 * half * (-1.0 if lap % 2 == 0 else 1.0)


## Tropfen alle 1,2 s; Schatten 0,9 s, dann 0,3 s Aufprall auf eine Spur.
func drop_state(t: float, half: float) -> Dictionary:
	var tt: float = t + _phase(1.2)
	var k: int = floori(tt / 1.2)
	var c: float = fposmod(tt, 1.2)
	return {"lateral": float(_pick(9, k, 0)) * 0.66 * half, "impact": c >= 0.9, "shadow": c < 0.9}


## 0 lädt (Funken), 1 Blitz, 2 geladen (Turbo).
func lightning_state(i: int, t: float) -> int:
	var c: float = fposmod(t + _phase(3.0) - float(i) * 0.7, 3.0)
	return 0 if c < 1.0 else (1 if c < 1.5 else 2)


func star_lateral(i: int, lap: int, half: float) -> float:
	return float(_pick(6, lap, i)) * 0.6 * half


func lore_state(t: float, half: float) -> Dictionary:
	var c: float = fposmod(t + _phase(6.0), 6.0)
	var crossing: bool = c >= 1.5 and c < 3.7
	var lateral: float = lerpf(-half - 1.0, half + 1.0, clampf((c - 1.5) / 2.2, 0.0, 1.0))
	return {"bell": c < 1.5, "crossing": crossing, "lateral": lateral}


func tail_down(t: float) -> bool:
	return fposmod(t + _phase(4.5), 4.5) < 2.0


func _warning_text(lap: int) -> String:
	var text: String = str(idea.warn).replace("\n", " – ")
	if str(idea.kind) == "neon_code":
		var names: Array[String] = []
		for i in range(3):
			names.append(LANE_NAMES[_pick(4, lap, i) + 1])
		text += ": " + " · ".join(names)
	return text


## Für die KI (Bot 3): aktuelle Gefahr an einer Stelle, sonst {}.
func hazard_at(distance: float, t: float, lap: int = 0) -> Dictionary:
	if idea.is_empty():
		return {}
	var x: float = fposmod(distance, float(world.length)) - float(idea.start)
	var span: float = float(idea.end) - float(idea.start)
	if x < -IDEAS.WARNING_LEAD_M or x > span:
		return {}
	var half: float = float(idea.half)
	match str(idea.kind):
		"wasserfall":
			return {"kind": "wasserfall", "safe_lateral": float(_open_lane(clampi(floori((x - 15.0) / 40.0 + 0.5), 0, 2), lap)) * half * 0.66, "half_width": half * 0.33}
		"tempelpendel":
			return {"kind": "pendel", "hazard_lateral": pendulum_lateral(t, half), "half_width": 1.5}
		"kaugummi_brause":
			return {"kind": "kaugummi", "hazard_lateral": -0.66 * half, "half_width": half / 3.0, "safe_lateral": 0.0}
		"geysir_folge":
			var i: int = clampi(floori((x - 15.0) / 30.0 + 0.5), 0, 2)
			return {"kind": "geysir", "hazard_lateral": [-0.6, 0.0, 0.6][i] * half, "half_width": 1.8, "active": geyser_state(i, t) >= 1}
		"tiefschnee":
			return {"kind": "tiefschnee", "safe_lateral": groomed_lateral(lap, half), "half_width": 1.4}
		"sandwirbel":
			return {"kind": "sandwirbel", "hazard_lateral": whirl_lateral(t, half), "half_width": 1.8}
		"giesskanne":
			var drop: Dictionary = drop_state(t, half)
			return {"kind": "tropfen", "hazard_lateral": float(drop.lateral), "half_width": 1.6}
		"gezeiten":
			return {"kind": "flut", "safe_lateral": -0.66 * half, "half_width": half / 3.0}
		"lorenkreuzung":
			var lore: Dictionary = lore_state(t, half)
			return {"kind": "lore", "hazard_lateral": float(lore.lateral), "half_width": 2.0, "active": bool(lore.crossing) or bool(lore.bell)}
		"langhals":
			return {"kind": "langhals", "hazard_lateral": 0.4 * half, "half_width": 2.5, "active": not tail_down(t)}
		"blitzableiter":
			var j: int = clampi(floori((x - 15.0) / 45.0 + 0.5), 0, 2)
			return {"kind": "blitz", "hazard_lateral": (-0.5 if j % 2 == 0 else 0.5) * half, "half_width": 1.8, "active": lightning_state(j, t) < 2}
	return {}


# ------------------------------------------------------------------ Darstellung

func _material(color: Color, energy: float = 1.2) -> StandardMaterial3D:
	var key: String = color.to_html() + str(energy)
	if _materials.has(key):
		return _materials[key]
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = energy
	material.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	_materials[key] = material
	return material


func _place(node: Node3D, distance: float, lateral: float, height: float) -> void:
	var basis: Basis = world.frame(distance)
	node.transform = Transform3D(basis, world.position_at(distance, lateral) + basis.y * height)


func _piece(mesh: Mesh, color: Color, distance: float, lateral: float, height: float, energy: float = 1.2) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = _material(color, energy)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	_place(node, distance, lateral, height)
	node.set_meta("track_idea_distance", distance)
	return node


func _build_views() -> void:
	var start: float = float(idea.start)
	var half: float = float(idea.half)
	var color: Color = idea.color
	# Warnschild am Rand: Pfosten, Tafel, Text.
	_sign = Node3D.new()
	_sign.name = "TrackIdeaWarning"
	add_child(_sign)
	_place(_sign, float(idea.warning_at), half + 1.6, 0.0)
	var post := MeshInstance3D.new()
	var post_mesh := CylinderMesh.new()
	post_mesh.top_radius = 0.09
	post_mesh.bottom_radius = 0.09
	post_mesh.height = 2.4
	post.mesh = post_mesh
	post.position = Vector3(0, 1.2, 0)
	post.material_override = _material(Color("2d3445"), 0.0)
	_sign.add_child(post)
	var board := MeshInstance3D.new()
	var board_mesh := BoxMesh.new()
	board_mesh.size = Vector3(2.6, 1.3, 0.08)
	board.mesh = board_mesh
	board.position = Vector3(0, 2.6, 0)
	board.material_override = _material(color.darkened(0.55), 0.4)
	_sign.add_child(board)
	var label := Label3D.new()
	label.text = str(idea.warn)
	label.font_size = 54
	label.outline_size = 10
	label.modulate = Color.WHITE
	label.pixel_size = 0.0075
	label.position = Vector3(0, 2.6, 0.06)
	label.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	_sign.add_child(label)
	var sphere := SphereMesh.new()
	sphere.radius = 0.45
	sphere.height = 0.9
	var box := BoxMesh.new()
	var column := CylinderMesh.new()
	column.top_radius = 0.35
	column.bottom_radius = 0.5
	column.height = 3.0
	match str(idea.kind):
		"leuchtturm":
			box.size = Vector3(3.2, 0.06, 6.0)
			_views.append(_piece(box, color, start + 60.0, 0.0, 0.05, 2.0))
		"gluehwuermchen":
			for i in range(5):
				_views.append(_piece(sphere, color, start + 10.0 + i * 30.0, _orb_lateral(i, 0, half), 1.1, 3.0))
		"wasserfall", "neon_code":
			box.size = Vector3(half * 0.66, 3.2, 0.3)
			for i in range(3):
				for lane in range(3):
					var tint: Color = color if str(idea.kind) == "wasserfall" else LANE_COLORS[lane]
					var node := _piece(box, tint, start + 15.0 + i * 40.0, float(lane - 1) * half * 0.66, 1.6, 0.9)
					node.set_meta("gate", i)
					node.set_meta("lane", lane - 1)
					_views.append(node)
		"kristall_echo":
			for i in range(6):
				for side in [-1.0, 1.0]:
					_views.append(_piece(column, color, start + 9.0 + i * 18.0, side * (half + 0.6), 1.5, 1.6))
		"tempelpendel":
			box.size = Vector3(1.2, 1.2, 1.2)
			_views.append(_piece(box, color, start + PENDULUM_AT_M, 0.0, 1.4, 0.8))
		"kaugummi_brause":
			box.size = Vector3(half * 0.66, 0.05, 140.0)
			_views.append(_piece(box, Color("ff6fc7"), start + 70.0, -0.66 * half, 0.04, 0.8))
			_views.append(_piece(box, Color("9cf7ff"), start + 70.0, 0.66 * half, 0.04, 1.2))
		"geysir_folge":
			for i in range(3):
				var node := _piece(column, color, start + 15.0 + i * 30.0, [-0.6, 0.0, 0.6][i] * half, 1.5, 2.0)
				node.set_meta("geyser", i)
				_views.append(node)
		"tiefschnee":
			box.size = Vector3(2.4, 0.05, 150.0)
			_views.append(_piece(box, Color("aac8dd"), start + 75.0, groomed_lateral(0, half), 0.04, 0.3))
		"schwerkraft":
			var planet := SphereMesh.new()
			planet.radius = 1.6
			planet.height = 3.2
			_views.append(_piece(planet, color, start + float(idea.end - idea.start), well_lateral(0, half) + 2.4, 2.0, 1.8))
		"sandwirbel":
			_views.append(_piece(column, color, start + 50.0, 0.0, 1.5, 0.7))
		"schalter":
			var button := CylinderMesh.new()
			button.top_radius = 0.8
			button.bottom_radius = 0.9
			button.height = 0.12
			_views.append(_piece(button, Color("ff4a5e"), start + 10.0, button_lateral(0, half), 0.06, 1.6))
			box.size = Vector3(3.6, 0.05, 12.0)
			_views.append(_piece(box, color, start + 120.0, 0.0, 0.04, 0.6))
		"kronenbruecke":
			box.size = Vector3(0.12, 0.12, 100.0)
			for side in [-1.0, 1.0]:
				_views.append(_piece(box, color, start + 50.0, side * (half + 0.3), 1.0, 0.6))
		"giesskanne":
			var shadow := CylinderMesh.new()
			shadow.top_radius = 1.6
			shadow.bottom_radius = 1.6
			shadow.height = 0.04
			_views.append(_piece(shadow, Color("1c3550"), start + 50.0, 0.0, 0.05, 0.0))
			_views.append(_piece(sphere, color, start + 50.0, 0.0, 6.0, 1.4))
		"turbinen_sog":
			box.size = Vector3(3.2, 0.05, 34.0)
			for i in range(4):
				_views.append(_piece(box, color, start + 17.5 + i * 35.0, (0.5 if i % 2 == 0 else -0.5) * half, 0.04, 1.0))
		"lavazug":
			box.size = Vector3(2.2, 2.0, 7.0)
			_views.append(_piece(box, color, start + 20.0, 0.6 * half, 1.0, 1.0))
		"blitzableiter":
			for i in range(3):
				var node := _piece(column, color, start + 15.0 + i * 45.0, (-0.5 if i % 2 == 0 else 0.5) * half, 1.5, 1.0)
				node.set_meta("rod", i)
				_views.append(node)
		"gezeiten":
			box.size = Vector3(half * 1.33, 0.05, 140.0)
			_views.append(_piece(box, color, start + 70.0, 0.33 * half, 0.04, 0.5))
		"sternschnuppen":
			for i in range(3):
				_views.append(_piece(sphere, color, start + 15.0 + i * 35.0, star_lateral(i, 0, half), 1.2, 3.0))
		"ueberholhilfe":
			box.size = Vector3(half * 2.0, 0.05, 1.2)
			_views.append(_piece(box, color, start, 0.0, 0.04, 1.4))
			_views.append(_piece(box, color, start + 30.0, 0.0, 0.04, 1.4))
		"lorenkreuzung":
			box.size = Vector3(half * 2.0 + 2.0, 0.08, 0.5)
			_views.append(_piece(box, Color("6b5a48"), start + 50.0, 0.0, 0.05, 0.0))
			box = BoxMesh.new()
			box.size = Vector3(2.2, 1.6, 1.6)
			_views.append(_piece(box, color, start + 50.0, -half - 1.0, 0.9, 0.6))
		"langhals":
			box.size = Vector3(1.6, 0.6, 9.0)
			_views.append(_piece(box, color, start + 40.0, 0.4 * half, 0.3, 0.5))


func _present(t: float, reduced_motion: bool) -> void:
	if _views.is_empty():
		return
	var start: float = float(idea.start)
	var half: float = float(idea.half)
	var lap: int = _last_lap
	match str(idea.kind):
		"leuchtturm":
			_place(_views[0], start + 60.0, sin(TAU * (t + _phase(4.0)) / 4.0) * 0.7 * half, 0.05)
		"gluehwuermchen":
			for i in range(5):
				_place(_views[i], start + 10.0 + i * 30.0, _orb_lateral(i, lap, half), 1.1 + (0.0 if reduced_motion else sin(t * 3.0 + i) * 0.15))
		"wasserfall":
			for node in _views:
				node.visible = int(node.get_meta("lane")) != _open_lane(int(node.get_meta("gate")), lap)
		"neon_code":
			for node in _views:
				var need: bool = int(node.get_meta("lane")) == _pick(4, lap, int(node.get_meta("gate")))
				node.scale = Vector3(1.0, 1.0 if need else 0.25, 1.0)
		"tempelpendel":
			_place(_views[0], start + PENDULUM_AT_M, pendulum_lateral(t, half), 1.4)
		"geysir_folge":
			for node in _views:
				var s: int = geyser_state(int(node.get_meta("geyser")), t)
				node.scale = Vector3(1.0, [0.15, 0.4, 1.6][s], 1.0)
		"tiefschnee":
			_place(_views[0], start + 75.0, groomed_lateral(lap, half), 0.04)
		"schwerkraft":
			_place(_views[0], float(idea.end), well_lateral(lap, half) + signf(well_lateral(lap, half)) * 2.4, 2.0)
		"sandwirbel":
			_place(_views[0], start + 50.0, whirl_lateral(t, half), 1.5)
			if not reduced_motion:
				_views[0].rotate_object_local(Vector3.UP, 0.3)
		"schalter":
			_place(_views[0], start + 10.0, button_lateral(lap, half), 0.06)
		"giesskanne":
			var drop: Dictionary = drop_state(t, half)
			_place(_views[0], start + 50.0, float(drop.lateral), 0.05)
			_place(_views[1], start + 50.0, float(drop.lateral), 0.6 if bool(drop.impact) else 6.0 - fposmod(t + _phase(1.2), 1.2) * 5.5)
		"lavazug":
			var train: float = float(_player.get("train", 20.0))
			_place(_views[0], start + clampf(train, 0.0, float(idea.end) - start), 0.6 * half, 1.0)
		"blitzableiter":
			for node in _views:
				var s: int = lightning_state(int(node.get_meta("rod")), t)
				(node as MeshInstance3D).material_override = _material(Color("fff36a") if s == 2 else (Color.WHITE if s == 1 else Color("5d6aa8")), [0.6, 4.0, 1.6][s])
		"gezeiten":
			var level: int = mini(lap, 2)
			_views[0].scale = Vector3(0.5 if level == 0 else 1.0, 1.0, 1.0)
			_place(_views[0], start + 70.0, (0.66 if level == 0 else 0.33) * half, 0.04)
		"sternschnuppen":
			for i in range(3):
				_place(_views[i], start + 15.0 + i * 35.0, star_lateral(i, lap, half), 1.2)
		"lorenkreuzung":
			var lore: Dictionary = lore_state(t, half)
			_place(_views[1], start + 50.0, float(lore.lateral) if bool(lore.crossing) else -half - 1.0, 0.9)
		"langhals":
			var down: bool = tail_down(t)
			_place(_views[0], start + 40.0, 0.4 * half, 0.3 if down else 1.4)
			_views[0].scale = Vector3(1.0, 1.0 if down else 3.0, 1.0)
