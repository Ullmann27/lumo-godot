extends SceneTree
## Reference courses (Apex-Lagune, Tiefenrausch): the road builder evaluates
## each sample's road frame, centre point and width once instead of about 48
## frame() calls per 2 m span, and each Apex coast section evaluates its frame
## once instead of up to about 33 times. Compares production _road() and
## _coast_section() with unchanged verbatim copies of the previous code on the
## same real world, in the same process: identical segment and part names,
## vertex/normal/UV/index arrays, materials, collision faces, decoration
## instances (rail posts, globes) and coast section points, then a direct
## alternating CPU comparison. Headless CPU build time only; no FPS, GPU or
## device claim.
const WORLD = preload("res://scripts/games/kart_world.gd")
const ENV = preload("res://scripts/games/kart_reference_environment.gd")
const COURSES = preload("res://scripts/games/kart_reference_courses.gd")
const ROUNDS: int = 4

var failures: Array[String] = []
var checks: int = 0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		push_error(message)


func _run() -> void:
	_check(Engine.get_version_info().string.begins_with("4.6.3"), "Required runtime: Godot 4.6.3")
	var reports: Array[Dictionary] = []
	for track: String in ["apex_lagune", "tiefenrausch"]:
		reports.append(_track(track))
	var report: Dictionary = {"engine": Engine.get_version_info().string, "checks": checks,
		"failures": failures, "passed": failures.is_empty(), "road": reports, "coast": _coast(),
		"scope": "headless CPU build time of _road and _coast_section only; not frame time, GPU, device or FPS"}
	print("[ReferenceFrameCache] " + JSON.stringify(report))
	print("[ReferenceFrameCache] PASS" if failures.is_empty() else "[ReferenceFrameCache] FAIL")
	quit(0 if failures.is_empty() else 1)


func _track(track: String) -> Dictionary:
	var world = WORLD.new()
	root.add_child(world)
	world.build(false, track, true)
	var data: Dictionary = world.get_meta(COURSES.META)
	var chunks_before: int = int(world.get_meta("reference_road_chunks"))
	var groups_before: Dictionary = world.groups.duplicate(true)
	var count_before: int = int(world.decoration_count)
	var produced: Node3D = _production(world, data)
	var groups_produced: Dictionary = world.groups.duplicate(true)
	var count_produced: int = int(world.decoration_count)
	world.groups = groups_before.duplicate(true)
	world.decoration_count = count_before
	var reference := Node3D.new()
	_reference_road(world, data, reference)
	_check(int(world.get_meta("reference_road_chunks")) == chunks_before, track + ": same chunk count metadata")
	_check(int(reference.get_meta("reference_road_chunks")) == chunks_before, track + ": oracle chunk count")
	_check(count_produced - count_before > 0, track + ": rail posts are placed")
	_check(int(world.decoration_count) == count_produced, track + ": same number of decoration instances")
	_check(world.groups == groups_produced, track + ": identical decoration transforms and colours")
	var compared: Dictionary = _compare(track, produced, reference)
	produced.free()
	reference.free()
	var before: Array[int] = []
	var after: Array[int] = []
	for round_index in range(ROUNDS):
		for order in (["old", "new"] if round_index % 2 == 0 else ["new", "old"]):
			world.groups = groups_before.duplicate(true)
			var started: int = Time.get_ticks_usec()
			if order == "old":
				var holder := Node3D.new()
				_reference_road(world, data, holder)
				before.append(Time.get_ticks_usec() - started)
				holder.free()
			else:
				var node: Node3D = _production(world, data)
				after.append(Time.get_ticks_usec() - started)
				node.free()
	world.groups = groups_before
	world.decoration_count = count_before
	var old_median: float = _median(before)
	var new_median: float = _median(after)
	_check(new_median < old_median * 0.7, track + ": production road builder is clearly faster")
	world.queue_free()
	return {"track": track, "chunks": chunks_before, "compared": compared,
		"cpu_usec_previous": before, "cpu_usec_now": after,
		"median_ms_previous": old_median / 1000.0, "median_ms_now": new_median / 1000.0,
		"median_saving_ms": (old_median - new_median) / 1000.0}


