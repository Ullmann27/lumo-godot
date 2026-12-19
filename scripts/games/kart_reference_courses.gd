extends RefCounted
const FORK = preload("res://scripts/games/kart_fork.gd")
## Authoritative authored routes for the two 2026-11-29 reference worlds.
## Geometry, checkpoints, jump parameters, recovery and reference cameras share metres.
## No dependency on World, Catalog, Action or Powertrain: Catalog can load this safely.
const GEOMETRY = preload("res://scripts/games/kart_signature/kart_signature_geometry.gd")
const PRECISION = preload("res://scripts/games/kart_precision_jump.gd")
const IDS: Array[String] = ["apex_lagune", "tiefenrausch"]
const META: StringName = &"reference_course"
const REVISION: String = "20261219-r1"
const APEX_REVISION: String = "20261219-r1"
static var _plans: Dictionary = {}


static func has(id: String) -> bool:
	return id in IDS


static func catalog() -> Array[Dictionary]:
	return [
		{"id": IDS[0], "name": "Apex-Lagune", "tag": "GRAND PRIX · HAIBUCHT", "color": Color("38e0ed"),
			"description": "Doppelkehren, Brücken, Wasserfenster und ein Sprung durch den Feuerring."},
		{"id": IDS[1], "name": "Tiefenrausch", "tag": "BERGWERK · SPIRALE · LOOPING", "color": Color("ffbd52"),
			"description": "Hinab ins Bergwerk, die Tunnelöffnung treffen und mit Tempo ×5 zum Looping."},
	]


static func definition(id: String) -> Dictionary:
	var mine: bool = id == IDS[1]
	var data: Dictionary = plan(id)
	return {"id": id, "name": "Tiefenrausch" if mine else "Apex-Lagune",
		"subtitle": "Das Bergwerk" if mine else "Grand Prix an der türkisblauen Küste",
		"accent": Color("52e8ef"), "asphalt": Color("303c4a") if mine else Color("3e4856"),
		"sky": Color("5a91bc") if mine else Color("3b9be7"),
		"horizon": Color("d9e9e9"), "fog": Color("6d8d9b") if mine else Color("c3e5ee"),
		"sun": Color("ffedcc"), "ground": Color("45625a") if mine else Color("86af60"),
		"seed": 29112602 if mine else 29112601, "road_width_m": 18.0 if mine else 14.0,
		"points": PackedVector3Array(), "length_m": data.length, "track_revision": str(data.revision),
		"reference_course": true}


static func _segments(id: String) -> Array:
	if id == IDS[0]:
		return [
			{"s": 110.0, "h": 8.0},
			{"turn": 180.0, "r": 25.0, "ramp": 12.0, "h": 8.0},
			{"s": 80.0, "h": 12.0},
			{"turn": -120.0, "r": 42.0, "ramp": 14.0, "h": 15.0},
			{"s": 85.0, "h": 11.0},
			{"turn": -120.0, "r": 42.0, "ramp": 14.0, "h": 7.0},
			{"s": 120.0, "h": 9.0},
			{"turn": 60.0, "r": 85.0, "ramp": 20.0, "h": 12.0},
			{"turn": 70.0, "r": 95.0, "ramp": 22.0, "h": 28.0},
			{"s": 90.0, "h": 28.0},
			{"turn": -70.0, "r": 110.0, "ramp": 22.0, "h": 5.0},
			{"s": 160.0, "h": 5.0},
			{"s": 200.0, "h": 5.0},
			{"turn": 100.0, "r": 85.0, "ramp": 20.0, "h": 13.0},
			{"s": 120.0, "h": 12.0},
			{"turn": 80.0, "r": 85.0, "ramp": 20.0, "h": 12.0},
			{"free": true, "h": 12.0},
			{"turn": 90.0, "r": 85.0, "ramp": 20.0, "h": 16.0},
			{"free": true, "h": 8.0},
			{"turn": 90.0, "r": 85.0, "ramp": 20.0, "h": 8.0},
		]
	return [
		{"s": 120.0, "h": 92.0},
		{"turn": 30.0, "r": 100.0, "ramp": 20.0, "h": 90.0},
		{"s": 170.0, "h": 76.0},
		{"turn": -30.0, "r": 100.0, "ramp": 20.0, "h": 72.0},
		{"turn": 720.0, "r": 65.0, "ramp": 24.0, "h": -28.0},
		{"s": 320.0, "h": -28.0},
		{"turn": 120.0, "r": 450.0, "ramp": 75.0, "h": -78.0},
		{"s": 360.0, "h": -78.0},
		{"s": 700.0, "h": -78.0},
		{"turn": 60.0, "r": 180.0, "ramp": 30.0, "h": -30.0},
		{"free": true, "h": 45.0},
		{"turn": 90.0, "r": 130.0, "ramp": 30.0, "h": 80.0},
		{"free": true, "h": 92.0},
		{"turn": 90.0, "r": 130.0, "ramp": 30.0, "h": 92.0},
	]


