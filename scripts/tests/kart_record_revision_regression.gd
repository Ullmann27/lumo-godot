extends SceneTree
## Persistence and compatibility regression; no renderer or device-performance claim.
const TRACKS = preload("res://scripts/games/kart_tracks.gd")
const REVISIONS = preload("res://scripts/games/kart_record_revision.gd")
const RECORDS = preload("res://scripts/games/kart_records.gd")
const CODEC = preload("res://scripts/games/kart_friends/kart_ghost_codec.gd")
const PASSAGES = preload("res://scripts/games/kart_passages.gd")
const THRILLS = preload("res://scripts/games/kart_track_thrills.gd")
var checks: int = 0
var failures: Array[String] = []


class GeometryFixture extends RefCounted:
	func reset_transform(distance: float, lane: float) -> Transform3D:
		return Transform3D(Basis.IDENTITY, Vector3(distance, 0.0, lane))


func _initialize() -> void:
	for id: String in TRACKS.IDS:
		var definition: Dictionary = TRACKS.definition(id)
		_check(str(definition.physics_revision) == REVISIONS.PHYSICS_REVISION, id + ": common handling revision")
		_check(str(definition.track_revision) == REVISIONS.combined(str(definition.course_revision)), id + ": canonical combined key")
		_check(definition == REVISIONS.annotate(definition), id + ": annotation is idempotent")
		_check(definition.track_revision == TRACKS.definition(id).track_revision, id + ": stable repeated lookup")
		var same_course_older_physics: String = "p20261001-r1" if str(definition.course_revision).is_empty() else "c%s_p20261001-r1" % definition.course_revision
		_check(REVISIONS.can_resume(same_course_older_physics, definition), id + ": same course resumes after handling update")
		_check(REVISIONS.can_resume("", definition) == str(definition.course_revision).is_empty(), id + ": legacy position resumes only on unchanged course")
		_check(REVISIONS.can_resume("earlier-incompatible-course", definition, true), id + ": completed result remains available for reward acknowledgement")
		if id in ["zauberwald", "riesengarten_2400"]:
			_check(definition.course_revision == "", id + ": actual unchanged World plan keeps its course revision")
		elif TRACKS.REFERENCES.has(id):
			var authored_revision: String = "20261129-r3" if id == "apex_lagune" else "20261129-r2"
			_check(definition.course_revision == authored_revision, id + ": independently versioned reference geometry retained")
		elif id in ["holo_city", "crystal_canyon"]:
			_check(definition.course_revision == "20261201-r2", id + ": new action layout revision")
			_check(not REVISIONS.can_resume(REVISIONS.combined("20261129-r2"), definition), id + ": previous race layout is not resumed")
			_check(not REVISIONS.can_resume(REVISIONS.combined("20261201-r1"), definition), id + ": unfinished pre-repair race is not resumed")
			_check(REVISIONS.can_resume(REVISIONS.combined("20261201-r1"), definition, true), id + ": completed pre-repair reward is retained")
		elif id == "sternwarte_2700":
			var original := REVISIONS.combined("20261203-r1")
			_check(definition.course_revision == "20261203-r2", id + ": lookout pace has its own record key")
			_check(REVISIONS.can_resume(original, definition), id + ": unfinished lookout r1 race resumes")
			_check(REVISIONS.can_resume(original, definition, true), id + ": completed r1 reward remains available")
			_check_records(id, original)
		elif id == "dino_schlucht":
			var original := REVISIONS.combined("20261204-r1")
			_check(definition.course_revision == "20261206-r2", id + ": changed road profile has its own record key")
			_check(not REVISIONS.can_resume(REVISIONS.combined("20261129-r2"), definition), id + ": a World-plan position is not resumed on the new course")
			_check(not REVISIONS.can_resume(original, definition), id + ": pre-repair active race is not resumed")
			_check(REVISIONS.can_resume(original, definition, true), id + ": completed pre-repair reward stays available")
			_check_records(id, original)
		elif id == TRACKS.PORTAL_ID:
			# The Portal-Expedition has had its own course key since 08.12.; the
			# banked space curve of 11.12. changes the road again.
			var before_bank := REVISIONS.combined("20261208-portal1")
			_check(definition.course_revision == "20261211-portal2", id + ": banked space curve has its own record key")
			_check(not REVISIONS.can_resume(before_bank, definition), id + ": a race on the flat portal road is not resumed")
			_check(REVISIONS.can_resume(before_bank, definition, true), id + ": completed pre-bank reward stays available")
			_check_records(id, before_bank, PASSAGES.ghost_suffix(id) + "_" + before_bank.validate_filename())
		else:
			_check(definition.course_revision == "20261129-r2", id + ": actual changed World plan is versioned")
	var previous_reference_revision: String = REVISIONS.combined("20261129-r2")
	var apex_definition: Dictionary = TRACKS.definition("apex_lagune")
	var mine_definition: Dictionary = TRACKS.definition("tiefenrausch")
	_check(not REVISIONS.can_resume(previous_reference_revision, apex_definition), "Apex r2 active position cannot resume on the changed coastal S")
	_check(REVISIONS.can_resume(previous_reference_revision, mine_definition), "Unchanged Mine r2 position remains resumable")
	_check(REVISIONS.can_resume(previous_reference_revision, apex_definition, true), "Completed Apex r2 reward remains acknowledgeable")
	_check(str(apex_definition.track_revision) != previous_reference_revision, "Apex r3 selects a separate record epoch")
	_check_records("apex_lagune", previous_reference_revision)
	var source: Dictionary = {"id": "fixture", "name": "fixture", "track_revision": "older-course", "points": PackedVector3Array([Vector3(1, 2, 3)])}
	var before: Dictionary = source.duplicate(true)
	var annotated: Dictionary = REVISIONS.annotate(source)
	_check(source == before, "annotation cannot mutate an authored definition")
	_check(annotated.course_revision == "older-course", "unknown authored revision survives")
	_check(annotated.points == before.points, "revision does not change geometry")
	_check(REVISIONS.combined("r1") != REVISIONS.combined("r2"), "course revisions separate record keys")
	_check(REVISIONS.combined("") != "", "unchanged geometry still receives the changed physics revision")
	_check(REVISIONS.course_from_saved_revision("") == "", "unversioned legacy save has no authored course revision")
	_check(REVISIONS.course_from_saved_revision("p20261129-r2") == "", "physics-only save has no authored course revision")
	_check(REVISIONS.course_from_saved_revision("c20261129-r2_p20261129-r2") == "20261129-r2", "combined save exposes its actual course revision")
	_check(REVISIONS.course_from_saved_revision("20261129-r1") == "20261129-r1", "old reference save format is preserved")
	_check(REVISIONS.can_resume("20261129-r1", {"course_revision": "20261129-r1"}), "old reference format can resume its unchanged course")
	_check(not REVISIONS.can_resume("20261129-r1", {"course_revision": "20261129-r2"}), "changed reference geometry rejects old active position")
	_check(not REVISIONS.can_resume("c_p20261129-r2", {"course_revision": ""}), "malformed course prefix does not become unversioned")
	_check(not REVISIONS.can_resume("unknown-format", {"course_revision": ""}), "unknown revision does not silently pass")
	for id: String in ["winter_sprint", "jungle_emerald_3600", "apex_lagune", "tiefenrausch", "sonnenhafen", "zauberwald", "riesengarten_2400"]:
		_check_records(id)
		_check_shared_ghost(id)
	var report: Dictionary = {"engine": Engine.get_version_info().string, "checks": checks,
		"failures": failures, "passed": failures.is_empty(), "physics_revision": REVISIONS.PHYSICS_REVISION,
		"course_overrides": REVISIONS.COURSE_REVISIONS, "scope": "Real ConfigFile persistence and ghost codec; no race or renderer acceptance"}
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--report="):
			var path: String = argument.trim_prefix("--report=")
			DirAccess.make_dir_recursive_absolute(path.get_base_dir())
			var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
			if file == null:
				_check(false, "report can be written")
			else:
				file.store_string(JSON.stringify(report, "\t") + "\n")
	print("[KartRecordRevisions] %s %d checks" % ["PASS" if failures.is_empty() else "FAIL", checks])
	quit(0 if failures.is_empty() else 1)


