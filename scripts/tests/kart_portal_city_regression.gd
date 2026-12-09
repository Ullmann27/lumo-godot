extends SceneTree

const CITY_PATH := "res://scripts/games/kart_portal/portal_city.gd"
const ROAD := preload("res://scripts/games/kart_portal/portal_road.gd")
var checks := 0
var problems: PackedStringArray = []
func _initialize() -> void:
	call_deferred("_run")

func _check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		problems.append(label)

func _run() -> void:
	if not ResourceLoader.exists(CITY_PATH):
		printerr("[PortalCity] Missing city runtime")
		quit(1)
		return
	var city = load(CITY_PATH)
	var curve := ROAD.make_curve()
	var high: Node3D = city.build(curve, false)
	var low: Node3D = city.build(curve, true)
	root.add_child(high)
	root.add_child(low)
	var gate := high.get_node_or_null("Startbogen/Originalmodell")
	var landmark := high.get_node_or_null("CityLandmark/Originalmodell")
	var portal := high.get_node_or_null("Dschungelportal/Originalmodell")
	_check(gate != null and gate.get_child_count() > 0, "Originaler Startbogen importiert")
	_check(landmark != null and landmark.get_child_count() > 0, "Originale LUMO-City-Silhouette importiert")
	_check(portal != null and portal.get_child_count() > 0, "Originales Holo-City-Portal importiert")
	_check(high.get_node("Dschungelportal").position.distance_to(curve.sample_baked(600.0, true)) < 0.02,
		"Portal folgt tatsächlicher Fahrbahn an der Weltgrenze")
	_check(high.get_node("Dschungelportal/Originalmodell").scale.x * 11.8 > 2.0 * ROAD.HALF_WIDTH,
		"Importierter lichter Korridor deckt die ganze Fahrbahn ab")
	_check(high.get_node("Dschungelportal").get_meta("model_path") != low.get_node("Dschungelportal").get_meta("model_path"),
		"Low verwendet tatsächlich die separate LOD-Datei")
	for idx in range(3):
		_check(high.has_node("Turbo%d" % (idx + 1)), "sichtbares Turbofeld %d" % idx)
	for lap in range(3):
		var state := {}
		var at: float = float(lap) * curve.get_baked_length()
		var hit: PackedInt32Array = city.turbo_crossings(at + 91.0, at + 160.0, 0.0, 0.0, curve.get_baked_length(), state)
		_check(hit.size() == 3, "drei gestapelte Felder in Runde %d" % lap)
		_check(city.turbo_crossings(at + 91.0, at + 160.0, 0.0, 0.0, curve.get_baked_length(), state).is_empty(),
			"gleiche Runde zählt nicht zweimal")
		_check(city.turbo_crossings(at + 91.0, at + 160.0, 6.0, 6.0, curve.get_baked_length(), {}).is_empty(),
			"Außen bleibt freiwillige Umfahrung")
		_check(city.turbo_crossings(at + 160.0, at + 91.0, 0.0, 0.0, curve.get_baked_length(), {}).is_empty(),
			"Rückwärts kein Turbo")
		_check(city.turbo_crossings(at + 91.0, at + 160.0, 0.0, 0.0, curve.get_baked_length(), {}, true).is_empty(),
			"Rücksetzer vergibt keinen Turbo")
	_check(city.turbo_crossings(91.0, 600.0, 0.0, 0.0, curve.get_baked_length(), {}).is_empty(),
		"ungültiger Sprung über halben Stadtteil wird verworfen")
	high.queue_free()
	low.queue_free()
	await process_frame
	print("[PortalCity] %d checks, %d failures" % [checks, problems.size()])
	for issue in problems:
		printerr(issue)
	quit(0 if problems.is_empty() else 1)