static func plan(id: String) -> Dictionary:
	if _plans.has(id):
		return _plans[id]
	assert(has(id), "Unknown reference course: " + id)
	var spec: Dictionary = {"ID": id, "SEGMENTS": _segments(id), "START_HEIGHT": 92.0 if id == IDS[1] else 8.0}
	var planar_ends: Array[float] = GEOMETRY.segment_ends(spec)
	var authored: Dictionary = _authored_geometry(spec, planar_ends)
	var curve: Curve3D = authored.curve
	var ends: Array[float] = authored.ends
	var data: Dictionary = {"id": id, "revision": APEX_REVISION if id == IDS[0] else REVISION, "curve": curve, "length": curve.get_baked_length(),
		"segment_ends": ends, "sections": [], "checkpoints": [], "tunnels": [], "loop": {},
		"water_window": {}, "shark_bay": {}, "precision_jump": {}, "speed_zone": {}, "width_keys": []}
	if id == IDS[0]:
		_apex_plan(data)
	else:
		_mine_plan(data)
		var bridge: float = curve.get_closest_offset(Vector3(212, 56, -135))
		data.bridge = bridge
	var count: int = 8
	for index in range(count):
		data.checkpoints.append(float(index) * float(data.length) / float(count))
	_plans[id] = data
	return data


