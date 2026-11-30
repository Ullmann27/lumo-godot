extends RefCounted
## Observes the production controller's unwrapped route coordinate and race
## clock. It never drives, clamps, restores or teleports the kart.
var sections: Array = []
var length: float = 0.0
var entries: Dictionary = {}
var records: Array[Dictionary] = []
var interrupted: Array[Dictionary] = []
var maximum_step_seconds: float = 0.0


func begin(authored_sections: Array, route_length: float, progress: float, seconds: float) -> void:
	sections = authored_sections.duplicate(true)
	length = route_length
	entries.clear()
	records.clear()
	interrupted.clear()
	maximum_step_seconds = 0.0
	_start_current(progress, seconds)


func _start_current(progress: float, seconds: float) -> void:
	if length <= 0.0:
		return
	var lap: int = maxi(0, floori(progress / length))
	var local: float = progress - lap * length
	for section: Dictionary in sections:
		if local >= float(section.start) and local < float(section.end):
			entries["%d:%s" % [lap, section.id]] = {
				"time": seconds, "progress": progress,
				"complete_start": absf(local - float(section.start)) <= 0.001}
			break


func observe(before: float, after: float, before_seconds: float, after_seconds: float, same_reset: bool) -> void:
	if length <= 0.0:
		return
	var step: float = maxf(0.0, after_seconds - before_seconds)
	maximum_step_seconds = maxf(maximum_step_seconds, step)
	if not same_reset:
		interrupted.append({"before": before, "after": after, "time": after_seconds,
			"reason": "reset; no crossed section credited"})
		entries.clear()
		_start_current(after, after_seconds)
		return
	if after <= before:
		return
	var first_lap: int = maxi(0, floori(before / length))
	var last_lap: int = maxi(first_lap, floori(after / length))
	for lap in range(first_lap, last_lap + 1):
		for section: Dictionary in sections:
			var key: String = "%d:%s" % [lap, section.id]
			var start: float = lap * length + float(section.start)
			var finish: float = lap * length + float(section.end)
			if before < start and after >= start:
				entries[key] = {"time": _at(start, before, after, before_seconds, after_seconds),
					"progress": start, "complete_start": true}
			if before < finish and after >= finish and entries.has(key):
				var entry: Dictionary = entries[key]
				var end_time: float = _at(finish, before, after, before_seconds, after_seconds)
				records.append({"lap": lap + 1, "id": section.id, "name": section.name,
					"start_progress": entry.progress, "end_progress": finish,
					"entry_seconds": entry.time, "exit_seconds": end_time,
					"elapsed_seconds": end_time - float(entry.time),
					"complete_start": entry.complete_start,
					"end_interpolation_window_seconds": step,
					"distance_kind": "authoritative route coordinate, not physical loop arc length",
					"timing_kind": "actual race-clock crossing; linear interpolation within one physics step"})
				entries.erase(key)


static func _at(marker: float, before: float, after: float, start_time: float, end_time: float) -> float:
	return lerpf(start_time, end_time, clampf((marker - before) / maxf(after - before, 0.000001), 0.0, 1.0))


func report() -> Dictionary:
	return {"sections": records.duplicate(true), "interruptions": interrupted.duplicate(true),
		"maximum_observed_step_seconds": maximum_step_seconds,
		"source": "real input-controlled run; same production course, kart and clock",
		"not_measured": ["human skill distribution", "device render frame times"]}
