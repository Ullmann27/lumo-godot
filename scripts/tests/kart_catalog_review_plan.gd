extends RefCounted
## Test-only visual sampling of the actual first lap. This helper neither moves
## a vehicle nor changes a camera, obstacle, surface, light or race clock.
## Every target comes from the finished world's resolved placement metadata.
## Missing content is an error; a desired design coordinate is never substituted.
const REVISION := "20261129-legacy-review-v1"
const LANDMARK_LEAD_M := 42.0
const MIN_VIEW_SEPARATION_M := 100.0
const SELECTORS: Dictionary = {
	"sonnenhafen": {"source": "passage_plan", "id": "hafenschranke", "anchor": "plane", "offset": -24.0, "focus": "Hafenschranke und freie Außenlinie"},
	"zauberwald": {"source": "passage_plan", "id": "wurzelboegen", "anchor": "zone_start", "offset": -2.0, "focus": "Wurzelbögen und Fahrbahntrennung"},
	"bergwelt": {"source": "thrill_plan", "id": "wolkenspalt", "anchor": "start", "offset": -24.0, "focus": "Wolkenspalt mit Absprung und Landung"},
	"holo_city": {"source": "passage_plan", "id": "lichtweiche", "anchor": "plane", "offset": -24.0, "focus": "Lichtweiche vor der Skyline"},
	"crystal_canyon": {"source": "passage_plan", "id": "amethystkehre", "anchor": "zone_start", "offset": -2.0, "focus": "Amethyst-Doppelkurve"},
	"jungle_temple": {"source": "passage_plan", "id": "steintor", "anchor": "plane", "offset": -24.0, "focus": "Steintor und befahrbare Ausweichlinie"},
	"candy_cloud": {"source": "passage_plan", "id": "zuckerwellen", "anchor": "zone_start", "offset": 4.0, "focus": "Erste Zuckerwelle und folgende Höhen"},
	"volcano_night": {"source": "passage_plan", "id": "lavapuls", "anchor": "plane", "offset": -24.0, "focus": "Lavapuls und freie Basaltspur"},
	"winter_sprint": {"source": "track_pieces", "id": "authored_winter_ice", "anchor": "start", "offset": -30.0, "focus": "Sichtbares Eis links und griffige Schneespur rechts"},
	"galaxy_ringway": {"source": "passage_plan", "id": "planetenring", "anchor": "zone_start", "offset": -2.0, "focus": "Planeten-Doppelkurve und Ausgang"},
	"desert_drift": {"source": "passage_plan", "id": "oasenkehre", "anchor": "zone_start", "offset": -2.0, "focus": "Enger werdende Oasenkehre"},
	"learning_lab": {"source": "passage_plan", "id": "transportroboter", "anchor": "plane", "offset": -24.0, "focus": "Bolti, Warnung und freie Spur"},
	"jungle_emerald_3600": {"source": "passage_plan", "id": "kronenbruecke", "anchor": "deck_start", "offset": -20.0, "focus": "Kronenbrücke aus der normalen Anfahrt"},
	"riesengarten_2400": {"source": "passage_plan", "id": "kuerbis", "anchor": "zone_start", "offset": -18.0, "focus": "Kürbisöffnung und breiter Außenweg"},
	"windwerk_3000": {"source": "action.trials", "id": "weichen", "anchor": "start", "offset": -20.0, "focus": "Weichenwerk und erkennbare Fahrentscheidung"},
	"vulkanexpress_3100": {"source": "passage_plan", "id": "dampfgeysire", "anchor": "plane", "offset": -24.0, "focus": "Dampfgeysire und angekündigte freie Seite"},
	"wolkensturm_3300": {"source": "passage_plan", "id": "gabel", "anchor": "zone_start", "offset": -10.0, "focus": "Skyway-Gabel, Lobby und breite Außenbahn"},
	"kristallflut_2800": {"source": "passage_plan", "id": "fontaenen", "anchor": "plane", "offset": -24.0, "focus": "Fontänenplatz mit Wasserwarnung"},
	"sternwarte_2700": {"source": "passage_plan", "id": "gratweg", "anchor": "zone_start", "offset": -10.0, "focus": "Gabelung Gratweg und breite Gipfelstraße"}
}


static func has(track_id: String) -> bool:
	return SELECTORS.has(track_id)


