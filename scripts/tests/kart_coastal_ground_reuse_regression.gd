extends SceneTree
## Apex coastal ground: reuse of identical border sections between adjacent
## 6 m strips. Compares the production builder with an unchanged verbatim copy
## of the previous loop on the same real Apex world, in the same process:
## identical chunk names, vertex/normal/UV/index arrays and chunk count, then a
## direct alternating CPU comparison. Headless CPU time only; no FPS, GPU or
## device claim.
const WORLD = preload("res://scripts/games/kart_world.gd")
const ENV = preload("res://scripts/games/kart_reference_environment.gd")
const COURSES = preload("res://scripts/games/kart_reference_courses.gd")
const ROUNDS: int = 5

var failures: Array[String] = []
var checks: int = 0
var reference_calls: int = 0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		push_error(message)


func _run() -> void:
	_check(Engine.get_version_info().string.begins_with("4.6.3"), "Required runtime: Godot 4.6.3")
	var world = WORLD.new()
	root.add_child(world)
	world.build(false, "apex_lagune", true)
	var data: Dictionary = world.get_meta(COURSES.META)
	# Correctness: production vs. previous loop on the identical world.
	var produced: Node3D = _production(world, data)
	var reference := Node3D.new()
	_reference_coastal_ground(world, data, reference)
	_check(reference_calls == _reference_call_count(world, data), "Oracle call count matches the strip model")
	var produced_meta: int = int(world.get_meta("reference_connected_coast_chunks"))
	_check(produced_meta == int(reference.get_meta("chunks")), "Same number of written coast chunks")
	_check(produced_meta > 0, "Apex writes connected coast chunks")
	var compared: Dictionary = _compare(produced, reference)
	var production_calls: int = _production_call_count(world, data)
	_check(production_calls < reference_calls, "Fewer _coast_section evaluations than before")
	produced.free()
	reference.free()
	# Direct alternating CPU comparison in one process on the same world.
	var before: Array[int] = []
	var after: Array[int] = []
	for round_index in range(ROUNDS):
		for order in (["old", "new"] if round_index % 2 == 0 else ["new", "old"]):
			var started: int = Time.get_ticks_usec()
			if order == "old":
				var holder := Node3D.new()
				_reference_coastal_ground(world, data, holder)
				before.append(Time.get_ticks_usec() - started)
				holder.free()
			else:
				var node: Node3D = _production(world, data)
				after.append(Time.get_ticks_usec() - started)
				node.free()
	var old_median: float = _median(before)
	var new_median: float = _median(after)
	_check(new_median < old_median, "Production coast builder is faster in the same process")
	var report: Dictionary = {
		"engine": Engine.get_version_info().string, "track": "apex_lagune",
		"checks": checks, "failures": failures, "passed": failures.is_empty(),
		"chunks": produced_meta, "compared": compared,
		"coast_section_calls": {"previous": _reference_call_count(world, data), "now": production_calls},
		"cpu_usec_previous": before, "cpu_usec_now": after,
		"median_ms_previous": old_median / 1000.0, "median_ms_now": new_median / 1000.0,
		"median_saving_ms": (old_median - new_median) / 1000.0,
		"scope": "headless CPU build time of _coastal_ground only; not frame time, GPU, device or FPS",
	}
	print("[CoastalGroundReuse] " + JSON.stringify(report))
	print("[CoastalGroundReuse] PASS" if failures.is_empty() else "[CoastalGroundReuse] FAIL")
	world.queue_free()
	quit(0 if failures.is_empty() else 1)


func _production(world, data: Dictionary) -> Node3D:
	var count: int = world.get_child_count()
	ENV._coastal_ground(world, data)
	_check(world.get_child_count() == count + 1, "Production builder adds exactly one terrain node")
	var node: Node3D = world.get_child(count)
	world.remove_child(node)
	return node


