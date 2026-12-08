extends RefCounted
## Strecken-Ideen (Bot 2, LUMO-Kart-Auftrag 8.12.2026): jede bestehende Katalog-Strecke
## bekommt EINE eigene, zum Thema passende Spielidee mit Warnung und einer Spur ohne Nachteil.
## Reine Daten + Platzierung. Ablauf/Regeln stehen in kart_track_ideas_runtime.gd.
##
## Fairness (für Zeitfahren/Bestzeiten): Turbo-Belohnungen <= 0,7 s, Bremsfaktoren >= 0,75,
## kurze Abschnitte (<= 160 m), keine neuen Wege oder Abkürzungen, immer eine freie Spur.
## Die Lage im Abschnitt wird nicht über Sprünge, Loops, Passagen, Lasso-Stellen oder
## Bauteil-Zonen gelegt (gleiche Sperrbereiche wie kart_roadside_lasso.gd).

const ACTION = preload("res://scripts/games/kart_action_course.gd")
const LASSO = preload("res://scripts/games/kart_roadside_lasso.gd")
const PASSAGES = preload("res://scripts/games/kart_passages.gd")
const THRILLS = preload("res://scripts/games/kart_track_thrills.gd")
const DRAMA = preload("res://scripts/games/kart_adventure_drama.gd")