static func _authored_geometry(spec: Dictionary, planar_ends: Array[float]) -> Dictionary:
	var line: Dictionary = GEOMETRY.polyline(spec)
	var points: PackedVector3Array = line.points.duplicate()
	var planar: PackedFloat32Array = line.planar
	var waves: Array[Dictionary] = []
	if str(spec.ID) == IDS[0]:
		waves = [
			# The coastal decision is a real smooth left/right road, with zero
			# displacement, tangent and curvature offset at both joins.
			{"start": planar_ends[5], "end": planar_ends[6], "amplitude": 5.0, "cycles": 1.0},
			{"start": planar_ends[15] + 300.0, "end": planar_ends[16] - 35.0, "amplitude": 25.0, "cycles": 1.5},
			{"start": planar_ends[17] + 35.0, "end": planar_ends[18] - 35.0, "amplitude": 28.0, "cycles": 1.5},
		]
	else:
		waves = [{"start": planar_ends[11] + 60.0, "end": planar_ends[12] - 60.0, "amplitude": 65.0, "cycles": 2.5}]
	for wave: Dictionary in waves:
		var begin: float = float(wave.start)
		var end: float = float(wave.end)
		var direction: Vector3 = Vector3.ZERO
		for i in range(1, points.size() - 1):
			var metre: float = planar[i]
			if metre <= begin or metre >= end:
				continue
			if direction == Vector3.ZERO:
				var forward: Vector3 = points[i + 1] - points[i - 1]
				direction = Vector3(-forward.z, 0, forward.x).normalized()
			var u: float = (metre - begin) / (end - begin)
			# The squared envelope gives position, tangent and curvature continuity
			# at either join. These are real course curves, not camera animation.
			var envelope: float = pow(sin(PI * u), 2.0)
			var lateral: float = sin(TAU * float(wave.cycles) * u) * envelope * float(wave.amplitude)
			points[i] += direction * lateral
	if str(spec.ID) == IDS[1]:
		# Fold the return through the valley below the pass. Keep the two
		# original end tangents and resample in metres before computing gates.
		var first: int = planar.bsearch(planar_ends[11] + 240.0)
		var last: int = planar.bsearch(planar_ends[12] - 4.0)
		var valley := Curve3D.new()
		var way := PackedVector3Array([points[first], Vector3(110, 67, -1120),
			Vector3(60, 53, -770), Vector3(220, 40, -490), Vector3(260, 47, -225),
			Vector3(175, 62, -122), Vector3(-60, 78, -235), points[last]])
		for i in range(way.size()):
			var handle: Vector3
			if i == 0:
				handle = (points[first] - points[first - 1]).normalized() * 110.0
			elif i == way.size() - 1:
				handle = (points[last + 1] - points[last]).normalized() * 36.0
			else:
				handle = (way[i + 1] - way[i - 1]) / 6.0
			valley.add_point(way[i], -handle, handle)
		for i in range(first + 1, last):
			points[i] = valley.sample_baked(valley.get_baked_length() * float(i - first) / float(last - first), true)
	var curve := Curve3D.new()
	curve.bake_interval = 0.2
	for i in range(points.size() + 1):
		var n: int = i % points.size()
		var tangent: Vector3 = (points[(n + 1) % points.size()] - points[posmod(n - 1, points.size())]) / 6.0
		curve.add_point(points[n], -tangent, tangent)
	var cumulative := PackedFloat64Array()
	cumulative.resize(points.size())
	for i in range(1, points.size()):
		cumulative[i] = cumulative[i - 1] + points[i - 1].distance_to(points[i])
	var ends: Array[float] = []
	var index: int = 1
	for metre: float in planar_ends:
		while index < planar.size() - 1 and float(planar[index]) < metre:
			index += 1
		var u: float = clampf((metre - float(planar[index - 1])) / maxf(float(planar[index] - planar[index - 1]), 0.001), 0.0, 1.0)
		ends.append(lerpf(cumulative[index - 1], cumulative[index], u))
	ends[ends.size() - 1] = curve.get_baked_length()
	return {"curve": curve, "ends": ends}


static func make_curve(id: String) -> Curve3D:
	return plan(id).curve


static func _section(data: Dictionary, id: String, name: String, start: float, end: float,
		reference: String, task: String, preview: String, choice: String,
		success: String, failure: String, speeds: Vector3) -> void:
	data.sections.append({"id": id, "name": name, "start": start, "end": end, "reference": reference,
		"task": task, "preview": preview, "choice": choice, "success": success, "failure": failure,
		"speeds_mps": speeds,
		"estimated_seconds": Vector3((end - start) / speeds.x, (end - start) / speeds.y, (end - start) / speeds.z),
		"timing_status": "Entwurfswert; reale Fahrprobe ausstehend"})


