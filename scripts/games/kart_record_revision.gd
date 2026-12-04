extends RefCounted
## Canonical compatibility boundary for records, resumable races and shared ghosts.
## Course changes and the common handling rule are separate provenance fields.
## Old record keys are retained; a new rule selects a new key without migration.

const PHYSICS_REVISION: String = "p20261129-r2"
## Exact before/after World-build survey: warning footprints changed physical
## kickers, boost pads or narrow passages on these sixteen legacy courses.
## Zauberwald and Riesengarten retain their unchanged authored course revision.
const COURSE_REVISIONS: Dictionary = {
	"sonnenhafen": "20261129-r2",
	"bergwelt": "20261129-r2",
	# New action layout candidate; older records remain stored under their own course keys.
	"holo_city": "20261201-r2",
	"crystal_canyon": "20261201-r2",
	"jungle_temple": "20261129-r2",
	"candy_cloud": "20261129-r2",
	"volcano_night": "20261129-r2",
	"winter_sprint": "20261129-r2", # Authored ice footprint replaces the template gap.
	"galaxy_ringway": "20261129-r2",
	"desert_drift": "20261129-r2",
	"learning_lab": "20261129-r2",
	"jungle_emerald_3600": "20261129-r2", # Hazard spacing includes its warning approach.
	"windwerk_3000": "20261129-r2",
	"vulkanexpress_3100": "20261129-r2",
	"wolkensturm_3300": "20261129-r2",
	"kristallflut_2800": "20261129-r2",
	"sternwarte_2700": "20261203-r2",
}


static func annotate(source: Dictionary) -> Dictionary:
	var result: Dictionary = source.duplicate()
	var course: String = str(source.get("course_revision", source.get("track_revision", "")))
	course = str(COURSE_REVISIONS.get(str(source.get("id", "")), course))
	result["course_revision"] = course
	result["physics_revision"] = PHYSICS_REVISION
	result["track_revision"] = combined(course)
	return result


static func combined(course_revision: String) -> String:
	return PHYSICS_REVISION if course_revision.is_empty() else "c%s_%s" % [course_revision, PHYSICS_REVISION]


static func course_from_saved_revision(saved_revision: String) -> String:
	if saved_revision.is_empty():
		return ""
	var physics_token: RegEx = RegEx.create_from_string("^p[0-9]{8}-r[0-9]+$")
	if physics_token.search(saved_revision) != null:
		return ""
	var marker: int = saved_revision.rfind("_p")
	if saved_revision.begins_with("c") and marker > 1:
		if physics_token.search(saved_revision.substr(marker + 1)) != null:
			return saved_revision.substr(1, marker - 1)
	# Older reference saves stored the authored revision without a prefix.
	# Unknown formats remain distinct, instead of silently becoming unversioned.
	return saved_revision


static func can_resume(saved_revision: String, definition: Dictionary, completed: bool = false) -> bool:
	var saved_course := course_from_saved_revision(saved_revision)
	var current_course := str(definition.get("course_revision", ""))
	# The lookout pace changes best times. The road coordinates, checkpoints
	# and lap state are still compatible with a child's unfinished r1 race.
	if definition.get("id") == "sternwarte_2700" and saved_course == "20261203-r1" and current_course == "20261203-r2":
		return true
	return completed or saved_course == current_course
