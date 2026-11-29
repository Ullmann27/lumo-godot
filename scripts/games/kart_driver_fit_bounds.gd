extends RefCounted
## Generated fit registry for authored driver openings. The source fleet has
## no replaced openings yet, so its own measured mesh boxes remain in use.
## build_tail_passage.py writes verified candidate entries with the GLBs.
const REVISION: String = "original_source_bounds"
const ENTRIES: Dictionary = {}


static func for_design(design: String) -> Dictionary:
	var entry: Dictionary = ENTRIES.get(design, {})
	if entry.is_empty():
		return {}
	return {"target_box": AABB(_vector(entry.target_min), _vector(entry.target_size)),
		"source_box": AABB(_vector(entry.source_min), _vector(entry.source_size)), "revision": REVISION}


static func _vector(values: Array) -> Vector3:
	return Vector3(float(values[0]), float(values[1]), float(values[2]))
