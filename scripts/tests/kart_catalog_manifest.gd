extends SceneTree
## Export the active production catalog through the running engine. The host
## executes this same external probe against the APK's isolated resource pack.
const CATALOG = preload("res://scripts/games/kart_catalog.gd")
const TRACKS = preload("res://scripts/games/kart_tracks.gd")
var failures: Array[String] = []


func _initialize() -> void:
	var output: String = ""
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--report="):
			output = argument.trim_prefix("--report=")
	if output.is_empty():
		push_error("[KartCatalogManifest] A --report path is required")
		quit(1)
		return
	var tracks: Array[Dictionary] = []
	var ids: Dictionary = {}
	for entry: Dictionary in CATALOG.TRACKS:
		var id: String = str(entry.get("id", ""))
		var title: String = str(entry.get("name", ""))
		if id.is_empty() or title.is_empty() or ids.has(id):
			failures.append("Missing or duplicate catalog identity: " + id)
			continue
		ids[id] = true
		if not TRACKS.IDS.has(id):
			failures.append("Catalog has no actual course definition: " + id)
			continue
		var definition: Dictionary = TRACKS.definition(id)
		var revision: String = str(definition.get("track_revision", ""))
		if str(definition.get("id", "")) != id or revision.is_empty():
			failures.append("Missing course identity or record revision: " + id)
		tracks.append({"id": id, "name": title, "record_revision": revision,
			"course_revision": str(definition.get("course_revision", ""))})
	for id: String in TRACKS.IDS:
		if not ids.has(id):
			failures.append("Course has no selectable catalog entry: " + id)
	for required: String in ["apex_lagune", "tiefenrausch"]:
		if not ids.has(required):
			failures.append("Required reference course is absent: " + required)
	var report: Dictionary = {"schema": 1, "engine": Engine.get_version_info().string,
		"catalog_source": "res://scripts/games/kart_catalog.gd", "count": tracks.size(),
		"tracks": tracks, "passed": failures.is_empty(), "failures": failures,
		"scope": "Active catalog, definitions and record namespaces; no played-lap or device claim"}
	var directory_error: Error = DirAccess.make_dir_recursive_absolute(output.get_base_dir())
	if directory_error != OK and directory_error != ERR_ALREADY_EXISTS:
		push_error("[KartCatalogManifest] Cannot create output directory")
		quit(1)
		return
	var file: FileAccess = FileAccess.open(output, FileAccess.WRITE)
	if file == null:
		push_error("[KartCatalogManifest] Cannot write manifest")
		quit(1)
		return
	var serialized: String = JSON.stringify(report, "\t") + "\n"
	file.store_string(serialized)
	file.close()
	if FileAccess.get_file_as_string(output) != serialized:
		push_error("[KartCatalogManifest] Written manifest differs from runtime data")
		quit(1)
		return
	for failure: String in failures:
		push_error("[KartCatalogManifest] " + failure)
	print("[KartCatalogManifest] %s tracks=%d" % ["PASS" if failures.is_empty() else "FAIL", tracks.size()])
	quit(0 if failures.is_empty() else 1)
