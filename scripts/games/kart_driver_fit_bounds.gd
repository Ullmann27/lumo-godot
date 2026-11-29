extends RefCounted
## Generated original fit boxes for authored driver openings.
const REVISION: String = "driver_passage_r02"
const ENTRIES: Dictionary = {
	"comet": {
		"target_min": [
			-0.812000036239624,
			-0.38700002431869507,
			-2.421999931335449
		],
		"target_size": [
			1.8639999628067017,
			0.8680000305175781,
			2.4600000381469727
		],
		"source_min": [
			-0.47729501128196716,
			-0.11010699719190598,
			-0.22241200506687164
		],
		"source_size": [
			0.9526370167732239,
			0.22119099646806717,
			0.4448240101337433
		],
		"original_fleet_sha256": "897d9642f05fc42f689ac334a6890d34c21fede82af02dc66b184443c9889517",
		"original_meshy_sha256": "8feb17e921ee2c64a1cfafdb2fff305701d24256ffdc054726d7d743f0669381",
		"authored_meshy_sha256": "d4cddf2d37620c34bec36f0f68a541f3be0fb6b6945d0db2ee29e8464e1e99f1"
	}
}

static func for_design(design: String) -> Dictionary:
	var entry: Dictionary = ENTRIES.get(design, {})
	if entry.is_empty():
		return {}
	return {"target_box": AABB(_vector(entry.target_min), _vector(entry.target_size)),
		"source_box": AABB(_vector(entry.source_min), _vector(entry.source_size)), "revision": REVISION}

static func _vector(values: Array) -> Vector3:
	return Vector3(float(values[0]), float(values[1]), float(values[2]))
