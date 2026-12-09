extends RefCounted
## Expedition-only geometry policy. Graphics choices still come from
## PerformanceManager; the calculation never changes a body transform.
const UPDATE_INTERVAL := 0.20
const LEVELS := [Vector2i(16, 8), Vector2i(40, 20)]
const HYSTERESIS := 8.0
const PROFILE_LEVELS := {
	"low": {"medium": 54.0, "near": INF, "cap": 1, "shrink": 2},
	"medium": {"medium": 50.0, "near": 148.0, "cap": 2, "shrink": 1},
	"high": {"medium": 44.0, "near": 110.0, "cap": 2, "shrink": 1},
}

var profile: Dictionary = PROFILE_LEVELS.medium
var clock := 0.0
var entries: Array[Dictionary] = []

func attach(objects: Array[Node3D]) -> void:
	for node in objects:
		if node is MeshInstance3D and node.mesh is SphereMesh:
			var shape := node.mesh as SphereMesh
			entries.append({"node": node, "base": shape, "variants": [null, null, shape], "level": 2})

func set_profile(name: String) -> void:
	profile = PROFILE_LEVELS.get(name, PROFILE_LEVELS.medium)
	clock = 0.0

func render_shrink() -> int:
	return profile.shrink

func due(delta: float) -> bool:
	clock -= maxf(delta, 0.0)
	if clock > 0.0:
		return false
	clock = UPDATE_INTERVAL
	return true

func update(camera: Camera3D, viewport_height: float) -> void:
	if not is_instance_valid(camera) or viewport_height < 2.0:
		return
	var current_position := camera.position
	var focal_height := viewport_height / tan(deg_to_rad(camera.fov) * 0.5)
	for state: Dictionary in entries:
		var obj: MeshInstance3D = state.node
		var preferred: SphereMesh = state.base
		var distance := current_position.distance_to(obj.position)
		var diameter := focal_height * preferred.radius / maxf(preferred.radius, distance)
		var former: int = state.level
		var level := _select_level(diameter, former)
		if level == former:
			continue
		var variants: Array = state.variants
		if variants[level] == null:
			# Preserve exact texture material and local dimensions, never compute a
			# coarser radius or modify the original Mesh resource in place.
			var mesh := preferred.duplicate(false) as SphereMesh
			var detail: Vector2i = LEVELS[level]
			mesh.radial_segments = mini(preferred.radial_segments, detail.x)
			mesh.rings = mini(preferred.rings, detail.y)
			variants[level] = mesh
		obj.mesh = variants[level]
		state.level = level

func _select_level(pixels: float, previous: int) -> int:
	var high_limit: float = profile.near + (HYSTERESIS if previous != 2 else -HYSTERESIS)
	var medium_limit: float = profile.medium + (HYSTERESIS if previous == 0 else -HYSTERESIS)
	if pixels >= high_limit:
		return profile.cap
	if pixels >= medium_limit:
		return 1
	return 0
