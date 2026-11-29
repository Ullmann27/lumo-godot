extends RefCounted
## Canonical compatibility boundary for records, resumable races and shared ghosts.
## Course changes and the common handling rule are separate provenance fields.
## Old record keys are retained; a new rule selects a new key without migration.

const PHYSICS_REVISION: String = "p20261129-r2"
const COURSE_REVISIONS: Dictionary = {
	"winter_sprint": "20261129-r2", # Authored ice footprint replaces the template gap.
	"jungle_emerald_3600": "20261129-r2", # Hazard spacing includes its warning approach.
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