static func _apex_plan(data: Dictionary) -> void:
	var e: Array = data.segment_ends
	data.sea_level = -2.5
	_section(data, "start", "Start und Haarnadel", 0.0, e[1], "01", "Am 50-m-Schild bremsen und den Scheitel treffen.", "Startbogen, Bremsschilder, bepflanzte Insel.", "Früher eng oder später mit weitem Ausgang.", "Gerader Ausgang für die kurze Überholzone.", "Leitplankenkontakt kostet Tempo.", Vector3(21, 30, 39))
	_section(data, "double", "Terrassen-Doppelkehre", e[1], e[5], "02", "Zwei unterschiedliche Kurvenlinien verbinden.", "Erste Kurve zeigt die nächste Terrasse.", "Später erster Scheitel für bessere zweite Kehre.", "Driftaufladung und sauberer Ausgang.", "Zu frühes Einlenken verschlechtert die zweite Kurve.", Vector3(22, 31, 40))
	_section(data, "coast", "Küsten-S", e[5], e[7], "03", "Richtungswechsel ruhig verbinden.", "Cyanpfeile zeigen den nächsten Ausgang.", "Innen driften oder außen sicher rollen.", "Schwung bleibt bis zur Brücke erhalten.", "Wandkontakt reduziert Schwung.", Vector3(29, 39, 48))
	_section(data, "bridge", "Panorama-Viadukt", e[7], e[10], "04", "Überhöhte Kurve und Kuppe früh lesen.", "Durchgehende Geländer und sichtbare Fahrbahn am Gegenhang.", "Weite stabile Linie oder später enger Scheitel.", "Gute Ausgangslage für das Wasserfenster.", "Kurvenausgang erfordert zusätzliches Bremsen.", Vector3(30, 40, 50))
	_section(data, "water", "Wasserfenster", e[10], e[11], "05", "Die angekündigte freie Spur wählen.", "X, Pfeil, Warnzeichen und Pumpensignal.", "Sichere Spur halten oder kurz vor dem Tor wechseln.", "Trockene Durchfahrt erhält das Tempo.", "Wasserstoß bremst kurz und spritzt sichtbar.", Vector3(25, 36, 46))
	_section(data, "shark", "Feuerring und Haibucht", e[11], e[12], "06/07", "Tempo, Anfahrt und Haizyklus abstimmen.", "Flosse, Wasserbewegung, Warnlicht und sichtbare Landung.", "Den sicheren Zyklus nutzen oder außen über den Gischtsteg fahren.", "Ring durchqueren, Hai passieren und aufsetzen.", "Sichtbarer Haikontakt mit sicherer Rücksetzung hinter der Bucht.", Vector3(25, 36, 44))
	_section(data, "harbor", "Hafenverzweigung", e[12], e[15] + 260.0, "08", "Kürzere enge Innenroute gegen breitere Außenroute abwägen.", "Richtungszeichen und sichtbarer gemeinsamer Ausgang.", "Innen mit Bremspunkt, außen mit größerer Reserve.", "Verdienter Zeitvorteil durch saubere Linie.", "Fehler kosten den Vorteil; keine Sackgasse.", Vector3(28, 39, 48))
	_section(data, "falls", "Wasserfall-Galerie", e[15] + 260.0, e[16], "09", "Nasse Bereiche und weite Wechselkurven lesen.", "Helle Fahrbahnkanten, Tropfenschimmer, beleuchtetes Tunnelende.", "Innen kürzer und nass, außen trockener.", "Ruhige Lenkung bewahrt Traktion.", "Überlenken vergrößert den Drift.", Vector3(32, 42, 51))
	_section(data, "stadium", "Stadion und letzte Schikane", e[16], e[18], "10", "Letzten Rhythmuswechsel vor der Zielkurve meistern.", "Tribünen und weit sichtbare Zielgerade.", "Später Drift oder sichere Außenlinie.", "Ziel mit kontrolliertem Endspurt.", "Fehler kosten Zeit, kein unlesbarer letzter Angriff.", Vector3(29, 40, 49))
	_section(data, "finish", "Kurze Zielpassage", e[18], data.length, "10", "Kurvenausgang öffnen und beschleunigen.", "Zielbogen und Start-/Ziellinie.", "Windschatten oder freie Linie.", "Saubere Runde und Checkpoints.", "Kein neues Hindernis in der Ziellinie.", Vector3(28, 40, 50))
	var water_start: float = float(e[10]) + 30.0
	data.water_window = {"start": water_start, "end": water_start + 54.0, "plane": water_start + 24.0,
		"warning_start": water_start - 80.0, "period": 7.2, "warn": 1.5, "active": 1.7,
		"cycle": 7.2, "warn_s": 1.5, "active_s": 1.7, "recover_s": 1.0,
		"respawn": water_start - 12.0, "lane_centres": [-4.5, 0.0, 4.5]}
	var lip: float = float(e[11]) + 46.0
	var jump: Dictionary = _jump(lip, 18.0, 4.0, 18.0, 30.0, 62.0, 6.0, "shark_bay")
	data.precision_jump = jump
	data.shark_bay = {"start": lip - 90.0, "take_off": lip, "gap_start": lip + 0.2,
		"sea_level": data.sea_level,
		"gap_end": lip + 30.0, "landing_min": 30.0, "landing_max": 62.0,
		"ring_distance": lip + 22.0, "ring_height": 7.2, "ring_radius": 5.0,
		"attack_distance": lip + 24.0, "attack_height": 4.7,
		"warning_start": lip - 90.0, "respawn": lip + 80.0,
		"cycle_seconds": 7.2, "attack_phase": 3.0, "warn": 1.7, "active": 1.0,
		"cycle": 7.2, "prepare_s": 1.3, "warn_s": 1.7, "active_s": 1.0, "recover_s": 3.2,
		"end": lip + 90.0, "reference_ids": ["06", "07"]}
	data.tunnels = [{"start": e[15] + 300.0, "end": e[16] - 30.0, "height": 12.0, "kind": "waterfall"}]
	data.width_keys = [[0.0, 17.0], [95.0, 17.0], [125.0, 14.0], [e[10], 15.0],
		[water_start, 16.0], [water_start + 90.0, 16.0], [lip - 25.0, 14.0],
		[e[12] + 50.0, 14.0], [e[14] - 55.0, 22.0], [e[15] + 90.0, 22.0],
		[e[15] + 145.0, 15.0], [e[16], 15.0], [e[18], 17.0], [data.length, 17.0]]
	# Split before the complete 80-degree harbour turn, not after it. Both
	# routes follow real, differently long arcs around one physical island.
	data.fork = {"start": e[14] - 30.0, "end": e[15] + 90.0,
		"divider": 2.6, "island_center": -2.4, "taper": 25.0,
		"fast_lane": -8.0, "safe_lane": 5.6, "width": 22.0,
		"inner_width": 6.0, "outer_width": 10.8,
		"route_rule": "narrow shorter inner arc; wider longer outer arc; common physical entrance and exit"}
	data.camera_motifs = [{"ref": "01", "distance": 22.0}, {"ref": "02", "distance": e[2] + 20.0},
		{"ref": "04", "distance": e[8] - 55.0}, {"ref": "05", "distance": water_start - 12.0},
		{"ref": "06", "distance": lip - 12.0}, {"ref": "07", "distance": lip + 18.0}]