func _coast() -> Dictionary:
	var world = WORLD.new()
	root.add_child(world)
	world.build(false, "apex_lagune", true)
	var data: Dictionary = world.get_meta(COURSES.META)
	# Every 6 m strip border that _coastal_ground samples, plus a 1.5 m sweep
	# over the whole lap for the placement and villa lookups in between.
	var borders: Array[float] = []
	for chunk in range(ceili(float(world.length) / ENV.CHUNK)):
		var begin: float = float(chunk) * ENV.CHUNK
		var finish: float = minf(begin + ENV.CHUNK, float(world.length))
		for index in range(ceili((finish - begin) / 6.0)):
			var a: float = begin + float(index) * 6.0
			borders.append(a)
			borders.append(minf(a + 6.0, finish))
	var sweep: Array[float] = borders.duplicate()
	var d: float = 0.75
	while d < float(world.length):
		sweep.append(d)
		d += 1.5
	var points: int = 0
	for at: float in sweep:
		for side: float in [-1.0, 1.0]:
			var now: Array[Vector3] = ENV._coast_section(world, data, at, side)
			var previous: Array[Vector3] = _reference_coast_section(world, data, at, side)
			_check(now == previous, "apex_lagune: identical coast section at %.2f side %.0f" % [at, side])
			points += now.size()
	var before: Array[int] = []
	var after: Array[int] = []
	for round_index in range(ROUNDS):
		for order in (["old", "new"] if round_index % 2 == 0 else ["new", "old"]):
			var started: int = Time.get_ticks_usec()
			for at: float in borders:
				for side: float in [-1.0, 1.0]:
					if order == "old":
						_reference_coast_section(world, data, at, side)
					else:
						ENV._coast_section(world, data, at, side)
			(before if order == "old" else after).append(Time.get_ticks_usec() - started)
	var old_median: float = _median(before)
	var new_median: float = _median(after)
	_check(new_median < old_median * 0.7, "apex_lagune: coast sections are clearly faster")
	world.queue_free()
	return {"track": "apex_lagune", "sections_compared": sweep.size() * 2, "points_compared": points,
		"timed_sections_per_round": borders.size() * 2,
		"cpu_usec_previous": before, "cpu_usec_now": after,
		"median_ms_previous": old_median / 1000.0, "median_ms_now": new_median / 1000.0,
		"median_saving_ms": (old_median - new_median) / 1000.0}


func _production(world, data: Dictionary) -> Node3D:
	var count: int = world.get_child_count()
	ENV._road(world, data)
	_check(world.get_child_count() == count + 1, "Production builder adds exactly one road node")
	var node: Node3D = world.get_child(count)
	world.remove_child(node)
	return node