## kind ist je Strecke verschieden; "wish" = gewünschter Anteil der Runde, "span" = Länge in m.
const IDEAS: Dictionary = {
	"sonnenhafen": {"kind": "leuchtturm", "title": "Leuchtturm-Lichtkegel", "wish": 0.40, "span": 120.0,
		"warn": "LEUCHTTURM\nFahr im Lichtkegel!", "color": Color("fff2a8"), "ready": true, "assets": ["res://assets/creative/lumo_world/sonnenhafen/kit/lighthouse.glb"]},
	"zauberwald": {"kind": "gluehwuermchen", "title": "Glühwürmchen-Kette", "wish": 0.45, "span": 150.0,
		"warn": "GLÜHWÜRMCHEN\nalle 5 der Reihe nach", "color": Color("b8ff7a"), "ready": false, "assets": []},
	"bergwelt": {"kind": "wasserfall", "title": "Wasserfall-Vorhänge", "wish": 0.35, "span": 110.0,
		"warn": "WASSERFALL\nnimm die helle Lücke", "color": Color("9fe4ff")},
	"holo_city": {"kind": "neon_code", "title": "Neon-Farbcode", "wish": 0.45, "span": 110.0,
		"warn": "NEON-CODE\nFarben der Reihe nach", "color": Color("d58bff")},
	"crystal_canyon": {"kind": "kristall_echo", "title": "Klingende Kristallwand", "wish": 0.50, "span": 110.0,
		"warn": "KRISTALL-ECHO\nnah an der Wand klingt's", "color": Color("c2a8ff"), "ready": true, "assets": ["res://assets/kart/cavern/mineral_kit/crystal_spire_high.glb", "res://assets/kart/cavern/mineral_kit/crystal_spire_mobile.glb"]},
	"jungle_temple": {"kind": "tempelpendel", "title": "Tempel-Pendel", "wish": 0.69, "span": 40.0,
		"warn": "PENDEL!\nwarte auf die Lücke", "color": Color("ffcf6b"), "ready": true, "assets": ["res://assets/games/run/jungle/models/log.glb", "res://assets/games/run/jungle/models/liana_c.glb", "res://assets/games/run/jungle/models/arch.glb"]},
	"candy_cloud": {"kind": "kaugummi_brause", "title": "Kaugummi- und Brausespur", "wish": 0.40, "span": 140.0,
		"warn": "LINKS KLEBRIG · RECHTS BRAUSE\nMitte ruhig", "color": Color("ff8fd8")},
	"volcano_night": {"kind": "geysir_folge", "title": "Geysir-Folge", "wish": 0.25, "span": 90.0,
		"warn": "GEYSIRE!\nes grollt vor dem Ausbruch", "color": Color("ff6a2a"), "ready": true, "assets": ["res://assets/kart/signature/vulkanexpress/geyser_vent.glb"]},
	"winter_sprint": {"kind": "tiefschnee", "title": "Tiefschnee und Pistenspur", "wish": 0.70, "span": 150.0,
		"warn": "TIEFSCHNEE\nfahr in der Spur", "color": Color("e8f6ff")},
	"galaxy_ringway": {"kind": "schwerkraft", "title": "Schwerkraft-Brunnen", "wish": 0.30, "span": 110.0,
		"warn": "SCHWERKRAFT\nnah dran = Swing-by", "color": Color("8f7bff")},
	"desert_drift": {"kind": "sandwirbel", "title": "Wandernder Sandwirbel", "wish": 0.57, "span": 100.0,
		"warn": "SANDWIRBEL\nweich ihm aus", "color": Color("ffd08a"), "ready": true, "assets": []},
	"learning_lab": {"kind": "schalter", "title": "Labor-Schalter", "wish": 0.35, "span": 160.0,
		"warn": "LABOR-SCHALTER\ndrück ihn, dann Turbo-Schleuse", "color": Color("5ff7d8")},
	"jungle_emerald_3600": {"kind": "kronenbruecke", "title": "Schwankende Kronenbrücke", "wish": 0.62, "span": 100.0,
		"warn": "WACKELBRÜCKE\nMitte schwankt am wenigsten", "color": Color("a7dd6a")},
	"riesengarten_2400": {"kind": "giesskanne", "title": "Gießkannen-Tropfen", "wish": 0.45, "span": 100.0,
		"warn": "RIESENTROPFEN\nSchatten = gleich platscht's", "color": Color("6fc8ff")},
	"windwerk_3000": {"kind": "turbinen_sog", "title": "Turbinen-Sog", "wish": 0.55, "span": 140.0,
		"warn": "WINDSOG\nim Luftband laden", "color": Color("62f0d4"), "ready": true, "assets": ["res://assets/kart/production/windwerk/turbine.glb"]},
	"vulkanexpress_3100": {"kind": "lavazug", "title": "Windschatten des Lava-Express", "wish": 0.30, "span": 150.0,
		"warn": "LAVA-EXPRESS\nhinter ihm Windschatten", "color": Color("ff8a3a"), "ready": true, "assets": ["res://assets/kart/signature/vulkanexpress/locomotive.glb", "res://assets/kart/signature/vulkanexpress/wagon.glb"]},
	"wolkensturm_3300": {"kind": "blitzableiter", "title": "Blitzableiter", "wish": 0.70, "span": 110.0,
		"warn": "BLITZE\nerst nach dem Blitz durch", "color": Color("fff36a"), "ready": true, "assets": ["res://assets/kart/signature/wolkensturm/holo_pylon.glb"]},
	"kristallflut_2800": {"kind": "gezeiten", "title": "Steigende Flut", "wish": 0.70, "span": 140.0,
		"warn": "FLUT STEIGT\njede Runde mehr Wasser", "color": Color("4fd4ff")},
	"sternwarte_2700": {"kind": "sternschnuppen", "title": "Sternschnuppen fangen", "wish": 0.75, "span": 100.0,
		"warn": "STERNSCHNUPPEN\n3 fangen = Schild", "color": Color("fff0b0"), "ready": false, "assets": []},
	"apex_lagune": {"kind": "ueberholhilfe", "title": "Überhol-Hilfe auf der Geraden", "wish": 0.05, "span": 150.0,
		"warn": "ÜBERHOL-ZONE\nnah dran = Extra-Schub", "color": Color("38e0ed"), "ready": true, "assets": ["res://assets/kart/production/windwerk/signal_gate.glb", "res://assets/kart/signature/kristallflut/pier_gate.glb"]},
	"tiefenrausch": {"kind": "lorenkreuzung", "title": "Lorenkreuzung", "wish": 0.40, "span": 80.0,
		"warn": "LORE KREUZT!\nGlocke = gleich kommt sie", "color": Color("ffbd52"), "ready": false, "assets": ["res://assets/games/run/jungle/models/cart.glb", "res://assets/games/run/jungle/models/rail.glb"]},
	"dino_schlucht": {"kind": "langhals", "title": "Langhals-Schwanz-Rampe", "wish": 0.55, "span": 90.0,
		"warn": "LANGHALS\nSchwanz unten = Rampe", "color": Color("a8dc78")},
}

## Abstand Warnschild vor dem Abschnitt (m): bei ~25 m/s rund 2 s Vorlauf.
const WARNING_LEAD_M: float = 55.0
## Freihaltung vor dem Abschnitt für das Spielgeschehen (das Warnschild selbst steht am Rand
## und darf neben anderen Elementen stehen).
const GAMEPLAY_LEAD_M: float = 15.0


## "ready": im Rennen aktiv, weil die Darstellung aus hochwertigen Original-Assets steht.
## Ohne "ready" ist nur die Regel fertig und getestet; die Darstellung ist offen, die Idee
## bleibt im Rennen AUS (Heinz 8.12.: keine Platzhalter, keine Primitive als Ersatz).
static func has(track_id: String) -> bool:
	return IDEAS.has(track_id)


static func is_ready(track_id: String) -> bool:
	return IDEAS.has(track_id) and bool(IDEAS[track_id].get("ready", false))


