extends SceneTree
## Rules of the seven lights: counting, celebration once, the gift of shells,
## the festival as final state and strict save restoration. This test does not
## claim rendered World or Android evidence.

const GOAL = preload("res://scripts/creative/lumo_world_goal.gd")
var checks := 0
var failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _check(value: bool, description: String) -> void:
	checks += 1
	if not value:
		failures.append(description)
		push_error("[LumoWorldGoal] " + description)


func _counts(done: Dictionary = {}, shells := 0) -> Dictionary:
	var totals := {"freunde": 6, "post": 3, "karten": 9, "hafen": 5, "wald": 12, "stadt": 3}
	var result: Dictionary = {}
	for id in totals:
		result[id] = {"done": int(done.get(id, 0)), "total": int(totals[id])}
	result[GOAL.FESTIVAL] = {"done": shells, "total": GOAL.GIFT_SHELLS}
	return result


func _all_done() -> Dictionary:
	return {"freunde": 6, "post": 3, "karten": 9, "hafen": 5, "wald": 12, "stadt": 3}


func _run() -> void:
	_check(GOAL.LIGHTS.size() == 7 and GOAL.ids().size() == 7, "the compass has exactly seven lights")
	_check(GOAL.RANKS.size() == GOAL.LIGHTS.size() + 1, "every number of lights has a rank")
	var seen_ids: Dictionary = {}
	for light in GOAL.LIGHTS:
		_check(not seen_ids.has(light.id), "light ids are unique: " + str(light.id))
		seen_ids[light.id] = true
		for field in ["title", "color", "unit", "where", "how"]:
			_check(not str(light.get(field, "")).is_empty(), "light %s has %s" % [light.id, field])
		_check(Color.html_is_valid(str(light.color)), "light colour is valid: " + str(light.id))
	_check(str(GOAL.LIGHTS.back().id) == GOAL.FESTIVAL, "the gift light is the last one on the compass")

	var fresh = GOAL.new()
	_check(fresh.lit_count(_counts()) == 0 and fresh.rank(_counts()) == "Neu in der Welt", "a new child starts with no light")
	_check(fresh.hud_text(_counts()) == "Lichter 0/7", "the HUD names the goal from the first minute")
	_check(str(fresh.next_step(_counts()).id) == "freunde", "the first suggested light is the first chapter")
	_check(fresh.lit_count({}) == 0 and fresh.next_step({}).get("id") == GOAL.FESTIVAL, "missing regions stay dark and never divide by zero")
	_check(not bool(fresh.evaluate({"freunde": {"done": 5, "total": 0}})[0].lit), "an empty region cannot light up")
	_check(int(fresh.evaluate({"freunde": {"done": 99, "total": 6}})[0].done) == 6, "progress is clamped to the total")
	_check(int(fresh.evaluate({"freunde": {"done": -4, "total": 6}})[0].done) == 0, "negative progress is clamped")
	_check(not bool(fresh.evaluate({"freunde": "kaputt"})[0].lit), "malformed counts are ignored")

	# One light at a time; a light is celebrated exactly once.
	var partial := _counts({"freunde": 6, "post": 2})
	_check(fresh.lit_count(partial) == 1, "only a finished part lights its crystal")
	var news: Array = fresh.newly_lit(partial)
	_check(news.size() == 1 and str(news[0].id) == "freunde", "the finished chapter is new")
	_check(fresh.mark_seen("freunde") and not fresh.mark_seen("freunde"), "a light is celebrated once")
	_check(not fresh.mark_seen("unbekannt"), "unknown lights cannot be marked")
	_check(fresh.newly_lit(partial).is_empty(), "a celebrated light is not announced again")
	_check(str(fresh.next_step(partial).id) == "post", "the next dark light follows in compass order")

	# The gift: shells are needed, it works once, and only it lights the last crystal.
	_check(not fresh.can_give(GOAL.GIFT_SHELLS - 1) and not fresh.give(GOAL.GIFT_SHELLS - 1), "too few shells cannot be given")
	_check(not bool(fresh.evaluate(_counts({}, 999)).back().lit), "owning shells alone does not light the Festlicht")
	_check(int(fresh.evaluate(_counts({}, 999)).back().done) == GOAL.GIFT_SHELLS, "shell progress is capped at the gift")
	_check(fresh.give(GOAL.GIFT_SHELLS) and fresh.gift_given, "enough shells can be given")
	_check(not fresh.give(999), "the gift cannot be given twice")
	_check(bool(fresh.evaluate(_counts({}, 0)).back().lit), "the Festlicht stays lit after the shells are gone")

	# Final state.
	var everything := _counts(_all_done())
	_check(fresh.complete(everything) and fresh.rank(everything) == "Hüter der sieben Lichter", "seven lights are the goal")
	_check(not fresh.festival_due(everything), "the festival waits until every light was celebrated")
	_check(not fresh.mark_festival(everything), "the festival cannot be forced early")
	for entry in fresh.newly_lit(everything):
		fresh.mark_seen(str(entry.id))
	_check(fresh.festival_due(everything) and fresh.mark_festival(everything), "the festival starts when all seven shine")
	_check(not fresh.festival_due(everything) and not fresh.mark_festival(everything), "the festival is shown once")
	_check(fresh.next_step(everything).is_empty(), "nothing is left to suggest after the last light")
	var without_gift = GOAL.new()
	_check(not without_gift.complete(everything) and str(without_gift.next_step(everything).id) == GOAL.FESTIVAL, "six lights are not the goal; the gift is suggested last")

	# Round trip and strict restoration.
	var copy = GOAL.new()
	var encoded = JSON.parse_string(JSON.stringify(fresh.to_data()))
	_check(copy.restore(encoded) and copy.to_data() == fresh.to_data(), "the saved state restores exactly through JSON")
	_check(copy.restore({}) and copy.seen.is_empty() and not copy.gift_given and not copy.festival_seen, "a save from before the compass starts dark")
	var valid := {"version": 1, "seen": ["freunde"], "gift": false, "festival": false}
	for broken in [
		null, [], "x", 7,
		{"version": 2, "seen": [], "gift": false, "festival": false},
		{"version": "1", "seen": [], "gift": false, "festival": false},
		{"seen": [], "gift": false, "festival": false},
		{"version": 1, "seen": "freunde", "gift": false, "festival": false},
		{"version": 1, "seen": ["freunde", "freunde"], "gift": false, "festival": false},
		{"version": 1, "seen": ["mond"], "gift": false, "festival": false},
		{"version": 1, "seen": [1], "gift": false, "festival": false},
		{"version": 1, "seen": [], "gift": 1, "festival": false},
		{"version": 1, "seen": [], "gift": false, "festival": "ja"},
		{"version": 1, "seen": [], "gift": false},
		{"version": 1, "seen": [], "gift": true, "festival": true},
		{"version": 1, "seen": GOAL.ids(), "gift": false, "festival": true},
		{"version": 1, "seen": [GOAL.FESTIVAL], "gift": false, "festival": false},
	]:
		var guarded = GOAL.new()
		_check(guarded.restore(valid), "valid fixture restores")
		_check(not guarded.restore(broken), "damaged section is rejected: " + JSON.stringify(broken))
		_check(guarded.to_data() == valid, "a rejected section changes nothing: " + JSON.stringify(broken))

	# Adoption for profiles from before the compass.
	var veteran = GOAL.new()
	_check(veteran.adopt(_counts({"freunde": 6, "post": 3, "hafen": 5})) == 3, "earned lights are adopted without celebrations")
	_check(veteran.newly_lit(_counts({"freunde": 6, "post": 3, "hafen": 5})).is_empty(), "adopted lights are not announced again")
	_check(veteran.newly_lit(_counts({"freunde": 6, "post": 3, "hafen": 5, "stadt": 3})).size() == 1, "a light earned afterwards is celebrated")

	if failures.is_empty():
		print("[LumoWorldGoal] PASS checks=", checks)
		quit(0)
	else:
		print("[LumoWorldGoal] FAIL ", failures.size(), "/", checks)
		quit(1)
