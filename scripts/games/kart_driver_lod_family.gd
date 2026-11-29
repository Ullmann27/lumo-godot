extends RefCounted
## Generated coherent derivatives of the same opened near hull.
const REVISION: String = "opened_hull_coherent_lods_r02"
const ENTRIES: Dictionary = {
	"comet": {
		"near_path": "res://assets/kart/production/meshy/comet.glb",
		"near_sha256": "d4cddf2d37620c34bec36f0f68a541f3be0fb6b6945d0db2ee29e8464e1e99f1",
		"material_slots": [
			0,
			1
		],
		"paths": [
			"res://assets/kart/production/tail_passage/lods/comet_lod1.glb",
			"res://assets/kart/production/tail_passage/lods/comet_lod2.glb"
		],
		"sha256": [
			"e15eb26856ad9e7594d345a18003b9d12ad06dbe5fc05cbaec4cfbb1dff78856",
			"8263c7394aac54d4261adae9110aca207b5f4be2a24404d14e547aa884360af3"
		],
		"triangles": [
			9976,
			5676
		]
	}
}

static func for_design(design: String) -> Dictionary:
	return ENTRIES.get(design, {}).duplicate(true)