func _compare(track: String, produced: Node3D, reference: Node3D) -> Dictionary:
	var meshes: int = 0
	var vertices: int = 0
	var collisions: int = 0
	_check(produced.get_child_count() == reference.get_child_count(), track + ": same segment count")
	for index in range(mini(produced.get_child_count(), reference.get_child_count())):
		var a: Node3D = produced.get_child(index)
		var b: Node3D = reference.get_child(index)
		_check(a.name == b.name, track + ": same segment name at %d" % index)
		_check(a.get_child_count() == b.get_child_count(), track + ": same part count in " + str(a.name))
		for part in range(mini(a.get_child_count(), b.get_child_count())):
			var na: Node = a.get_child(part)
			var nb: Node = b.get_child(part)
			_check(na.name == nb.name and na.get_class() == nb.get_class(), track + ": same part %s/%s" % [a.name, na.name])
			if na is MeshInstance3D and nb is MeshInstance3D:
				meshes += 1
				var am: Mesh = na.mesh
				var bm: Mesh = nb.mesh
				var a_count: int = am.get_surface_count() if am != null else -1
				var b_count: int = bm.get_surface_count() if bm != null else -1
				_check(a_count == b_count, track + ": same surface count for %s/%s" % [a.name, na.name])
				for surface in range(maxi(0, mini(a_count, b_count))):
					var aa: Array = am.surface_get_arrays(surface)
					var ba: Array = bm.surface_get_arrays(surface)
					for kind: int in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_INDEX]:
						_check(aa[kind] == ba[kind], track + ": identical array %d in %s/%s" % [kind, a.name, na.name])
					vertices += (aa[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
				var ma: Material = na.material_override
				var mb: Material = nb.material_override
				_check(ma.get_class() == mb.get_class(), track + ": same material type for " + str(na.name))
				if ma is StandardMaterial3D:
					_check(ma.albedo_color == mb.albedo_color and ma.roughness == mb.roughness
						and ma.metallic == mb.metallic, track + ": same material for " + str(na.name))
				elif ma is ShaderMaterial:
					_check(ma.shader == mb.shader, track + ": same shader for " + str(na.name))
					for parameter: String in ["road_tint", "detail_amount", "dampness"]:
						_check(ma.get_shader_parameter(parameter) == mb.get_shader_parameter(parameter),
							track + ": same %s for %s" % [parameter, na.name])
			elif na is StaticBody3D and nb is StaticBody3D:
				collisions += 1
				var sa: ConcavePolygonShape3D = (na.get_child(0) as CollisionShape3D).shape
				var sb: ConcavePolygonShape3D = (nb.get_child(0) as CollisionShape3D).shape
				_check(sa.get_faces() == sb.get_faces() and sa.backface_collision == sb.backface_collision,
					track + ": identical collision faces for " + str(na.name))
				_check(na.collision_layer == nb.collision_layer and na.collision_mask == nb.collision_mask,
					track + ": same collision layers for " + str(na.name))
	_check(meshes > 0 and vertices > 0 and collisions > 0, track + ": road geometry was compared")
	return {"segments": produced.get_child_count(), "meshes": meshes, "vertices": vertices,
		"collision_bodies": collisions}


func _median(values: Array[int]) -> float:
	var sorted: Array[int] = values.duplicate()
	sorted.sort()
	return float(sorted[sorted.size() / 2])


## Verbatim copy of the previous _road() loop (before the per-sample frame
## cache), writing into a detached holder. Kept only here as the oracle.
func _reference_road(world, data: Dictionary, root: Node3D) -> void:
	root.name = "ReferenceRoad"
	var asphalt := ShaderMaterial.new()
	asphalt.shader = ENV.ASPHALT
	asphalt.set_shader_parameter("road_tint", Color("454d5b") if str(world.track_id) == "apex_lagune" else Color("465361"))
	asphalt.set_shader_parameter("detail_amount", 0.45 if world.low_detail else 1.0)
	asphalt.set_shader_parameter("dampness", 0.0)
	var pale: StandardMaterial3D = ENV._material(ENV.WHITE, 0.74)
	var curb: StandardMaterial3D = ENV._material(ENV.RED, 0.65)
	var shoulder: StandardMaterial3D = ENV._material(Color("39aeb5"), 0.7)
	var rail: StandardMaterial3D = ENV._material(ENV.NAVY, 0.35, 0.4)
	var bright: StandardMaterial3D = ENV._material(ENV.CYAN, 0.25, 0.5)
	var foundation: StandardMaterial3D = ENV._material(Color("c3b7a1"), 0.84)
	var cuts: Array[Vector2] = ENV._cuts(data)
	var chunk_count: int = ceili(float(world.length) / ENV.CHUNK)
	for chunk_index in range(chunk_count):
		var begin: float = float(chunk_index) * ENV.CHUNK
		var end: float = minf(begin + ENV.CHUNK, float(world.length))
		var samples: Array[float] = [begin, end]
		for index in range(1, ceili((end - begin) / 2.0)):
			samples.append(minf(end, begin + float(index) * 2.0))
		for cut in cuts:
			if cut.x > begin and cut.x < end:
				samples.append(cut.x)
			if cut.y > begin and cut.y < end:
				samples.append(cut.y)
		samples.sort()
		var deck: SurfaceTool = ENV._new_surface()
		var paint: SurfaceTool = ENV._new_surface()
		var red: SurfaceTool = ENV._new_surface()
		var teal: SurfaceTool = ENV._new_surface()
		var walls: SurfaceTool = ENV._new_surface()
		var caps: SurfaceTool = ENV._new_surface()
		var underside: SurfaceTool = ENV._new_surface()
		var wrote: bool = false
		for index in range(samples.size() - 1):
			var a: float = samples[index]
			var b: float = samples[index + 1]
			if b - a < 0.001 or ENV._inside_cut((a + b) * 0.5, cuts):
				continue
			wrote = true
			var ba: Basis = world.frame(a)
			var bb: Basis = world.frame(b)
			var ha: float = world.road_width_at(a) * 0.5
			var hb: float = world.road_width_at(b) * 0.5
			# Deck columns (ENV.DECK_COLUMNS) as in production, still built
			# through the uncached _strip(): the comparison stays about the cache.
			for column in range(ENV.DECK_COLUMNS):
				var u0: float = float(column) / float(ENV.DECK_COLUMNS) * 2.0 - 1.0
				var u1: float = float(column + 1) / float(ENV.DECK_COLUMNS) * 2.0 - 1.0
				ENV._strip(world, deck, a, b, ha * u0, ha * u1, hb * u0, hb * u1, 0.0)
			for side: float in [-1.0, 1.0]:
				ENV._strip(world, paint, a, b, side * (ha - 0.28), side * (ha - 0.10), side * (hb - 0.28), side * (hb - 0.10), 0.018)
				var curb_tool: SurfaceTool = red if floori(a / 3.0) % 2 == 0 else paint
				ENV._strip(world, curb_tool, a, b, side * ha, side * (ha + 0.60), side * hb, side * (hb + 0.60), 0.028)
				ENV._strip(world, teal, a, b, side * (ha + 0.60), side * (ha + 1.20), side * (hb + 0.60), side * (hb + 1.20), -0.025)
				var left: Vector3 = world.position_at(a, side * (ha + 0.30))
				var right: Vector3 = world.position_at(b, side * (hb + 0.30))
				# Open rails retain the view of the coast and supported lower decks.
				for band: Vector2 in [Vector2(0.18, 0.36), Vector2(0.51, 0.65), Vector2(0.83, 0.96)]:
					ENV._quad(walls, left + ba.y * band.x, right + bb.y * band.x,
						right + bb.y * band.y, left + ba.y * band.y, -ba.x * side)
				ENV._quad(caps, left + ba.y * 0.97, right + bb.y * 0.97,
					right + bb.y * 1.04, left + ba.y * 1.04, -ba.x * side)
				if floori(a / 6.0) != floori(b / 6.0):
					world._prop("box", right + bb.y * 0.53, Vector3(0.22, 1.12, 0.24), ENV.NAVY, bb)
					if floori(b / 6.0) % 3 == 0:
						world._prop("reference_small_globe", right + bb.y * 1.20, Vector3.ONE * 0.20, ENV.GOLD, bb, true)
				ENV._quad(underside, left - ba.y * 0.10, left - ba.y * 0.65,
					right - bb.y * 0.65, right - bb.y * 0.10, ba.x * side)
		if not wrote:
			continue
		var segment := Node3D.new()
		segment.name = "Segment_%04d" % chunk_index
		root.add_child(segment)
		ENV._mesh(segment, "Asphalt", deck, asphalt, true)
		ENV._mesh(segment, "EdgePaint", paint, pale)
		ENV._mesh(segment, "RedKerbs", red, curb)
		ENV._mesh(segment, "TurquoiseVerge", teal, shoulder)
		ENV._mesh(segment, "ContinuousRail", walls, rail, true)
		ENV._mesh(segment, "RailCap", caps, bright)
		ENV._mesh(segment, "DeckFoundation", underside, foundation)
	root.set_meta("reference_road_chunks", chunk_count)




## Verbatim copy of the previous _coast_section() (before the per-section
## frame cache). Kept only here as the oracle.
func _reference_coast_section(world, data: Dictionary, d: float, side: float) -> Array[Vector3]:
	var half: float = world.road_width_at(d) * 0.5
	var inner: float = half + 1.24
	var outer: float = (74.0 if side < 0.0 else 44.0) + sin(d * 0.011 + side) * 7.0 + sin(d * 0.027) * 3.5
	for step in range(ceili((outer - half - 6.0) / 4.0)):
		var lateral: float = half + 6.0 + float(step) * 4.0
		if world._near_road(world.position_at(d, side * lateral), 10.0):
			outer = maxf(inner + 4.0, lateral - 4.0)
			break
	var plateau: float = half + 6.2
	var civic: bool = false
	if side < 0.0 and d < 120.0:
		plateau = 37.0
		civic = true
	elif side < 0.0 and absf(d - float(data.water_window.plane)) < 45.0:
		plateau = 38.0
		civic = true
	elif side > 0.0 and d > float(data.fork.start) - 15.0 and d < float(data.fork.end) + 20.0:
		plateau = 32.0
		civic = true
	plateau = clampf(plateau, inner + 0.4, outer - 3.0)
	var room: float = maxf(0.0, outer - plateau)
	var ridge: float = 0.0 if civic else (12.0 + 7.0 * sin(d * 0.009 + 0.6)) * smoothstep(8.0, 30.0, room)
	if side > 0.0:
		ridge *= 0.14
	var before: Vector3 = world.forward(d - 18.0)
	var after: Vector3 = world.forward(d + 18.0)
	var turn: float = before.cross(after).dot(Vector3.UP)
	var angle: float = acos(clampf(before.dot(after), -1.0, 1.0))
	if turn * side < 0.0:
		ridge *= 1.0 - smoothstep(0.12, 0.65, angle)
	var road_y: float = world.position_at(d).y
	var sea: float = float(data.sea_level)
	# Rock faces and grass benches share all border vertices. The previous
	# six-point section stretched one brown slope across most of each view.
	# New ledges stay inside the same silhouette and retain the flat civic pad.
	var fractions: Array[float] = [0.0, 0.04, 0.12, 0.24, 0.30, 0.42, 0.48,
		0.56, 0.64, 0.72, 0.78, 0.88, 0.94, 1.0]
	var high: float = road_y - 0.25
	var middle: float = lerpf(road_y + ridge * 0.70, sea + 1.0, 0.40)
	var lower: float = lerpf(road_y + ridge * 0.45, sea + 1.0, 0.72)
	var heights: Array[float] = [high, high + ridge * 0.05, high + ridge * 0.38,
		high + ridge * 0.38, high + ridge * 0.70, high + ridge * 0.70,
		high + ridge * 0.96, high + ridge * 0.96, middle, lower, lower,
		sea + 1.4, sea + 1.0, sea + 0.25]
	var result: Array[Vector3] = [world.position_at(d, side * inner) - Vector3.UP * 0.20]
	for index in range(fractions.size()):
		var u: float = fractions[index]
		var irregular: float = sin(d * 0.09 + u * 12.0) * minf(0.65, room * 0.025) * sin(PI * u)
		var p: Vector3 = world.position_at(d, side * (plateau + room * u + irregular))
		var erosion: float = (sin(d * 0.15 + u * 8.0) * 0.55 + sin(d * 0.39 + u * 12.0) * 0.30)
		p.y = heights[index] + erosion * sin(PI * u) * smoothstep(5.0, 18.0, room)
		result.append(p)
	var seabed: Vector3 = world.position_at(d, side * (outer + 3.0))
	seabed.y = sea - 7.0
	result.append(seabed)
	return result