## Exact island edges for visible mesh, swept contacts and route commitment.
## The taper closes on the same centreline, then opens the unequal road widths.
static func fork_island(fork: Dictionary, distance: float) -> Vector2:
	if fork.is_empty():
		return Vector2.ZERO
	var margin: float = minf(distance - float(fork.start), float(fork.end) - distance)
	if margin <= 0.0:
		return Vector2.ZERO
	var blend: float = smoothstep(0.0, float(fork.get("taper", 20.0)), margin)
	var centre: float = float(fork.get("island_center", 0.0)) * blend
	var half: float = float(fork.divider) * blend
	return Vector2(centre - half, centre + half)


static func _mine_plan(data: Dictionary) -> void:
	var e: Array = data.segment_ends
	_section(data, "entry", "Bergwerkseinfahrt", 0.0, e[3], "H01", "Aus der Berglandschaft die beleuchtete Einfahrt lesen.", "Bergwerksportal und Lampenstaffelung.", "Vor der Einfahrt ruhig einlenken.", "Klarer Übergang in die Höhle.", "Randkontakt kostet Tempo.", Vector3(28, 40, 48))
	_section(data, "spiral", "Kristall-Spiralabfahrt", e[3], e[4], "H02", "Zwei volle Umläufe auf getrennten Ebenen fahren.", "Unteres Deck und Laternenketten sind voraus sichtbar.", "Konstanter Drift oder breite sichere Linie.", "Schwung bis zur Sprungvorbereitung.", "Außenwandkontakt, kein Ebenenwechsel.", Vector3(27, 38, 47))
	_section(data, "precision", "Sprung in den Stollen", e[4], e[5], "H03", "Tempo und seitliche Ausrichtung auf die Tunnelöffnung bringen.", "Prognostizierter Landepunkt und beleuchteter Öffnungsrand.", "Beschleunigen, bremsen oder seitlich nachführen.", "Tatsächliche Landung innerhalb der markierten Fläche.", "Zu kurz, zu weit oder seitlich: sichere Rücksetzung.", Vector3(24, 34, 43))
	_section(data, "speed", "Tiefenrausch ×5", e[5], e[6], "H04", "Im breiten, weit sichtbaren Beschleunigungsbogen bleiben.", "Geschwindigkeitsbogen und durchgehende Kurvenpfeile.", "Gas für fünffaches Referenztempo, Bremse bleibt wirksam.", "Gemessene Weltbewegung erreicht ×5.", "Bremsen bleibt jederzeit möglich.", Vector3(90, 160, 220))
	_section(data, "loop", "Bergwerks-Looping", e[6], e[7], "H05", "Die volle 360-Grad-Fahrbahn durchfahren.", "Loop ist bereits vor dem Beschleunigungsabschnitt sichtbar.", "Mittige Einfahrt und kontrollierte Lenkung.", "Durchgehende Überkopfbewegung bis zur Ausfahrt.", "Zu wenig Tempo führt zur definierten sicheren Rücksetzung.", Vector3(110, 170, 220))
	_section(data, "runout", "Kontrollierter Auslauf", e[7], e[8], "H06", "Tempo vor der Ausfahrtskurve zurücknehmen.", "Drei Bremsbögen und zunehmendes Tageslicht.", "Früh sanft bremsen oder später stärker.", "Normales Karttempo vor engeren Kurven.", "Randkontakt kostet Tempo; keine blinde Kuppe.", Vector3(60, 90, 120))
	_section(data, "daylight", "Wasserfall-Ausfahrt", e[8], e[10], "H06", "Der Bergstraße zurück ins Tageslicht folgen.", "Helle Öffnung, Wasserfall und Talpanorama.", "Panoramaline oder spätere Innenlinie.", "Kontrollierte Rückkehr in die Bergwelt.", "Zusätzliches Bremsen kostet Rundenzeit.", Vector3(30, 42, 50))
	_section(data, "return", "Bergkamm und Heimkehr", e[10], data.length, "H06", "Weite Bergwechselkurven und kurze Überholabschnitte verbinden.", "Steinmarken, Hütten und die Startanlage als Zielpunkt.", "Driftrhythmus oder ruhige Außenlinie.", "Vollständiger Rundenschluss auf demselben Kurs.", "Kein Abkürzen über eine andere Höhlenebene.", Vector3(31, 43, 51))
	var lip: float = float(e[4]) + 196.0
	data.precision_jump = _jump(lip, 20.0, 4.5, 18.0, 36.0, 67.0, 5.4, "mine_precision")
	data.speed_zone = {"start": float(e[5]) + 18.0, "full_start": float(e[5]) + 290.0,
		"full_end": float(e[6]) - 25.0, "end": float(e[8]), "runout_end": float(e[8]),
		"runout_start": float(e[7]), "factor": 5.0, "reference": "same_vehicle_normal_top_speed"}
	data.loop = {"start": e[6], "lane": 0.0, "outer_lane": 85.0, "exit_lane": 0.0,
		"branch": true, "reference_loop": true, "mandatory": true, "radius": 100.0,
		"approach_m": 120.0, "return_m": 228.0, "ring_advance": 12.0, "ring_shift": 24.0,
		"route_advance": float(e[7]) - float(e[6]), "exit_shift": 0.0, "deck_half_width": 9.0,
		"lateral_limit": 7.5, "entry_window": 20.0, "lane_tolerance": 8.2,
		"min_entry_speed": 70.0, "fail_lane": 0.0, "fail_distance": float(e[6]) - 250.0,
		"stunt": true}
	# Route progress compresses the physical loop into its 360m attachment span.
	# Use an explicitly approximate driven length for the design-time estimate;
	# never advertise progress metres / speed as a measured loop traversal time.
	var loop_estimate: float = TAU * 100.0 + Vector2(120.0, 85.0).length() + Vector2(228.0, 109.0).length()
	for section: Dictionary in data.sections:
		if str(section.id) == "loop":
			section.estimated_driving_length = loop_estimate
			section.estimated_seconds = Vector3(loop_estimate / 110.0, loop_estimate / 170.0, loop_estimate / 220.0)
			section.timing_status = "Entwurfswert aus physischem Loopweg; keine gemessene Durchfahrt"
	data.tunnels = [{"start": 335.0, "end": e[3], "height": 16.0, "kind": "entry"},
		{"start": lip + 55.0, "end": float(e[5]) - 12.0, "height": 13.0, "kind": "landing"},
		{"start": e[8], "end": float(e[9]) + 80.0, "height": 18.0, "kind": "exit"}]
	data.width_keys = [[0.0, 18.0], [e[3] - 30.0, 18.0], [e[3] + 30.0, 16.0],
		[e[4] - 30.0, 16.0], [e[4] + 20.0, 16.0], [e[5], 22.0],
		[e[5] + 120.0, 26.0], [e[6] - 35.0, 26.0], [e[6], 18.0],
		[e[7], 18.0], [e[7] + 80.0, 26.0], [e[8] - 40.0, 26.0],
		[e[8], 18.0], [data.length, 18.0]]
	data.camera_motifs = [{"ref": "H04", "distance": float(e[5]) + 100.0},
		{"ref": "H05", "distance": float(e[6]) - 35.0}]


