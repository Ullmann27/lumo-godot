extends RefCounted
## Rennregeln (Bot 3): Runden, Pflicht-Gates, Checkpoints, Rücksetzpunkte,
## Ziel und Wertung für beliebig viele Fahrer (Spieler = Fahrer 0).
##
## Fortschritt wird als kumulierte Streckendistanz gemeldet (wie
## kart_island.distance: Runde n beginnt bei n * track_length). Ein Gate zählt
## nur, wenn es (1) das nächste erwartete Gate ist, (2) vorwärts überquert wird,
## (3) innerhalb seiner Breite und (4) ohne unplausiblen Sprung (Teleport). Das
## Ziel zählt erst, wenn alle Pflicht-Gates aller Runden passiert sind.
## Verpasste Gates führen nie zum Festhängen: nach MISSED_GRACE_METERS meldet
## der Regler "respawn_required" mit einem Rücksetzpunkt VOR dem verpassten Gate.
## Ein Rücksetzen setzt nie nach vorne – so bringt Abkürzen keinen Vorteil.
signal gate_passed(racer: int, gate_index: int, lap: int)
signal lap_completed(racer: int, lap: int, lap_time: float)
signal gate_missed(racer: int, gate_index: int, reason: String)
signal respawned(racer: int, distance: float, reason: String)
signal finished(racer: int, place: int, total_time: float)

const REVISION := "rules-v1"
const MISSED_GRACE_METERS := 45.0
const RESPAWN_BEFORE_GATE := 12.0
const TELEPORT_SLACK := 1.35
const TELEPORT_MARGIN := 2.5

var track_length: float
var laps: int
## {"id", "at_m" (rundenlokal, 0 < at_m <= track_length), "half_width",
##  "lateral" (Mitte), "kind": "checkpoint"|"fork"|"finish", "respawn_m", "respawn_lane"}
var gates: Array[Dictionary] = []
var racers: Dictionary = {}
var finish_order: Array[int] = []
## Test-Hook für Bot 4: jedes Regelereignis in Reihenfolge.
var events_log: Array[Dictionary] = []
var log_limit := 20000


func _init(length_m: float, lap_count: int, gate_list: Array[Dictionary]) -> void:
	track_length = length_m
	laps = maxi(1, lap_count)
	gates = gate_list.duplicate(true)
	gates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.at_m) < float(b.at_m))
	assert(not gates.is_empty() and is_equal_approx(float(gates[-1].at_m), track_length))


## Gleichmäßige Pflicht-Gates (kompatibel zu den bisherigen 8 Checkpoints).
static func even_gates(length_m: float, count: int, half_width: float) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for k in count:
		var at := length_m * float(k + 1) / float(count)
		result.append({"id": "cp%d" % (k + 1), "at_m": at, "half_width": half_width, "lateral": 0.0,
			"kind": "finish" if k == count - 1 else "checkpoint",
			"respawn_m": maxf(0.0, at - RESPAWN_BEFORE_GATE) if k < count - 1 else at - RESPAWN_BEFORE_GATE,
			"respawn_lane": 0.0})
	return result


## Portal-Gates aus dem Ereignisplan (Bot 1): ein Pflicht-Gate kurz NACH jeder
## Abzweigung (alle Routen laufen dort wieder zusammen) und nach jedem Weltportal,
## plus 8 gleichmäßige Grund-Gates. So kann keine Route ein Gate auslassen,
## und Abkürzungen gibt es nur über autorisierte Routen.
static func portal_gates(events: Array, length_m: float, half_width: float) -> Array[Dictionary]:
	var result := even_gates(length_m, 8, half_width)
	var taken := {}
	for gate in result:
		taken[int(round(float(gate.at_m)))] = true
	for event in events:
		var kind := str(event.get("kind", ""))
		if not kind in ["fork", "portal"]:
			continue
		# Portalbogen = Gate genau am Bogen; Abzweigung = Gate an der Zusammenführung.
		var at := float(event.at_m) + (60.0 if kind == "fork" else 0.0)
		if at <= 0.0 or at >= length_m or taken.has(int(round(at))):
			continue
		taken[int(round(at))] = true
		result.append({"id": "%s_gate" % str(event.id), "at_m": at, "half_width": half_width,
			"lateral": 0.0, "kind": kind, "respawn_m": float(event.at_m) - 25.0, "respawn_lane": 0.0})
	return result


