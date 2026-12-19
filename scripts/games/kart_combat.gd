extends RefCounted
## Actor 0 is the child. Scene adapters translate race projectile IDs (-1..4)
## once. Times are absolute active play seconds, so pauses need no adjustment.
const DAMAGE := ["star_rocket", "spark_ball", "fire_meteor"]
const PRESETS := [["arc","wing","jet"], ["spark","pulse","jet"], ["spark","wing","drone"]]
const SLOTS := [["spark","arc"],["wing","pulse"],["jet","drone"]]
var duel := false
var states: Array[Dictionary] = []
var serial := 0
var cell_ready := 0.0

static func cost(parts: Array) -> int:
	if parts.size() != 3:
		return -1
	var sum := 0
	for i in 3:
		if parts[i] == "":
			continue
		var n: int = SLOTS[i].find(parts[i])
		if n < 0:
			return -1
		sum += n + 1
	return sum if sum <= 4 else -1


func _init(count: int, workshop: bool, loadout: Array = []) -> void:
	duel = workshop
	for id in count:
		var parts: Array = loadout if id == 0 and cost(loadout) >= 0 else PRESETS[id % 3]
		states.append({"fire_at":0.0, "pulse_at":0.0, "jet_at":0.0, "ammo":0, "hearts":3, "life":1, "safe":0.0, "return_at":0.0, "born":0.0,
			"losses":0, "parts":parts.duplicate(), "disabled":-1, "repair_at":0.0,
			"healed":-1, "seen":{}, "drone_used":false})


func next_attack() -> int:
	serial += 1
	return serial


func down(id: int) -> bool:
	return states[id].hearts == 0


func hit(now: float, shooter: int, target: int, attack: int, fired: float, slot: int = -1) -> String:
	if shooter == target or shooter < 0 or target < 0 or target >= states.size() or shooter >= states.size():
		return "invalid"
	var s: Dictionary = states[target]
	var key := "%d:%d" % [shooter,attack]
	if down(target) or now < s.safe or fired < s.born or s.seen.has(key):
		return "blocked"
	s.seen[key] = true
	if duel and slot >= 0 and slot < 3 and s.parts[slot] != "" and s.disabled == -1:
		s.disabled = slot
		s.repair_at = now + 4.0
		return "module"
	s.hearts -= 1
	s.safe = now + (1.5 if duel else 12.0)
	if s.hearts > 0:
		return "heart"
	s.losses += 1
	s.return_at = now + (1.5 if duel else 1.2)
	return "out"


func update(now: float, id: int) -> bool:
	var s: Dictionary = states[id]
	if s.disabled >= 0 and now >= s.repair_at:
		s.disabled = -1
	if not down(id) or now < s.return_at:
		return false
	s.life += 1
	s.hearts = 3
	s.disabled = -1
	s.born = now
	s.safe = maxf(s.safe, now + (3.0 if duel else 4.0))
	s.seen.clear()
	s.drone_used = false
	return true


func heal(now: float, id: int, lap: int) -> bool:
	var s: Dictionary = states[id]
	var key: int = s.life if duel else lap
	if down(id) or s.hearts >= 3 or s.healed == key or (duel and now < cell_ready):
		return false
	s.healed = key
	s.hearts += 1
	if duel:
		cell_ready = now + 15.0
	return true


func snapshot() -> Dictionary:
	return {"states":states.duplicate(true), "serial":serial, "cell":cell_ready}


func restore(saved: Dictionary) -> void:
	if saved.get("states", []).size() != states.size():
		return
	states.assign(saved.states.duplicate(true))
	serial = saved.serial
	cell_ready = saved.cell