static func kinds() -> Array[String]:
	var result: Array[String] = []
	for id in IDEAS:
		result.append(str(IDEAS[id].kind))
	return result


static func blocked_ranges(world) -> Array:
	var track_length: float = float(world.length)
	var blocked: Array = [Vector2(0.0, 140.0), Vector2(track_length - 80.0, track_length)]
	var jump: Dictionary = world.jump
	if not jump.is_empty():
		blocked.append(Vector2(float(jump.ramp_start) - 50.0, float(jump.gap_end) + 50.0))
	var loop: Dictionary = world.loop_layout
	if not loop.is_empty():
		blocked.append(Vector2(float(loop.start) - 60.0, float(loop.start) + 120.0))
	var action: Dictionary = world.action if world.action is Dictionary else {}
	for trial in action.get("trials", []):
		blocked.append(Vector2(float(trial.start) - 20.0, float(trial.end) + 15.0))
	for ramp in action.get("kickers", []):
		blocked.append(Vector2(float(ramp.start) - 35.0, float(ramp.take_off) + 50.0))
	for dive in action.get("dives", []):
		blocked.append(Vector2(float(dive.start) - 20.0, float(dive.end) + 20.0))
	for gate in action.get("gates", []):
		blocked.append(Vector2(float(gate.distance) - 12.0, float(gate.distance) + 8.0))
	for passage in PASSAGES.blocked_ranges(world):
		blocked.append(Vector2(passage.x - 20.0, passage.y + 15.0))
	for thrill in THRILLS.blocked_ranges(world):
		blocked.append(Vector2(thrill.x - 25.0, thrill.y + 15.0))
	# Abenteuer-Hindernisse (Felsen, Slalom, Lianen, Bauteil-Marker) bleiben frei.
	var drama: Dictionary = DRAMA.TRACKS.get(str(world.track_id), {})
	for beat in drama.get("beats", []):
		var at: float = float(beat[0]) * track_length
		blocked.append(Vector2(at - 18.0, at + 18.0))
	for lasso in LASSO.plan(world):
		blocked.append(Vector2(float(lasso.distance) - 50.0, float(lasso.distance) + 35.0))
	return blocked


## Ein Abschnitt je Strecke. Leeres Array = Strecke ohne Idee (Arena, Portal-QA).
static func plan(world, include_unready: bool = false) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var track_id: String = str(world.track_id)
	if not has(track_id) or not (include_unready or is_ready(track_id)):
		return result
	var idea: Dictionary = IDEAS[track_id]
	var track_length: float = float(world.length)
	var span: float = float(idea.span)
	if track_length < span + 300.0:
		return result
	var lead: float = WARNING_LEAD_M
	var start: float = free_start(float(idea.wish) * track_length, span, lead, track_length, blocked_ranges(world))
	var half: float = maxf(3.0, float(world.road_width_at(start + span * 0.5)) * 0.5 - 0.9)
	var seed_value: int = int(world.definition.get("seed", 0)) if world.definition is Dictionary else 0
	result.append({
		"id": track_id + ":" + str(idea.kind), "track_id": track_id, "kind": str(idea.kind),
		"title": str(idea.title), "warn": str(idea.warn), "color": idea.color,
		"start": start, "end": start + span, "warning_at": start - lead,
		"half": half, "seed": seed_value, "ready": is_ready(track_id),
		"assets": idea.get("assets", []),
	})
	return result


## Erste freie Lage nahe dem Wunsch (Warnschild + Abschnitt ohne Überlappung). Gibt es keine,
## die Lage mit der kleinsten Überlappung (wird im Test und in der Matrix ausgewiesen).
static func free_start(wish: float, span: float, lead: float, track_length: float, blocked: Array) -> float:
	var best: float = -1.0
	var best_overlap: float = INF
	var best_offset: float = INF
	var low: float = 145.0 + lead
	var high: float = track_length - 85.0 - span
	var at: float = low
	while at <= high:
		var overlap: float = 0.0
		for zone in blocked:
			var area: Vector2 = zone
			overlap += maxf(0.0, minf(at + span, area.y) - maxf(at - GAMEPLAY_LEAD_M, area.x))
		var offset: float = absf(at - wish)
		if overlap < best_overlap - 0.01 or (absf(overlap - best_overlap) <= 0.01 and offset < best_offset):
			best = at
			best_overlap = overlap
			best_offset = offset
		at += 2.0
	return best if best >= 0.0 else clampf(wish, low, maxf(low, high))


static func overlap_m(world, entry: Dictionary) -> float:
	var total: float = 0.0
	for zone in blocked_ranges(world):
		var area: Vector2 = zone
		total += maxf(0.0, minf(float(entry.end), area.y) - maxf(float(entry.start) - GAMEPLAY_LEAD_M, area.x))
	return total