## trusted = KI-Fahrer des Spiels: deren Fortschritt kommt aus der eigenen,
## bereits teleportgeschützten Fahrlogik (inkl. Wolken-Rettung über Lücken).
## Für sie gilt nur die Gate-Reihenfolge; so kann die KI nie festhängen.
func add_racer(id: int, start_distance: float = 0.0, trusted: bool = false) -> void:
	racers[id] = {
		"trusted": trusted, "max_step": 0.0,
		"next": 0, "distance": start_distance, "lap_started": 0.0, "lap_times": [],
		"missed": -1, "missed_reason": "", "respawns": 0, "rejected": 0,
		"finished": false, "finish_time": 0.0, "place": 0, "gates_passed": 0,
	}


func total_gates() -> int:
	return gates.size() * laps


## Kumulierte Position des Gates mit globalem Index g (über alle Runden).
func gate_distance(g: int) -> float:
	return float(g / gates.size()) * track_length + float(gates[g % gates.size()].at_m)


## Ein Physik-Tick eines Fahrers. Rückgabe: {"passed": [...], "lap": int,
## "finished": bool, "respawn_required": bool, "respawn": Dictionary}
func advance(id: int, new_distance: float, lane: float, delta: float, max_speed: float, time: float) -> Dictionary:
	var r: Dictionary = racers[id]
	var out := {"passed": [], "lap": -1, "finished": false, "respawn_required": false, "respawn": {}}
	var before: float = r.distance
	r.distance = new_distance
	if r.finished:
		return out
	if r.missed >= 0 and new_distance < gate_distance(r.missed):
		# Selbst zurückgefahren: das verpasste Gate darf regulär passiert werden.
		r.missed = -1
		r.missed_reason = ""
		_log(time, id, "rearmed", {"index": r.next})
	var step := new_distance - before
	r.max_step = maxf(float(r.max_step), step)
	if bool(r.trusted):
		while r.next < total_gates() and new_distance >= gate_distance(r.next):
			_pass(r, id, time, out)
		return out
	var allowed := maxf(0.0, max_speed) * maxf(delta, 0.0) * TELEPORT_SLACK + TELEPORT_MARGIN
	if step > allowed:
		# Unplausibler Vorwärtssprung: zählt keine Gates (kein Teleport-Vorteil).
		# Sofort zurück an den letzten plausiblen Punkt: Sprünge bringen nie Vorteil.
		r.rejected += 1
		_log(time, id, "rejected", {"step": step, "allowed": allowed})
		var back := respawn_point(id)
		back.distance = minf(float(back.distance), before) if r.missed >= 0 else before
		out.respawn_required = true
		out.respawn = back
		return out
	while r.next < total_gates() and r.missed < 0:
		var gd := gate_distance(r.next)
		if not (before < gd and new_distance >= gd):
			break
		var gate: Dictionary = gates[r.next % gates.size()]
		if absf(lane - float(gate.lateral)) > float(gate.half_width):
			r.missed = r.next
			r.missed_reason = "outside"
			emit_signal("gate_missed", id, r.next, "outside")
			_log(time, id, "missed", {"gate": str(gate.id), "index": r.next, "lane": lane})
			break
		_pass(r, id, time, out)
	_check_missed(r, id, time, out)
	return out


func _pass(r: Dictionary, id: int, time: float, out: Dictionary) -> void:
	var g: int = r.next
	r.next += 1
	r.gates_passed += 1
	var lap := g / gates.size() + 1
	out.passed.append(g)
	emit_signal("gate_passed", id, g, lap)
	_log(time, id, "gate", {"gate": str(gates[g % gates.size()].id), "index": g, "lap": lap})
	if r.next % gates.size() == 0:
		var lap_time: float = time - float(r.lap_started)
		r.lap_times.append(lap_time)
		r.lap_started = time
		out.lap = lap
		emit_signal("lap_completed", id, lap, lap_time)
		_log(time, id, "lap", {"lap": lap, "lap_time": lap_time})
	if r.next >= total_gates():
		r.finished = true
		r.finish_time = time
		finish_order.append(id)
		r.place = finish_order.size()
		out.finished = true
		emit_signal("finished", id, r.place, time)
		_log(time, id, "finish", {"place": r.place, "time": time})