func _check_records(id: String, previous_reference_revision: String = "20261129-r1", previous_suffix: String = "") -> void:
	# This unique injected file uses the real save method without touching the
	# application's records or another test's user data.
	var path: String = "user://revision-fixture-%d-%d-%s.cfg" % [OS.get_process_id(), Time.get_ticks_usec(), id]
	_check(not FileAccess.file_exists(path), id + ": isolated persistence fixture")
	var old_suffix: String = PASSAGES.ghost_suffix(id) + ("_s2" if THRILLS.has(id) else "")
	if TRACKS.REFERENCES.has(id):
		old_suffix += "_" + previous_reference_revision
	if not previous_suffix.is_empty():
		# The exact key the previous course revision wrote.
		old_suffix = previous_suffix
	var old_key: String = "%s%s_comet_flott_v3" % [id, old_suffix]
	var old_frames: Array = [[0.0, Vector3.ZERO, Vector3.ZERO, 0.0, 20.0], [10.0, Vector3(20, 0, 0), Vector3.ZERO, 0.0, 20.0]]
	var saved: ConfigFile = ConfigFile.new()
	saved.set_value("times", old_key, 11.0)
	saved.set_value("ghosts", old_key, old_frames)
	saved.set_value("profile", "unlocks", ["fox", "comet"])
	_check(saved.save(path) == OK, id + ": legacy data saved")
	var records: RefCounted = RECORDS.new(path)
	records.begin(id, "comet", "flott")
	var new_key: String = records.record_key
	_check(new_key != old_key and new_key.contains(str(TRACKS.definition(id).track_revision)), id + ": selects a fresh compatible key")
	_check(records.previous_best == 0.0 and records.replay.is_empty(), id + ": legacy ghost and best time are not replayed")
	_check(records.earned_unlocks == ["fox", "comet"], id + ": unlocked content survives")
	records.capture(0.1, 0.0, Vector3.ZERO, Vector3.ZERO, 0.0, 22.0)
	records.capture(0.1, 10.0, Vector3(22, 0, 0), Vector3.ZERO, 0.0, 22.0)
	_check(not records.finish(12.0, false), id + ": invalid race cannot write a record")
	_check(records.finish(12.0, true), id + ": valid new-rule record persists")
	var reloaded: RefCounted = RECORDS.new(path)
	reloaded.begin(id, "comet", "flott")
	_check(reloaded.previous_best == 12.0 and reloaded.replay.size() == 2, id + ": new rule record reloads")
	var preserved: ConfigFile = ConfigFile.new()
	_check(preserved.load(path) == OK, id + ": saved config remains readable")
	_check(preserved.get_value("times", old_key) == 11.0, id + ": old best time is preserved")
	_check(preserved.get_value("ghosts", old_key) == old_frames, id + ": old ghost data is preserved")
	_check(preserved.get_value("profile", "unlocks") == ["fox", "comet"], id + ": profile is preserved after new record")
	_check(preserved.get_value("times", new_key) == 12.0, id + ": both record generations coexist")
	_check(DirAccess.remove_absolute(path) == OK, id + ": only the owned fixture is removed")