static func _jump(lip: float, ramp_length: float, height: float, gravity: float,
		landing_min: float, landing_max: float, half_width: float, id: String) -> Dictionary:
	var result: Dictionary = {"id": id, "start": lip - ramp_length, "take_off": lip,
		"length": ramp_length, "height": height, "angle": atan2(height, ramp_length),
		"flight_gravity": gravity, "lift_bonus": 0.0, "max_lift": 1000.0,
		"profile": "linear", "precision_jump": true, "spatial_jump": true,
		"gap_start": lip + 0.15, "gap_end": lip + landing_min,
		"landing_min": landing_min, "landing_max": landing_max,
		"landing_half_width": half_width, "landing_slope": 0.0,
		"landing_road_end": lip + landing_max + 30.0}
	result.rival_speed = PRECISION.speed_for_distance((landing_min + landing_max) * 0.5, result)
	return result


static func width_at(id: String, distance: float, _length: float = 0.0) -> float:
	var data: Dictionary = plan(id)
	var d: float = fposmod(distance, float(data.length))
	var keys: Array = data.width_keys
	for index in range(1, keys.size()):
		var a: Array = keys[index - 1]
		var b: Array = keys[index]
		if d <= float(b[0]):
			return lerpf(float(a[1]), float(b[1]), smoothstep(float(a[0]), float(b[0]), d))
	return float(keys[keys.size() - 1][1])


