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
## Lava-Express: startet 12 m vor dem Kart und fährt 42 m/s (gemessene Kart-Tempi 38–48 m/s),
## damit schnelle wie langsamere Karts einige Zehntel im Windschatten fahren können.
const TRAIN_START_GAP_M: float = 12.0
const TRAIN_SPEED_MPS: float = 42.0
## Windwerk: zwei Luftbänder à 70 m (bei ~45 m/s rund 1,5 s je Band).
const WIND_BAND_M: float = 70.0
## Halbe Breite des Original-Baumstamms (log.glb, 4,06 m) plus etwas Kart-Rand.
const PENDULUM_HALF_M: float = 1.4
## Echter Pendel-Takt einer ~11 m langen Aufhängung (T = 2π·√(L/g) ≈ 6,6 s; hier 6,0 s).
const PENDULUM_PERIOD_S: float = 6.0
const PENDULUM_HALF_LEN_M: float = 3.0
## Aufhängung: Tempelbogen (arch.glb) in Maßstab 2,4 (Öffnung ≈ 11 m, Pfeiler außerhalb der Fahrbahn).
const ARCH_SCALE: float = 2.4
const PENDULUM_PIVOT_H: float = 12.0
const PENDULUM_LOG_H: float = 0.95
## Lava-Express: Länge Lok + 2 Wagen, Breite der Lok (Original-Maße aus den GLB).
const TRAIN_LEN_M: float = 24.9
const TRAIN_HALF_W_M: float = 1.45
const KART_HALF_W_M: float = 0.9
## Meldungs-Vorrang: eine Warnung bleibt kurz stehen, fremde Meldungen warten.
const WARNING_HOLD_S: float = 2.2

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
var _held_text: String = ""
var _hold_left: float = 0.0
var _pending_text: String = ""
var _own_text: String = ""


func setup(race_world, geometry_only: bool = false, include_unready: bool = false) -> void:
	world = race_world
	plan = IDEAS.plan(world, include_unready)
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
	# Körperkontakt: spürbar abbremsen (Tempo und Rollgeschwindigkeit zugleich), nie stoppen.
	if not flying and float(result.speed_mul) < 1.0:
		game.speed *= float(result.speed_mul)
		game.physical_velocity *= float(result.speed_mul)
	if not flying and float(result.speed_cap) > 0.0 and absf(game.speed) > float(result.speed_cap):
		var ratio: float = float(result.speed_cap) / absf(game.speed)
		game.speed *= ratio
		game.physical_velocity *= ratio
	if float(result.boost) > 0.0:
		game._award_boost("track_idea", float(result.boost), str(result.text))
	if float(result.shield) > 0.0:
		game.shield_time = maxf(game.shield_time, float(result.shield))
	_message_priority(game, result, delta)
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