static func plan(world) -> Dictionary:
	var id: String = str(world.track_id)
	var result: Dictionary = {"track": id, "revision": REVISION, "supported": has(id),
		"views": [], "errors": [], "camera": "unchanged gameplay chase",
		"capture_rule": "actual first forward passage; unchanged input controller and race clock",
		"visual_acceptance": "NOT_REVIEWED", "device_performance": "NOT_MEASURED"}
	if not has(id):
		return result
	var length: float = float(world.length)
	if not is_finite(length) or length <= 200.0:
		result.errors.append("Invalid resolved world length.")
		return result
	result["track_length_m"] = length
	var mechanic: Dictionary = _mechanic(world, SELECTORS[id], result.errors)
	if not mechanic.is_empty():
		result.views.append(mechanic)
	var landmark: Dictionary = _landmark(world, mechanic, result.errors)
	if not landmark.is_empty():
		result.views.append(landmark)
	result.views.sort_custom(func(a, b): return float(a.distance) < float(b.distance))
	for view: Dictionary in result.views:
		view["screenshot_stem"] = id + "_catalog_" + str(view.key)
		if not is_finite(float(view.distance)) or float(view.distance) < 40.0 or float(view.distance) >= length - 40.0:
			result.errors.append("View outside the first-lap review corridor: " + str(view.key))
	if result.views.size() != 2:
		result.errors.append("Two resolved, independently placed review views are required.")
	return result


static func _mechanic(world, selector: Dictionary, errors: Array) -> Dictionary:
	var source: String = str(selector.source)
	var entries: Variant
	if source == "action.trials":
		entries = world.action.get("trials", [])
	else:
		entries = world.get_meta(source, [])
	if not entries is Array:
		errors.append("Resolved metadata is not an Array: " + source)
		return {}
	var matches: Array = []
	for value: Variant in entries:
		if not value is Dictionary:
			continue
		var entry: Dictionary = value
		var selected: bool = str(entry.get("id", "")) == str(selector.id)
		if source == "action.trials":
			selected = str(entry.get("kind", "")) == str(selector.id)
		elif source == "track_pieces":
			var params: Dictionary = entry.get("params", {})
			selected = str(entry.get("type", "")) == "hazard_zone" and str(params.get("kind", "")) == "ice" and bool(params.get("authored_surface", false))
		if selected:
			matches.append(entry)
	if matches.size() != 1:
		errors.append("Expected exactly one resolved " + source + "/" + str(selector.id) + "; found " + str(matches.size()))
		return {}
	var entry: Dictionary = matches[0]
	var anchor_key: String = str(selector.anchor)
	if not entry.has(anchor_key):
		errors.append("Missing resolved metre anchor: " + source + "/" + str(selector.id) + "/" + anchor_key)
		return {}
	var anchor: float = float(entry[anchor_key])
	return {"key": "mechanic", "focus": str(selector.focus),
		"distance": anchor + float(selector.offset), "source": source,
		"feature_id": str(selector.id), "anchor_key": anchor_key, "anchor_m": anchor,
		"offset_m": float(selector.offset), "resolved_entry": entry.duplicate(true),
		"review_questions": ["Is the next decision visible from the racing camera?",
			"Do decoration, surface and active warning have distinct visual priorities?",
			"Is the landing or safe alternative readable before commitment?"]}


static func _landmark(world, mechanic: Dictionary, errors: Array) -> Dictionary:
	var report: Dictionary = world.get_meta("catalog_quality_pass", {})
	var sites: Array = report.get("sites", [])
	if sites.is_empty():
		errors.append("No actually built catalog_quality_pass site is available.")
		return {}
	var length: float = float(world.length)
	var indices: Array = [int(sites.size() / 2), sites.size() - 1, 0]
	for index in range(sites.size()):
		if not indices.has(index):
			indices.append(index)
	for index: int in indices:
		var site: Dictionary = sites[index]
		if not site.has("distance"):
			continue
		var anchor: float = float(site.distance)
		var distance: float = anchor - LANDMARK_LEAD_M
		if distance < 90.0 or distance > length - 90.0:
			continue
		if not mechanic.is_empty() and absf(distance - float(mechanic.distance)) < MIN_VIEW_SEPARATION_M:
			continue
		var view: Dictionary = {"key": "landmark", "focus": str(report.get("name", "Built catalog landmark")),
			"distance": distance, "source": "catalog_quality_pass.sites", "site_index": index,
			"anchor_m": anchor, "offset_m": -LANDMARK_LEAD_M,
			"theme": str(report.get("theme", "")), "resolved_site": site.duplicate(true),
			"review_questions": ["Does the authored landmark belong to this landscape?",
				"Are road, vehicle, foreground and background clearly separated?",
				"Are scale, silhouette, materials and nearby geometry coherent?"]}
		return view
	errors.append("No actually built landmark has a separate first-lap review approach.")
	return {}


## Progress is the controller's unwrapped travelled course coordinate. Passing a
## rescue or restore is explicitly excluded by the caller's before/after counter.
## Returning true does not certify the image, frame time or gameplay.
static func crossed(view: Dictionary, before: float, after: float, length: float,
		same_reset_count: bool) -> bool:
	if not same_reset_count or not is_finite(before) or not is_finite(after):
		return false
	if before < 0.0 or after >= length or after <= before:
		return false
	var target: float = float(view.distance)
	return before < target and after >= target