## Add to World's ordinary (-bend * 0.68) roll. The result reaches the
## authored target instead of stacking a second arbitrary bank on the road.
## Positive bend means right turn; rolling about forward then raises its
## outer edge. Deck, collision, vehicle contact and camera all call frame().
static func bank_angle(id: String, distance: float, bend: float) -> float:
	if not has(id):
		return 0.0
	var data: Dictionary = plan(id)
	var e: Array = data.segment_ends
	var d: float = fposmod(distance, float(data.length))
	var start: float = float(e[7]) if id == IDS[0] else float(e[3])
	var end: float = float(e[10]) if id == IDS[0] else float(e[4])
	if d <= start or d >= end:
		return 0.0
	var fade: float = 48.0 if id == IDS[0] else 60.0
	var envelope: float = smoothstep(0.0, fade, minf(d - start, end - d))
	var turn_weight: float = smoothstep(0.002, 0.040, absf(bend))
	var degrees: float = 20.0
	if id == IDS[1]:
		degrees = 10.0 + 2.0 * sin(TAU * 3.0 * (d - start) / (end - start))
	var base: float = clampf(-bend * 0.68, -0.14, 0.14)
	var target: float = signf(bend) * deg_to_rad(degrees)
	return (target - base) * envelope * turn_weight


static func action_plan(world) -> Dictionary:
	var data: Dictionary = plan(str(world.track_id))
	var actions: Dictionary = {"pads": [], "gates": [], "kickers": [data.precision_jump.duplicate(true)],
		"dives": [], "edges": [], "trials": [], "reference_course": true}
	if str(world.track_id) == IDS[0]:
		var e: Array = data.segment_ends
		for d: float in [float(e[5]) + 25.0, float(e[7]) - 40.0, float(e[12]) + 35.0,
				float(e[15]) + 40.0, float(e[16]) + 25.0, float(data.length) - 50.0]:
			var pad_lane: float = -3.5 if d < float(e[16]) else 0.0
			if d >= float(data.fork.start) and d <= float(data.fork.end):
				# The earned exit boost is on the narrow route, never inside its
				# newly widened separating island or on the blind curve entry.
				pad_lane = float(data.fork.fast_lane)
			actions.pads.append({"start": d, "end": d + 6.0, "lateral": pad_lane})
	else:
		for section in data.sections:
			if str(section.id) in ["entry", "return"]:
				var d: float = float(section.start) + 70.0
				actions.pads.append({"start": d, "end": d + 6.0, "lateral": -2.5})
	return actions


