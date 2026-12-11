extends SceneTree
## Bot 3: Regel- und KI-Pfad-Prüfung mit kinematischem Fahrmodell (KEINE echte
## Fahrphysik, kein Bild). Prüft Wertung, Gate-Reihenfolge, Abkürzungsversuche,
## Respawn, niedriges Profil und Seed-Reproduzierbarkeit über 3 Runden.
const REG = preload("res://scripts/games/kart_rules/race_regulator.gd")
const FIELD = preload("res://scripts/games/kart_rules/race_field.gd")
const SEED = preload("res://scripts/games/kart_rules/race_seed.gd")
const AI = preload("res://scripts/games/kart_rules/ai_route.gd")
const PLAN = preload("res://scripts/games/kart_portal/portal_event_plan.gd")
const LENGTH := 4000.0
const HALF := 7.8
var issues: PackedStringArray = []
var checks := 0


func _initialize() -> void:
	call_deferred("_run")


func _req(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		issues.append(label)


## cheat: {} | {"racer": id, "type": "teleport"|"offroad", "lap": n, "at": m}
func simulate(race_seed: int, profile: String, dt: float, cheat: Dictionary = {}) -> Dictionary:
	var drivers := FIELD.driver_count("grand_prix", profile, "race")
	var portal_seed := SEED.portal_event_seed(race_seed, "race")
	var plans: Array = []
	for lap in range(1, 4):
		plans.append(PLAN.events_for_lap(lap, portal_seed))
	var reg = REG.new(LENGTH, 3, REG.portal_gates(plans[0], LENGTH, HALF))
	var grid := FIELD.grid(drivers - 1, 14.0)
	var st: Array[Dictionary] = []
	for i in drivers:
		var start: float = 0.0 if i == 0 else float(grid[i - 1].distance)
		var lane: float = 0.0 if i == 0 else float(grid[i - 1].lane)
		var skill := clampf(0.35 + 0.05 * float((SEED.sub_seed(race_seed, "ai-skill|%d" % i)) % 12), 0.3, 0.95)
		st.append({"d": start, "lane": lane, "v": 0.0, "skill": skill, "home": 0.0 if i == 0 else FIELD.home_lane(i - 1, drivers - 1, 14.0), "hits": 0, "routes": [], "done_cheat": false})
		reg.add_racer(i, start)
	var t := 0.0
	var max_step_ratio := 0.0
	var hazard_hits_after_warning := 0
	var respawn_forward := 0
	var finish_before_all_gates := 0
	var seen_hit := {}
	while t < 2400.0:
		t += dt
		var all_done := true
		for i in drivers:
			var s: Dictionary = st[i]
			if reg.is_finished(i):
				continue
			all_done = false
			var lap: int = clampi(int(floor(float(s.d) / LENGTH)) + 1, 1, 3)
			var local: float = fposmod(float(s.d), LENGTH) if float(s.d) >= 0.0 else float(s.d)
			var p: Dictionary = AI.plan(plans[lap - 1], local, s.home, i, s.skill, race_seed)
			var route_key := "%d:%s=%s" % [lap, p.event, p.route]
			if not str(p.route).is_empty() and not s.routes.has(route_key):
				s.routes.append(route_key)
			var top: float = 21.0 + 7.0 * float(s.skill)
			s.v = move_toward(s.v, maxf(top, float(p.min_speed)), 9.0 * dt)
			s.lane = AI.steer_lane(s.lane, float(p.lane), dt)
			var before: float = s.d
			var after: float = AI.clamp_progress(before, before + s.v * dt, s.v, dt)
			# Cheat-Szenarien (Abkürzungsversuche)
			if not cheat.is_empty() and int(cheat.racer) == i and not s.done_cheat and lap == int(cheat.lap) and local >= float(cheat.at):
				s.done_cheat = true
				if cheat.type == "teleport":
					after = before + 300.0
				elif cheat.type == "offroad":
					s.lane = 12.0  # neben der Straße durchs Gate
			max_step_ratio = maxf(max_step_ratio, (after - before) / maxf(0.001, s.v * dt + 0.05))
			s.d = after
			# Gefahr in gesperrter Spur am Ereignis?
			for e in plans[lap - 1]:
				var mask := int(e.blocked_lanes)
				if mask != 0 and absf(fposmod(s.d, LENGTH) - float(e.at_m)) < 3.0 and AI.lane_blocked(s.lane, mask):
					var key := "%d|%d|%s" % [i, lap, e.id]
					if not seen_hit.has(key):
						seen_hit[key] = true
						s.hits += 1
						hazard_hits_after_warning += 1
						s.v *= 0.5
			var res: Dictionary = reg.advance(i, s.d, s.lane, dt, top * 1.2 if s.done_cheat == false or cheat.get("type") != "teleport" else top * 1.2, t)
			if bool(res.finished) and int(reg.racers[i].gates_passed) != reg.total_gates():
				finish_before_all_gates += 1
			if bool(res.respawn_required):
				var rp: Dictionary = res.respawn
				if float(rp.distance) > s.d:
					respawn_forward += 1
				s.d = float(rp.distance)
				s.lane = float(rp.lane)
				s.v = 0.0
				reg.notify_respawn(i, s.d, "missed_gate", t)
			if cheat.get("type") == "offroad" and int(cheat.racer) == i and s.done_cheat and absf(s.lane) > 8.0:
				s.lane = move_toward(s.lane, 0.0, 4.5 * dt) if fposmod(s.d, LENGTH) > float(cheat.at) + 2.0 else s.lane
		if all_done:
			break
	var snap: Dictionary = reg.snapshot()
	var routes := []
	for i in drivers:
		routes.append(st[i].routes)
	return {"reg": reg, "snap": snap, "time": t, "drivers": drivers, "max_step_ratio": max_step_ratio,
		"hazard_hits": hazard_hits_after_warning, "respawn_forward": respawn_forward,
		"finish_early": finish_before_all_gates, "routes": routes, "log_hash": JSON.stringify(reg.events_log).sha256_text(),
		"plan_hash": JSON.stringify(plans).sha256_text()}


func _run() -> void:
	var dt60 := 1.0 / 60.0
	# 1) 12 Fahrer, 3 Runden, hohes Profil
	var a := simulate(20261208, "high", dt60)
	var snap: Dictionary = a.snap
	_req(a.drivers == 12, "high profile has 12 drivers")
	# A cup keeps six drivers on every round, Portal-Expedition included, because
	# cup standings and CUP_POINTS cover exactly six places.
	for cup_profile in ["low", "medium", "high", "ultra"]:
		_req(FIELD.driver_count("grand_prix", cup_profile, "cup") == FIELD.CLASSIC_DRIVERS,
			"cup keeps the classic six-driver field on %s" % cup_profile)
	_req(snap.finish_order.size() == 12, "all 12 finish (got %d)" % snap.finish_order.size())
	var total: int = a.reg.total_gates()
	for id in snap.racers:
		var r: Dictionary = snap.racers[id]
		_req(r.gates_passed == total and r.lap_times.size() == 3, "racer %d: all %d gates, 3 laps" % [id, total])
		_req(r.respawns == 0 and r.rejected_jumps == 0, "racer %d clean race" % id)
	_req(a.reg.standings() == snap.finish_order, "standings == finish order")
	_req(a.hazard_hits == 0, "AI hit %d warned hazards" % a.hazard_hits)
	_req(a.max_step_ratio <= 1.06, "no AI progress jump (ratio %.3f)" % a.max_step_ratio)
	_req(a.finish_early == 0, "no finish before all gates")
	# Gate-Reihenfolge im Log streng aufsteigend je Fahrer
	var last := {}
	var order_ok := true
	for e in a.reg.events_log:
		if e.type == "gate":
			if int(e.index) != int(last.get(e.racer, -1)) + 1:
				order_ok = false
			last[e.racer] = int(e.index)
	_req(order_ok, "gates strictly in order")
	# 2) Seed-Reproduzierbarkeit
	var b := simulate(20261208, "high", dt60)
	_req(a.log_hash == b.log_hash and a.plan_hash == b.plan_hash, "same seed -> identical rule log")
	var c := simulate(7, "high", dt60)
	_req(a.plan_hash != c.plan_hash, "other seed -> other portal plan")
	_req(SEED.portal_event_seed(1, "time_trial") == SEED.portal_event_seed(99, "time_trial"), "time trial fixed schedule")
	_req(SEED.seed_from_descriptor(SEED.descriptor(20261208, "race")) == 20261208, "descriptor round trip")
	# 3) Niedriges Profil, 30 Hz: dasselbe Rennen sauber
	var low := simulate(20261208, "low", 1.0 / 30.0)
	_req(low.drivers == 6 and low.snap.finish_order.size() == 6, "low profile: 6 drivers all finish")
	for id in low.snap.racers:
		_req(low.snap.racers[id].gates_passed == total, "low racer %d all gates" % id)
	var same_routes := true
	for i in 6:
		if low.routes[i] != a.routes[i]:
			same_routes = false
	_req(same_routes, "low profile: identical AI route choices for shared drivers")
	_req(low.plan_hash == a.plan_hash, "low profile: identical portal plan")
	# 4) Abkürzung per Teleport (Fahrer 0, Runde 2)
	var tp := simulate(20261208, "high", dt60, {"racer": 0, "type": "teleport", "lap": 2, "at": 1000.0})
	var r0: Dictionary = tp.snap.racers[0]
	_req(r0.rejected_jumps >= 1 and r0.respawns >= 1, "teleport rejected and respawned")
	_req(r0.gates_passed == total and r0.finished, "teleporter still finishes legally")
	_req(float(tp.reg.racers[0].finish_time) >= float(a.reg.racers[0].finish_time) - 0.01, "teleport gives no time advantage (%.2f vs %.2f)" % [tp.reg.racers[0].finish_time, a.reg.racers[0].finish_time])
	_req(tp.respawn_forward == 0, "respawn never forward")
	# 5) Off-road durchs Gate (Fahrer 0, Runde 3 kurz vor dem Ziel-Gate 4000)
	var off := simulate(20261208, "high", dt60, {"racer": 0, "type": "offroad", "lap": 3, "at": 3995.0})
	var o0: Dictionary = off.snap.racers[0]
	_req(o0.finished and o0.gates_passed == total and o0.respawns >= 1, "offroad finish-line cut: respawn, then legal finish")
	_req(float(off.reg.racers[0].finish_time) > float(a.reg.racers[0].finish_time), "offroad cut is slower")
	_req(off.finish_early == 0, "no finish before all gates (offroad)")
	print("[KartRules] checks %d; high: %d finished, %.1f s, gates/lap %d; low: %d finished; teleport: rejected %d respawns %d; offroad respawns %d; failures %d" % [
		checks, snap.finish_order.size(), a.time, a.reg.gates.size(), low.snap.finish_order.size(), r0.rejected_jumps, r0.respawns, o0.respawns, issues.size()])
	for issue in issues:
		printerr("[KartRules] FAIL " + issue)
	quit(1 if not issues.is_empty() else 0)