## Meldungs-Vorrang (nur Strecken-Ideen, kein Eingriff in fremde Dateien): Die Warnung der Idee
## bleibt WARNING_HOLD_S stehen. Schreibt in dieser Zeit ein anderes System eine Meldung
## (z. B. Lasso), wird sie gemerkt und danach angezeigt. Ereignis-Texte der Idee (Treffer,
## Fortschritt, Belohnung) ersetzen die Warnung sofort.
func _message_priority(game, result: Dictionary, delta: float) -> void:
	var text: String = str(result.text)
	var is_warning: bool = bool(result.warned)
	if not text.is_empty() and float(result.boost) <= 0.0:
		game.message.text = text
		_own_text = text
		if is_warning and str(result.event).is_empty():
			_held_text = text
			_hold_left = WARNING_HOLD_S
			_pending_text = ""
		else:
			_hold_left = 0.0
			_pending_text = ""
		return
	if _hold_left > 0.0:
		_hold_left -= delta
		if game.message.text != _held_text:
			_pending_text = str(game.message.text)
			game.message.text = _held_text
		if _hold_left <= 0.0 and not _pending_text.is_empty():
			game.message.text = _pending_text
			_pending_text = ""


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
	var out := {"factor": 1.0, "boost": 0.0, "shield": 0.0, "push": 0.0, "impulse": 0.0, "speed_mul": 1.0, "speed_cap": 0.0,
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
			# Körperkontakt mit dem schwingenden Baumstamm (4 m lang, quer zur Fahrt schwingend).
			var px: float = x - PENDULUM_AT_M
			var in_zone: bool = absf(px) <= PENDULUM_HALF_LEN_M
			var log_at: float = pendulum_lateral(t, half)
			if in_zone:
				state["pend_seen"] = true
				if absf(lateral - log_at) < PENDULUM_HALF_M and float(state.get("cooldown", 0.0)) <= 0.0 and not bool(state.get("pend_hit", false)):
					state["cooldown"] = 1.5
					state["pend_hit"] = true
					out.impulse = (1.0 if lateral >= log_at else -1.0) * 3.0
					out.speed_mul = 0.9
					_hit(out, state, protected, 0.75, 0.6, "Vom Pendel gestreift! Warte auf die Lücke.")
			elif px > PENDULUM_HALF_LEN_M and bool(state.get("pend_seen", false)) and not bool(state.get("pend_done", false)):
				state["pend_done"] = true
				if not bool(state.get("pend_hit", false)):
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
				var band: float = (0.5 if floori(x / WIND_BAND_M) % 2 == 0 else -0.5) * half
				var charge: float = float(state.get("charge", 0.0))
				if absf(lateral - band) < 1.6:
					charge += dd / 50.0
				else:
					charge = maxf(0.0, charge - dd / 150.0)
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
				state["train"] = TRAIN_START_GAP_M
			if inside and state.has("train"):
				state["train"] = float(state.train) + TRAIN_SPEED_MPS * delta
				var gap: float = float(state.train) - x
				var lane_line: float = 0.6 * half
				var tail_x: float = float(state.train) - 0.3
				var in_lane: bool = absf(lateral - lane_line) < TRAIN_HALF_W_M + KART_HALF_W_M
				if in_lane and x >= tail_x - 1.2 and x <= tail_x + TRAIN_LEN_M and float(state.get("cooldown", 0.0)) <= 0.0:
					# Körperkontakt: von hinten aufgelaufen = Tempo auf Zugtempo gedrückt; seitlich
					# in den Zug gefahren = zur Seite weggeschoben. Nie hindurch, nie Stillstand.
					state["cooldown"] = 1.0
					if x < tail_x + 1.0:
						out.speed_cap = TRAIN_SPEED_MPS - 4.0
						out.speed_mul = 0.9
						_hit(out, state, protected, 0.8, 0.5, "Aufgefahren! Weich nach links aus.")
					else:
						out.impulse = (1.0 if lateral >= lane_line else -1.0) * 4.5
						out.speed_mul = 0.88
						_hit(out, state, protected, 0.8, 0.5, "Vom Lava-Express gestreift!")
				elif in_lane and gap > 3.0 and gap < 18.0:
					state["draft"] = float(state.get("draft", 0.0)) + delta
					if float(state.draft) >= 0.6 and not bool(state.get("done", false)):
						state["done"] = true
						_reward(out, 0.6, "Windschatten vom Lava-Express · Turbo!")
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
			# Körperkontakt: die Lore ist ca. 2,8 m lang und 2,2 m breit (Original-GLB × 1,2).
			var lx: float = x - 50.0
			var lore: Dictionary = lore_state(t, half)
			if absf(lx) <= 2.0 and bool(lore.crossing):
				state["lore_seen"] = true
				if absf(lateral - float(lore.lateral)) < 2.3 and float(state.get("cooldown", 0.0)) <= 0.0 and not bool(state.get("lore_hit", false)):
					state["cooldown"] = 1.5
					state["lore_hit"] = true
					out.impulse = (1.0 if lateral >= float(lore.lateral) else -1.0) * 3.5
					out.speed_mul = 0.9
					_hit(out, state, protected, 0.75, 0.7, "Lore! Bei der Glocke warten oder vorbei.")
			elif lx > 2.0 and not bool(state.get("lore_done", false)):
				state["lore_done"] = true
				if not bool(state.get("lore_hit", false)):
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
	return sin(TAU * (t + _phase(PENDULUM_PERIOD_S)) / PENDULUM_PERIOD_S) * 0.75 * half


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
			return {"kind": "pendel", "hazard_lateral": pendulum_lateral(t, half), "half_width": PENDULUM_HALF_M}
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
## Nur hochwertige Original-Modelle aus assets/ (Pfade in IDEAS[...].assets). Das Warnschild
## folgt dem Stil der vorhandenen Strecken-Warnschilder (kart_track_pieces.gd).

func _material(color: Color, energy: float = 1.2) -> StandardMaterial3D:
	var key: String = color.to_html() + str(energy)
	if _materials.has(key):
		return _materials[key]
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	if energy > 0.0:
		material.emission_enabled = true
		material.emission = color
		material.emission_energy_multiplier = energy
	_materials[key] = material
	return material


func _place(node: Node3D, distance: float, lateral: float, height: float, yaw: float = 0.0, scale_by: float = 1.0) -> void:
	var basis: Basis = world.frame(distance)
	if yaw != 0.0:
		basis = basis * Basis(Vector3.UP, yaw)
	node.transform = Transform3D(basis.scaled_local(Vector3.ONE * scale_by), world.position_at(distance, lateral) + basis.y * height)


func _model(path: String, distance: float, lateral: float, height: float, yaw: float = 0.0, scale_by: float = 1.0) -> Node3D:
	var scene: PackedScene = load(path)
	var node: Node3D = scene.instantiate()
	add_child(node)
	_place(node, distance, lateral, height, yaw, scale_by)
	node.set_meta("track_idea_asset", path)
	return node


func _asset(index: int) -> String:
	var assets: Array = idea.get("assets", [])
	return str(assets[mini(index, assets.size() - 1)])


func _build_views() -> void:
	var start: float = float(idea.start)
	var half: float = float(idea.half)
	var color: Color = idea.color
	_sign = Node3D.new()
	_sign.name = "TrackIdeaWarning"
	add_child(_sign)
	_build_sign(_sign, float(idea.warning_at), half + 1.6, str(idea.warn), color)
	var low: bool = bool(world.low_detail)
	match str(idea.kind):
		"kristall_echo":
			# Kristalltürme an beiden Wänden; sie „klingen“ (leuchten), wenn man nah vorbeifährt.
			for i in range(6):
				for side in [-1.0, 1.0]:
					var node := _model(_asset(1 if low else 0), start + 9.0 + i * 18.0, side * (half + 1.4), 0.0, side * 0.6 + i * 0.4, 0.9)
					node.set_meta("echo_index", i)
					_views.append(node)
		"tempelpendel":
			# Aufhängung: Tempelbogen (Original-Ruine) über der Fahrbahn; an seiner Unterseite
			# hängen zwei Lianen, daran der Baumstamm. Der ganze Aufbau pendelt um den Bogen-Scheitel.
			_model(_asset(2), start + PENDULUM_AT_M, 0.0, 0.0, 0.0, ARCH_SCALE)
			var pendulum := Node3D.new()
			pendulum.name = "TempelPendel"
			add_child(pendulum)
			var length: float = PENDULUM_PIVOT_H - PENDULUM_LOG_H
			for zz in [-1.2, 1.2]:
				var vine: Node3D = load(_asset(1)).instantiate()
				vine.position = Vector3(0, 0, zz)
				vine.scale = Vector3(1.0, length / 9.31, 1.0)
				pendulum.add_child(vine)
			var log_node: Node3D = load(_asset(0)).instantiate()
			log_node.position = Vector3(0, -length, 0)
			log_node.rotation.y = PI * 0.5
			pendulum.add_child(log_node)
			_place(pendulum, start + PENDULUM_AT_M, 0.0, PENDULUM_PIVOT_H)
			_views.append(pendulum)
		"lavazug":
			var train := Node3D.new()
			train.name = "LavaExpress"
			add_child(train)
			var loco: Node3D = load(_asset(0)).instantiate()
			loco.position = Vector3(0, 0, -20.0)
			train.add_child(loco)
			for k in range(2):
				var wagon: Node3D = load(_asset(1)).instantiate()
				wagon.position = Vector3(0, 0, -11.5 + float(k) * 8.0)
				train.add_child(wagon)
			_place(train, start, 0.6 * half, 0.0)
			train.visible = false
			_views.append(train)
		"blitzableiter":
			for i in range(3):
				var node := _model(_asset(0), start + 15.0 + i * 45.0, (-0.5 if i % 2 == 0 else 0.5) * half, 0.0, 0.0, 0.55)
				node.set_meta("rod", i)
				var flash := OmniLight3D.new()
				flash.position = Vector3(0, 7.0, 0)
				flash.omni_range = 9.0
				flash.light_color = Color("fff7c2")
				flash.light_energy = 0.0
				node.add_child(flash)
				node.set_meta("flash", flash)
				_views.append(node)
		"turbinen_sog":
			for i in range(2):
				var side: float = 1.0 if i % 2 == 0 else -1.0
				for k in range(2):
					_views.append(_model(_asset(0), start + WIND_BAND_M * float(i) + 15.0 + 40.0 * float(k), side * (half + 6.5), 0.0, PI * 0.5, 0.55))
		"lorenkreuzung":
			# Gleis quer über die Fahrbahn aus dem Original-Schienenstück (rail.glb), zwei Stränge.
			var tile: float = 0.4
			var count: int = ceili((2.0 * half + 4.0) / tile)
			for rail_z in [-0.9, 0.9]:
				for i in range(count):
					var piece: Node3D = load(_asset(1)).instantiate()
					add_child(piece)
					var basis: Basis = world.frame(start + 50.0)
					var lat: float = -half - 2.0 + (float(i) + 0.5) * tile
					piece.transform = Transform3D(basis.scaled_local(Vector3(tile, 0.3, tile)), world.position_at(start + 50.0 + rail_z, lat) + basis.y * 0.15)
			_views.append(_model(_asset(0), start + 50.0, -half - 2.0, 0.3, PI * 0.5, 1.2))
		"ueberholhilfe":
			var second := Node3D.new()
			add_child(second)
			_build_sign(second, start + 30.0, half + 1.6, "ÜBERHOL-ZONE\nEnde der Messung", color)
			_views.append(second)


func _build_sign(root: Node3D, distance: float, lateral: float, text: String, color: Color) -> void:
	_place(root, distance, lateral, 0.0)
	var post := MeshInstance3D.new()
	var post_mesh := BoxMesh.new()
	post_mesh.size = Vector3(0.16, 2.8, 0.16)
	post.mesh = post_mesh
	post.position = Vector3(0, 1.4, 0)
	post.material_override = _material(Color("dfe6ee"), 0.0)
	root.add_child(post)
	var board := MeshInstance3D.new()
	var board_mesh := BoxMesh.new()
	board_mesh.size = Vector3(2.4, 1.3, 0.08)
	board.mesh = board_mesh
	board.position = Vector3(0, 3.1, 0)
	board.material_override = _material(color, 0.6)
	root.add_child(board)
	var inner := MeshInstance3D.new()
	var inner_mesh := BoxMesh.new()
	inner_mesh.size = Vector3(2.2, 1.1, 0.04)
	inner.mesh = inner_mesh
	inner.position = Vector3(0, 3.1, 0.05)
	inner.material_override = _material(Color("1b2333"), 0.0)
	root.add_child(inner)
	var label := Label3D.new()
	label.text = text
	label.font_size = 44
	label.outline_size = 3
	label.pixel_size = 0.0085
	label.position = Vector3(0, 3.1, 0.09)
	root.add_child(label)


func _present(t: float, reduced_motion: bool) -> void:
	if _views.is_empty():
		return
	var start: float = float(idea.start)
	var half: float = float(idea.half)
	match str(idea.kind):
		"kristall_echo":
			var rings: int = int(_player.get("rings", 0))
			for node in _views:
				var lit: bool = int(node.get_meta("echo_index")) < rings + 2 and int(_player.get("rings", 0)) > 0
				node.scale = Vector3.ONE * (0.9 * (1.08 if lit and not reduced_motion and fmod(t, 0.5) < 0.25 else 1.0))
		"tempelpendel":
			# Echtes Pendel: Querlage des Stamms = L·sin(θ), der Aufbau neigt sich um den Scheitel.
			var lateral: float = pendulum_lateral(t, half)
			var length: float = PENDULUM_PIVOT_H - PENDULUM_LOG_H
			var theta: float = asin(clampf(lateral / length, -0.95, 0.95))
			var basis: Basis = world.frame(start + PENDULUM_AT_M)
			var pivot: Vector3 = world.position_at(start + PENDULUM_AT_M, 0.0) + basis.y * PENDULUM_PIVOT_H
			# Stamm hängt bei θ: Basis um die Fahrtrichtung (−z) drehen.
			_views[0].transform = Transform3D(basis * Basis(Vector3(0, 0, 1), -theta), pivot)
		"lavazug":
			var train: float = float(_player.get("train", -1.0)) if _player.get("lap", -1) == _last_lap else -1.0
			_views[0].visible = train >= 0.0 and train < float(idea.end) - start + 25.0
			if _views[0].visible:
				_place(_views[0], start + train, 0.6 * half, 0.0)
		"blitzableiter":
			for node in _views:
				var s: int = lightning_state(int(node.get_meta("rod")), t)
				var flash: OmniLight3D = node.get_meta("flash")
				flash.light_energy = [0.4, 6.0, 1.6][s] if not reduced_motion else [0.3, 2.0, 1.2][s]
		"lorenkreuzung":
			var lore: Dictionary = lore_state(t, half)
			_place(_views[0], start + 50.0, float(lore.lateral) if bool(lore.crossing) else -half - 2.0, 0.3, PI * 0.5, 1.2)
