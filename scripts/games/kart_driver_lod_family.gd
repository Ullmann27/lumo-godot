extends RefCounted
## Populated only by the reproducible opened-hull LOD authoring pipeline.
## An empty registry retains existing assets until a reviewed family is installed.
const REVISION := "opened_hull_coherent_lods_r02"
const ENTRIES: Dictionary = {}


static func for_design(design: String) -> Dictionary:
	return ENTRIES.get(design, {}).duplicate(true)