func _check_missed(r: Dictionary, id: int, time: float, out: Dictionary) -> void:
	if r.finished or r.next >= total_gates():
		return
	var gd := gate_distance(r.next)
	if r.missed < 0 and r.distance > gd + MISSED_GRACE_METERS:
		# Gate übersprungen (z. B. Abkürzung neben der Strecke oder Sprung).
		r.missed = r.next
		r.missed_reason = "skipped"
		emit_signal("gate_missed", id, r.next, "skipped")
		_log(time, id, "missed", {"gate": str(gates[r.next % gates.size()].id), "index": r.next, "reason": "skipped"})
	if r.missed >= 0 and r.distance > gd + MISSED_GRACE_METERS:
		out.respawn_required = true
		out.respawn = respawn_point(id)


## Sicherer Rücksetzpunkt: vor dem nächsten erwarteten Gate, nie davor zurück
## hinter das letzte passierte Gate, nie nach vorne.
func respawn_point(id: int) -> Dictionary:
	var r: Dictionary = racers[id]
	var g: int = mini(r.next, total_gates() - 1)
	var gate: Dictionary = gates[g % gates.size()]
	var lap_origin := float(g / gates.size()) * track_length
	var floor_d := gate_distance(r.next - 1) + 0.5 if r.next > 0 else -INF
	var target := lap_origin + float(gate.get("respawn_m", float(gate.at_m) - RESPAWN_BEFORE_GATE))
	target = clampf(target, floor_d, gate_distance(g) - 1.0)
	return {"distance": minf(target, r.distance), "lane": float(gate.get("respawn_lane", 0.0)), "gate": g}


## Wird vom Spiel nach dem tatsächlichen Rücksetzen aufgerufen.
func notify_respawn(id: int, distance: float, reason: String, time: float) -> void:
	var r: Dictionary = racers[id]
	r.distance = distance
	r.respawns += 1
	if r.missed >= 0 and distance < gate_distance(r.missed):
		r.missed = -1
		r.missed_reason = ""
	emit_signal("respawned", id, distance, reason)
	_log(time, id, "respawn", {"distance": distance, "reason": reason})


func current_lap(id: int) -> int:
	return mini(laps, int(racers[id].next) / gates.size() + 1)


func is_finished(id: int) -> bool:
	return bool(racers[id].finished)


## Wertung: Ziel-Reihenfolge, dann passierte Gates, dann Distanz.
func standings() -> Array[int]:
	var ids: Array[int] = []
	for id in racers:
		ids.append(int(id))
	ids.sort_custom(func(a: int, b: int) -> bool:
		var ra: Dictionary = racers[a]
		var rb: Dictionary = racers[b]
		if ra.finished != rb.finished:
			return ra.finished
		if ra.finished:
			return int(ra.place) < int(rb.place)
		if int(ra.next) != int(rb.next):
			return int(ra.next) > int(rb.next)
		return float(ra.distance) > float(rb.distance))
	return ids


## Test-Hook-Schnappschuss (Bot 4).
func snapshot() -> Dictionary:
	var per := {}
	for id in racers:
		var r: Dictionary = racers[id]
		per[id] = {"lap": current_lap(id), "gates_passed": r.gates_passed, "next_gate": r.next,
			"missed_gate": r.missed, "respawns": r.respawns, "rejected_jumps": r.rejected, "max_step_m": snappedf(float(r.max_step), 0.001),
			"finished": r.finished, "place": r.place, "lap_times": r.lap_times.duplicate()}
	return {"revision": REVISION, "laps": laps, "gates_per_lap": gates.size(),
		"finish_order": finish_order.duplicate(), "racers": per}


func _log(time: float, id: int, type: String, data: Dictionary) -> void:
	if events_log.size() >= log_limit:
		return
	data["t"] = snappedf(time, 0.001)
	data["racer"] = id
	data["type"] = type
	events_log.append(data)