func _compare(produced: Node3D, reference: Node3D) -> Dictionary:
	var surfaces: int = 0
	var vertices: int = 0
	_check(produced.get_child_count() == reference.get_child_count(), "Same terrain mesh count")
	for index in range(mini(produced.get_child_count(), reference.get_child_count())):
		var a: MeshInstance3D = produced.get_child(index)
		var b: MeshInstance3D = reference.get_child(index)
		_check(a.name == b.name, "Same chunk name at %d" % index)
		var am: Mesh = a.mesh
		var bm: Mesh = b.mesh
		var a_count: int = am.get_surface_count() if am != null else 0
		var b_count: int = bm.get_surface_count() if bm != null else 0
		_check(a_count == b_count, "Same surface count for " + str(a.name))
		for surface in range(mini(a_count, b_count)):
			var aa: Array = am.surface_get_arrays(surface)
			var ba: Array = bm.surface_get_arrays(surface)
			for kind: int in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_INDEX]:
				_check(aa[kind] == ba[kind], "Identical array %d in %s" % [kind, a.name])
			vertices += (aa[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
			surfaces += 1
		_check(a.material_override.shader == b.material_override.shader, "Same shader for " + str(a.name))
	return {"meshes": produced.get_child_count(), "surfaces": surfaces, "vertices": vertices}


func _strips(world, data: Dictionary) -> Array[Vector2]:
	var result: Array[Vector2] = []
	for chunk in range(ceili(float(world.length) / ENV.CHUNK)):
		var begin: float = float(chunk) * ENV.CHUNK
		var finish: float = minf(begin + ENV.CHUNK, float(world.length))
		for index in range(ceili((finish - begin) / 6.0)):
			var a: float = begin + float(index) * 6.0
			var b: float = minf(a + 6.0, finish)
			if ENV._ground_at(data, a + 0.01) and ENV._ground_at(data, b - 0.01):
				result.append(Vector2(a, b))
	return result


func _reference_call_count(world, data: Dictionary) -> int:
	return _strips(world, data).size() * 4


func _production_call_count(world, data: Dictionary) -> int:
	var calls: int = 0
	var previous_end: float = NAN
	for strip: Vector2 in _strips(world, data):
		calls += 2 if strip.x == previous_end else 4
		previous_end = strip.y
	return calls


func _median(values: Array[int]) -> float:
	var sorted: Array[int] = values.duplicate()
	sorted.sort()
	return float(sorted[sorted.size() / 2])


## Verbatim copy of the loop before the section reuse (c818194d), writing into
## a detached holder. Kept only here as the comparison oracle.
func _reference_coastal_ground(world, data: Dictionary, terrain: Node3D) -> void:
	var stone: ShaderMaterial = ENV._stone_material(Color("c18c60"))
	stone.set_shader_parameter("vegetation_cover", 0.10)
	var grass := ShaderMaterial.new()
	grass.shader = ENV.TURF
	terrain.name = "ConnectedLagoonHeadlands"
	var built: int = 0
	for chunk in range(ceili(float(world.length) / ENV.CHUNK)):
		var rock: SurfaceTool = ENV._new_surface()
		var turf: SurfaceTool = ENV._new_surface()
		var wrote: bool = false
		var begin: float = float(chunk) * ENV.CHUNK
		var finish: float = minf(begin + ENV.CHUNK, float(world.length))
		for index in range(ceili((finish - begin) / 6.0)):
			var a: float = begin + float(index) * 6.0
			var b: float = minf(a + 6.0, finish)
			if not ENV._ground_at(data, a + 0.01) or not ENV._ground_at(data, b - 0.01):
				continue
			for side in [-1.0, 1.0]:
				var left: Array[Vector3] = ENV._coast_section(world, data, a, side)
				var right: Array[Vector3] = ENV._coast_section(world, data, b, side)
				reference_calls += 2
				for layer in range(left.size() - 1):
					var a0: Vector3 = left[layer]
					var a1: Vector3 = left[layer + 1]
					var b1: Vector3 = right[layer + 1]
					var normal: Vector3 = (a1 - a0).cross(b1 - a0).normalized()
					if normal.y < 0.0:
						normal = -normal
					var grass_bench: bool = layer in [0, 3, 5, 7, 10] and normal.y > 0.64 and minf(a0.y, a1.y) > float(data.sea_level) + 1.1
					ENV._quad(turf if grass_bench else rock, a0, a1, b1, right[layer], normal)
				wrote = true
		if wrote:
			ENV._mesh(terrain, "Cliff_%03d" % chunk, rock, stone)
			ENV._mesh(terrain, "Terrace_%03d" % chunk, turf, grass)
			built += 1
	terrain.set_meta("chunks", built)