func _check_shared_ghost(id: String) -> void:
	var geometry: RefCounted = GeometryFixture.new()
	var current: String = CODEC.track_version(geometry, id, 100.0)
	var previous_parts := PackedStringArray(["200"])
	for index in range(48):
		var origin: Vector3 = geometry.reset_transform(100.0 * float(index) / 48.0, 0.0).origin
		previous_parts.append("%d,%d,%d" % [roundi(origin.x * 2.0), roundi(origin.y * 2.0), roundi(origin.z * 2.0)])
	var suffix: String = str(PASSAGES.ghost_suffix(id)).trim_prefix("_")
	var previous: String = (suffix if not suffix.is_empty() else "v") + ":" + ",".join(previous_parts).sha256_text().substr(0, 10)
	_check(current != previous, id + ": same centreline cannot accept a previous handling-rule ghost")
	_check(current == CODEC.track_version(geometry, id, 100.0), id + ": current shared version is deterministic")
	_check(RegEx.create_from_string(CODEC.VERSION_PATTERN).search(current) != null, id + ": version fits the unchanged transport contract")
	var frames: Array = [[0.0, Vector3.ZERO, Vector3.ZERO, 0.0, 20.0], [10.0, Vector3(20, 0, 0), Vector3.ZERO, 0.0, 20.0]]
	var meta: Dictionary = {"track": id, "track_version": current, "driver": "fox", "kart": "comet", "difficulty": "flott", "name": "Lumo", "time": 12.0}
	var encoded: Dictionary = CODEC.encode(frames, meta)
	_check(bool(encoded.ok), id + ": revised ghost can be encoded")
	if bool(encoded.ok):
		var decoded: Dictionary = CODEC.decode(encoded.bytes)
		_check(bool(decoded.ok) and str(decoded.get("meta", {}).get("track_version", "")) == current, id + ": revised ghost round trip retains compatibility key")


func _check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)
		push_error("[KartRecordRevisions] " + message)