static func prepare(world) -> void:
	var data: Dictionary = plan(str(world.track_id)).duplicate(true)
	data.erase("curve")
	world.set_meta(META, data)
	FORK.create(world, data)
	world.action = action_plan(world)
	world.loop_layout = data.loop.duplicate(true)
	world.jump = {}
	world.checkpoint_positions.clear()
	for d: float in data.checkpoints:
		world.checkpoint_positions.append(world.position_at(d))
	world.set_meta("reference_revision", str(data.revision))
	world.set_meta("item_zone_hazards", {str(world.track_id): reserved_ranges(str(world.track_id))})


static func reserved_ranges(id: String) -> Array[Dictionary]:
	var data: Dictionary = plan(id)
	var result: Array[Dictionary] = []
	for key: String in ["water_window", "shark_bay", "precision_jump", "speed_zone", "fork"]:
		var zone: Dictionary = data.get(key, {})
		if zone.is_empty():
			continue
		result.append({"start": float(zone.get("start", 0.0)) - 90.0,
			"end": float(zone.get("end", zone.get("landing_road_end", 0.0))) + 20.0,
			"kind": "reference_" + key})
	return result


static func build(world, geometry_only: bool) -> void:
	prepare(world)
	var environment: Script = load("res://scripts/games/kart_reference_environment.gd")
	environment.build(world, geometry_only)
