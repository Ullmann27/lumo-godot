extends RefCounted
## Load prepared brake/neon meshes bound to the exact imported coachwork.
## Geometry preparation is reserved for tools/art/build_meshy_feedback.gd.
## Production loading performs no BVH construction, clipping or per-frame geometry work.

const SKIN_OFFSET: float = 0.002
const MIN_AREA_SQUARED: float = 1.0e-14
const MATERIALS: Array[String] = ["RearBrakeLens", "InsetCyanLens"]
const DIRECTORY: String = "res://assets/kart/production/meshy_feedback/"
const SCHEMA_VERSION: int = 3
const BODY_BINDING_KIND: String = "raw_tbn_angle_u16_v1"
const BODY_BINDING_FORMAT: int = 34896613399
const BODY_TBN_MAX_STEP: int = 1
const SOURCE_BINDING_KIND: String = "ordered_surface_tbn_angle_u16_v1"
static var _fingerprints: Dictionary = {}
static var _loaded: Dictionary = {}
static var _body_checks: Dictionary = {}
static var _source_checks: Dictionary = {}


## Exact stored-buffer fingerprint; prepared resources always retain this strict gate.
## Independently importing an unchanged GLB can quantize a TBN angle one uint16
## step differently. Separate body/source contracts admit only that measured lane;
## neither changes this exact digest or caches a reconstructed value as raw data.
static func _update_surface_fingerprint(context: HashingContext, data: Dictionary) -> void:
	context.update(var_to_bytes([data.get("primitive"), data.get("format"),
		data.get("vertex_count"), data.get("index_count"), data.get("aabb"), data.get("uv_scale")]))
	for channel: String in ["vertex_data", "attribute_data", "skin_data", "index_data"]:
		var buffer: PackedByteArray = data.get(channel, PackedByteArray())
		context.update(var_to_bytes([channel, buffer.size()]))
		if not buffer.is_empty():
			context.update(buffer)


static func fingerprint(mesh: ArrayMesh) -> String:
	if _fingerprints.has(mesh):
		return str(_fingerprints[mesh])
	var context: HashingContext = HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	context.update(var_to_bytes(mesh.get_surface_count()))
	for surface: int in range(mesh.get_surface_count()):
		_update_surface_fingerprint(context, RenderingServer.mesh_get_surface(mesh.get_rid(), surface))
	var digest: String = context.finish().hex_encode()
	_fingerprints[mesh] = digest
	return digest


static func _known_body_surface(mesh: ArrayMesh) -> Dictionary:
	if mesh == null or mesh.get_surface_count() != 1 or mesh.get_blend_shape_count() != 0:
		return {}
	var data: Dictionary = RenderingServer.mesh_get_surface(mesh.get_rid(), 0)
	var count: int = int(data.get("vertex_count", 0))
	var vertices: PackedByteArray = data.get("vertex_data", PackedByteArray())
	if (int(data.get("format", 0)) != BODY_BINDING_FORMAT
		or int(data.get("primitive", -1)) != Mesh.PRIMITIVE_TRIANGLES
		or count <= 0 or vertices.size() != count * 12):
		return {}
	return data


## Preparation only. Keep the exact original angle codes as a bounded reference.
## This known layout stores 8*N XYZ/angle bytes followed by 4*N TBN-axis bytes.
## Unknown, uncompressed, 2D and multi-surface bodies retain exact raw matching.
static func body_reference(mesh: ArrayMesh) -> Dictionary:
	var data: Dictionary = _known_body_surface(mesh)
	if data.is_empty():
		return {"kind": "raw_exact_v1"}
	var count: int = int(data.vertex_count)
	var vertices: PackedByteArray = data.vertex_data
	var angles: PackedByteArray = PackedByteArray()
	angles.resize(count * 2)
	for vertex: int in range(count):
		var angle: int = vertices.decode_u16(vertex * 8 + 6)
		# The encoder leaves this boundary code unused between handedness bands.
		if angle == 32767:
			return {"kind": "raw_exact_v1"}
		angles.encode_u16(vertex * 2, angle)
	return {"kind": BODY_BINDING_KIND, "format": BODY_BINDING_FORMAT,
		"vertex_count": count, "angles": angles}


## Bind the whole original raw surface while admitting only the observed TBN
## angle quantization. Position, axis, UV, index, skin and header bytes stay exact.
## Replacing the bounded angle lane must reproduce the full original SHA256.
static func body_matches(mesh: ArrayMesh, expected: String, reference: Variant) -> bool:
	if mesh == null or expected.length() != 64 or not reference is Dictionary:
		return false
	var contract: Dictionary = reference
	var kind: Variant = contract.get("kind", null)
	if not kind is String:
		return false
	if kind == "raw_exact_v1":
		return fingerprint(mesh) == expected
	if kind != BODY_BINDING_KIND:
		return false
	var data: Dictionary = _known_body_surface(mesh)
	if data.is_empty():
		return false
	var count_value: Variant = contract.get("vertex_count", null)
	var format_value: Variant = contract.get("format", null)
	var angles_value: Variant = contract.get("angles", null)
	if (not count_value is int or not format_value is int or not angles_value is PackedByteArray
		or int(count_value) != int(data.vertex_count) or int(format_value) != BODY_BINDING_FORMAT):
		return false
	var count: int = int(count_value)
	var angles: PackedByteArray = angles_value
	if angles.size() != count * 2:
		return false
	var original: PackedByteArray = data.vertex_data
	var reconstructed: PackedByteArray = original.duplicate()
	for vertex: int in range(count):
		var offset: int = vertex * 8 + 6
		var actual: int = original.decode_u16(offset)
		var stored: int = angles.decode_u16(vertex * 2)
		if (actual == 32767 or stored == 32767
			or (actual & 32768) != (stored & 32768)
			or absi(actual - stored) > BODY_TBN_MAX_STEP):
			return false
		if actual != stored:
			reconstructed.encode_u16(offset, stored)
	data["vertex_data"] = reconstructed
	var context: HashingContext = HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	context.update(var_to_bytes(1))
	_update_surface_fingerprint(context, data)
	return context.finish().hex_encode() == expected


static func _prepared_body_matches(prepared: ArrayMesh, body: ArrayMesh) -> bool:
	# Imported bodies and prepared resources are immutable and shared. Validate
	# each pair only on its first construction, never in the driving update.
	var key: Array = [prepared, body]
	if _body_checks.has(key):
		return bool(_body_checks[key])
	var accepted: bool = body_matches(body,
		str(prepared.get_meta("feedback_body_fingerprint", "")),
		prepared.get_meta("feedback_body_reference", null))
	_body_checks[key] = accepted
	return accepted


## Preparation only. Every authored surface stays in its original order. Unknown
## or uncompressed layouts retain exact raw matching inside the full source hash.
static func source_reference(mesh: ArrayMesh) -> Dictionary:
	if mesh == null or mesh.get_surface_count() == 0 or mesh.get_blend_shape_count() != 0:
		return {}
	var surfaces: Array[Dictionary] = []
	for surface: int in range(mesh.get_surface_count()):
		var data: Dictionary = RenderingServer.mesh_get_surface(mesh.get_rid(), surface)
		var count: int = int(data.get("vertex_count", 0))
		var format: int = int(data.get("format", 0))
		var item: Dictionary = {"kind": "raw_exact_v1", "format": format, "vertex_count": count}
		var vertices: PackedByteArray = data.get("vertex_data", PackedByteArray())
		if (format == BODY_BINDING_FORMAT and int(data.get("primitive", -1)) == Mesh.PRIMITIVE_TRIANGLES
			and count > 0 and vertices.size() == count * 12):
			var angles: PackedByteArray = PackedByteArray()
			angles.resize(count * 2)
			var known: bool = true
			for vertex: int in range(count):
				var angle: int = vertices.decode_u16(vertex * 8 + 6)
				if angle == 32767:
					known = false
					break
				angles.encode_u16(vertex * 2, angle)
			if known:
				item["kind"] = BODY_BINDING_KIND
				item["angles"] = angles
		surfaces.append(item)
	return {"kind": SOURCE_BINDING_KIND, "surface_count": mesh.get_surface_count(), "surfaces": surfaces}


## Source matching has a separate ordered multi-surface reference. It must still
## reproduce the complete original source SHA256 after replacing ONLY bounded
## angle codes. Surface order/count, XYZ, axes, UVs, indices and all headers stay exact.
static func source_matches(mesh: ArrayMesh, expected: String, reference: Variant) -> bool:
	if (mesh == null or mesh.get_blend_shape_count() != 0 or expected.length() != 64
		or not reference is Dictionary):
		return false
	var kind: Variant = reference.get("kind", null)
	var count_value: Variant = reference.get("surface_count", null)
	var surfaces_value: Variant = reference.get("surfaces", null)
	if (not kind is String or str(kind) != SOURCE_BINDING_KIND
		or not count_value is int or int(count_value) <= 0
		or int(count_value) != mesh.get_surface_count() or not surfaces_value is Array):
		return false
	var references: Array = surfaces_value
	if references.size() != mesh.get_surface_count():
		return false
	var context: HashingContext = HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	context.update(var_to_bytes(mesh.get_surface_count()))
	for surface: int in range(mesh.get_surface_count()):
		var item_value: Variant = references[surface]
		if not item_value is Dictionary:
			return false
		var item: Dictionary = item_value
		var surface_kind: Variant = item.get("kind", null)
		var format_value: Variant = item.get("format", null)
		var vertex_count_value: Variant = item.get("vertex_count", null)
		var data: Dictionary = RenderingServer.mesh_get_surface(mesh.get_rid(), surface)
		if (not surface_kind is String or not format_value is int or not vertex_count_value is int
			or int(format_value) != int(data.get("format", 0))
			or int(vertex_count_value) != int(data.get("vertex_count", 0))):
			return false
		if surface_kind == "raw_exact_v1":
			# An unfamiliar surface never inherits the compressed TBN allowance.
			_update_surface_fingerprint(context, data)
			continue
		if surface_kind != BODY_BINDING_KIND:
			return false
		var count: int = int(vertex_count_value)
		var original: PackedByteArray = data.get("vertex_data", PackedByteArray())
		var angles_value: Variant = item.get("angles", null)
		if (int(format_value) != BODY_BINDING_FORMAT or count <= 0
			or int(data.get("primitive", -1)) != Mesh.PRIMITIVE_TRIANGLES
			or original.size() != count * 12 or not angles_value is PackedByteArray):
			return false
		var angles: PackedByteArray = angles_value
		if angles.size() != count * 2:
			return false
		var reconstructed: PackedByteArray = original.duplicate()
		for vertex: int in range(count):
			var offset: int = vertex * 8 + 6
			var actual: int = original.decode_u16(offset)
			var stored: int = angles.decode_u16(vertex * 2)
			if (actual == 32767 or stored == 32767
				or (actual & 32768) != (stored & 32768)
				or absi(actual - stored) > BODY_TBN_MAX_STEP):
				return false
			if actual != stored:
				reconstructed.encode_u16(offset, stored)
		data["vertex_data"] = reconstructed
		_update_surface_fingerprint(context, data)
	return context.finish().hex_encode() == expected


static func _prepared_source_matches(prepared: ArrayMesh, source: ArrayMesh) -> bool:
	# Shared imported resources are immutable. No per-frame buffer work occurs.
	var key: Array = [prepared, source]
	if _source_checks.has(key):
		return bool(_source_checks[key])
	var accepted: bool = source_matches(source,
		str(prepared.get_meta("feedback_source_fingerprint", "")),
		prepared.get_meta("feedback_source_reference", null))
	_source_checks[key] = accepted
	return accepted


## Fast production path: accept all three prepared lights together or no lights.
## No TriangleMesh, geometry projection or source GLB reads occur here.
static func load_family(design: String, paths: Array[String], source: ArrayMesh,
		source_transform: Transform3D, bodies: Array[ArrayMesh],
		body_transforms: Array[Transform3D]) -> Dictionary:
	if source == null or paths.size() != 3 or bodies.size() != 3 or body_transforms.size() != 3:
		return {"reason": "invalid_feedback_family"}
	for body: ArrayMesh in bodies:
		if body == null:
			return {"reason": "invalid_feedback_family"}
	var materials: Dictionary = {}
	for surface: int in range(source.get_surface_count()):
		var material: Material = source.surface_get_material(surface)
		if material != null and MATERIALS.has(material.resource_name):
			materials[material.resource_name] = material
	if not materials.has("RearBrakeLens"):
		return {"reason": "invalid_feedback_materials"}
	var result: Array[ArrayMesh] = []
	for level: int in range(3):
		if not ResourceLoader.exists(paths[level], "ArrayMesh"):
			return {"reason": "missing_feedback_family"}
		var prepared: ArrayMesh = ResourceLoader.load(paths[level], "ArrayMesh") as ArrayMesh
		if prepared == null:
			return {"reason": "invalid_feedback_family"}
		var source_frame_value: Variant = prepared.get_meta("feedback_source_transform", null)
		var body_frame_value: Variant = prepared.get_meta("feedback_body_transform", null)
		var names_value: Variant = prepared.get_meta("feedback_surface_materials", null)
		var mounts_value: Variant = prepared.get_meta("feedback_mounts", null)
		var missing_value: Variant = prepared.get_meta("feedback_unmounted", null)
		if (not source_frame_value is Transform3D or not body_frame_value is Transform3D
			or not names_value is PackedStringArray or not mounts_value is Array or not missing_value is Array):
			return {"reason": "invalid_feedback_family"}
		var source_frame: Transform3D = source_frame_value
		var body_frame: Transform3D = body_frame_value
		var names: PackedStringArray = names_value
		var mounts: Array = mounts_value
		var missing: Array = missing_value
		if (int(prepared.get_meta("feedback_schema", 0)) != SCHEMA_VERSION
			or str(prepared.get_meta("feedback_design", "")) != design
			or int(prepared.get_meta("feedback_lod", -1)) != level
			or not _prepared_source_matches(prepared, source)
			or not _prepared_body_matches(prepared, bodies[level])
			or str(prepared.get_meta("feedback_geometry_fingerprint", "")) != fingerprint(prepared)
			or not source_frame.is_equal_approx(source_transform)
			or not body_frame.is_equal_approx(body_transforms[level])
			or names.size() != materials.size() or names.size() != prepared.get_surface_count()
			or mounts.is_empty() or not missing.is_empty()):
			return {"reason": "invalid_feedback_family"}
		var distinct: Dictionary = {}
		for name: String in names:
			if not materials.has(name) or distinct.has(name):
				return {"reason": "invalid_feedback_materials"}
			distinct[name] = true
		for mount_value: Variant in mounts:
			if not mount_value is Dictionary:
				return {"reason": "invalid_feedback_family"}
			var mount: Dictionary = mount_value
			var coverage_value: Variant = mount.get("coverage", null)
			if not (coverage_value is float or coverage_value is int):
				return {"reason": "invalid_feedback_family"}
			var coverage: float = float(coverage_value)
			if not is_finite(coverage) or coverage < 0.90 or coverage > 1.01:
				return {"reason": "invalid_feedback_family"}
		var key: Array = [prepared, source]
		var mesh: ArrayMesh = _loaded.get(key) as ArrayMesh
		if mesh == null:
			mesh = prepared.duplicate() as ArrayMesh
			for surface: int in range(names.size()):
				mesh.surface_set_material(surface, materials[names[surface]])
			_loaded[key] = mesh
		result.append(mesh)
	return {"meshes": result}


## Preparation only: the production loader never calls this geometry work.
## One plan is fitted against every distance level, so its position and footprint
## cannot independently jump when the visible body changes.
static func bake_family(source: ArrayMesh, source_transform: Transform3D,
		bodies: Array[ArrayMesh], body_transforms: Array[Transform3D],
		wheel_boxes: Array[AABB]) -> Array[ArrayMesh]:
	if bodies.is_empty() or bodies.size() != body_transforms.size():
		return []
	var contexts: Array[Dictionary] = []
	var results: Array[ArrayMesh] = []
	var mounts: Array = []
	var missing: Array[Dictionary] = []
	for level: int in range(bodies.size()):
		var faces: PackedVector3Array = body_transforms[level] * bodies[level].get_faces()
		var hull: TriangleMesh = TriangleMesh.new()
		if not hull.create_from_faces(faces):
			return []
		var box: AABB = body_transforms[level] * bodies[level].get_aabb()
		contexts.append({"hull": hull, "faces": faces, "box": box,
			"reach": box.size.length() * 2.0 + 1.0, "projections": {}})
		results.append(ArrayMesh.new())
		mounts.append([])
	for surface: int in range(source.get_surface_count()):
		var material: Material = source.surface_get_material(surface)
		if material == null or not MATERIALS.has(material.resource_name):
			continue
		var original: Array = source.surface_get_arrays(surface)
		var points: PackedVector3Array = source_transform * (original[Mesh.ARRAY_VERTEX] as PackedVector3Array)
		var normals: PackedVector3Array = original[Mesh.ARRAY_NORMAL]
		var normal_basis: Basis = source_transform.basis.inverse().transposed()
		var transformed_normals: PackedVector3Array = PackedVector3Array()
		for normal: Vector3 in normals:
			transformed_normals.append((normal_basis * normal).normalized())
		var indices: PackedInt32Array = original[Mesh.ARRAY_INDEX]
		if indices.is_empty():
			for index: int in range(points.size()):
				indices.append(index)
		var outputs: Array[Dictionary] = []
		for level: int in range(bodies.size()):
			outputs.append({"points": PackedVector3Array(), "normals": PackedVector3Array(),
				"uvs": PackedVector2Array(), "indices": PackedInt32Array()})
		for component: PackedInt32Array in _components(points, indices):
			var box: AABB = AABB(points[component[0]], Vector3.ZERO)
			for index: int in component:
				box = box.expand(points[index])
			var center: Vector3 = box.get_center()
			var braking: bool = material.resource_name == "RearBrakeLens"
			var facing: Vector3 = _facing(box, braking)
			var exposed: PackedInt32Array = PackedInt32Array()
			for at: int in range(0, component.size(), 3):
				var a: int = component[at]
				var b: int = component[at + 1]
				var c: int = component[at + 2]
				var average_normal: Vector3 = transformed_normals[a] + transformed_normals[b] + transformed_normals[c]
				var normal: Vector3 = (points[b] - points[a]).cross(points[c] - points[a])
				if normal.dot(average_normal) < 0.0:
					normal = -normal
				if normal.dot(facing) > 1.0e-10:
					exposed.append_array(PackedInt32Array([a, b, c]))
			var patches: Array[Dictionary] = _common_patches(
				contexts, points, exposed, center, facing, braking, wheel_boxes)
			if patches.size() != bodies.size():
				missing.append({"material": material.resource_name, "source_center": center})
				continue
			for level: int in range(bodies.size()):
				var patch: Dictionary = patches[level]
				var output: Dictionary = outputs[level]
				var first: int = output.points.size()
				output.points.append_array(patch.points)
				output.normals.append_array(patch.normals)
				output.uvs.append_array(patch.uvs)
				for index: int in patch.indices:
					output.indices.append(first + index)
				mounts[level].append({
					"material": material.resource_name,
					"source_center": center, "anchor": patch.anchor,
					"outward": patch.outward, "scale": patch.scale,
					"coverage": patch.coverage, "length_scale": patch.length_scale,
					"vertex_begin": first, "vertex_count": patch.points.size(),
					"surface": results[level].get_surface_count(),
				})
		for level: int in range(bodies.size()):
			var output: Dictionary = outputs[level]
			if output.indices.is_empty():
				continue
			var arrays: Array = []
			arrays.resize(Mesh.ARRAY_MAX)
			arrays[Mesh.ARRAY_VERTEX] = output.points
			arrays[Mesh.ARRAY_NORMAL] = output.normals
			arrays[Mesh.ARRAY_TEX_UV] = output.uvs
			arrays[Mesh.ARRAY_INDEX] = output.indices
			results[level].add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			results[level].surface_set_material(results[level].get_surface_count() - 1, material)
	for level: int in range(results.size()):
		results[level].set_meta("feedback_mounts", mounts[level])
		results[level].set_meta("feedback_unmounted", missing.duplicate(true))
		results[level].set_meta("feedback_skin_offset", SKIN_OFFSET)
	return results


static func _common_patches(contexts: Array[Dictionary], points: PackedVector3Array,
		exposed: PackedInt32Array, center: Vector3, facing: Vector3, braking: bool,
		wheel_boxes: Array[AABB]) -> Array[Dictionary]:
	var near: Dictionary = contexts[0]
	for candidate: Dictionary in _anchors(near.hull, near.box, center, facing, braking, near.reach, wheel_boxes):
		for fit_scale: float in [1.0, 0.85, 0.70, 0.55, 0.40]:
			var patches: Array[Dictionary] = []
			for context: Dictionary in contexts:
				var hit: Dictionary = _hit(context.hull, candidate.point, candidate.outward, context.reach, wheel_boxes)
				if hit.is_empty() or (hit.position as Vector3).distance_to(candidate.point) > 0.06:
					break
				var anchor: Dictionary = {"point": hit.position, "outward": candidate.outward}
				var scales: Array[float] = [fit_scale]
				var patch: Dictionary = _project(context.hull, context.faces, points, exposed,
					center, facing, anchor, context.reach, wheel_boxes, context.projections, scales)
				if patch.is_empty():
					break
				patches.append(patch)
			if patches.size() == contexts.size():
				return patches
	return []


static func _root(parents: Array[int], index: int) -> int:
	while parents[index] != index:
		parents[index] = parents[parents[index]]
		index = parents[index]
	return index


static func _join(parents: Array[int], a: int, b: int) -> void:
	var first: int = _root(parents, a)
	var second: int = _root(parents, b)
	if first != second:
		parents[second] = first


static func _components(points: PackedVector3Array, indices: PackedInt32Array) -> Array[PackedInt32Array]:
	var parents: Array[int] = []
	var welded: Dictionary = {}
	for index: int in range(points.size()):
		parents.append(index)
		var position: Vector3 = points[index].snapped(Vector3.ONE * 0.00001)
		if welded.has(position):
			_join(parents, index, int(welded[position]))
		else:
			welded[position] = index
	for at: int in range(0, indices.size(), 3):
		_join(parents, indices[at], indices[at + 1])
		_join(parents, indices[at], indices[at + 2])
	var groups: Dictionary = {}
	for at: int in range(0, indices.size(), 3):
		var group: int = _root(parents, indices[at])
		if not groups.has(group):
			groups[group] = []
		var values: Array = groups[group]
		values.append_array([indices[at], indices[at + 1], indices[at + 2]])
	var result: Array[PackedInt32Array] = []
	for values: Array in groups.values():
		result.append(PackedInt32Array(values))
	return result


static func _facing(box: AABB, braking: bool) -> Vector3:
	if braking:
		return Vector3.BACK
	match box.size.min_axis_index():
		0:
			return Vector3.LEFT if box.get_center().x < 0.0 else Vector3.RIGHT
		1:
			return Vector3.UP
	return Vector3.FORWARD


static func _on_wheel(point: Vector3, wheel_boxes: Array[AABB]) -> bool:
	for box: AABB in wheel_boxes:
		if box.has_point(point):
			return true
	return false


static func _hit(hull: TriangleMesh, point: Vector3, outward: Vector3, reach: float,
		wheel_boxes: Array[AABB]) -> Dictionary:
	var hit: Dictionary = hull.intersect_ray(point + outward * reach, -outward)
	if hit.is_empty() or _on_wheel(hit.position, wheel_boxes):
		return {}
	var normal: Vector3 = hit.normal
	if normal.dot(outward) < 0.0:
		normal = -normal
	if normal.dot(outward) < 0.12:
		return {}
	return {"position": hit.position, "normal": normal.normalized()}


static func _anchors(hull: TriangleMesh, box: AABB, center: Vector3, facing: Vector3,
		braking: bool, reach: float, wheel_boxes: Array[AABB]) -> Array[Dictionary]:
	var queries: Array[Dictionary] = []
	if braking:
		# Every accepted rear lens lies on the outermost coachwork seen from behind.
		for dx: float in [0.0, -0.04, 0.04, -0.10, 0.10, -0.20, 0.20, -0.32, 0.32]:
			for dy: float in [0.0, -0.04, 0.04, -0.10, 0.10, -0.20, 0.20, -0.32, 0.32, -0.45]:
				queries.append({"point": center + Vector3(dx, dy, 0.0), "outward": Vector3.BACK})
	else:
		queries.append({"point": center, "outward": facing})
		for x: int in range(-1, 2):
			for y: int in range(-1, 2):
				for z: int in range(-1, 2):
					var direction: Vector3 = Vector3(x, y, z)
					if direction.length_squared() > 0.0:
						queries.append({"point": center, "outward": direction.normalized()})
		var radial: Vector3 = center - box.get_center()
		if radial.length_squared() > 0.0001:
			queries.append({"point": center, "outward": radial.normalized()})
	var result: Array[Dictionary] = []
	for query: Dictionary in queries:
		var hit: Dictionary = _hit(hull, query.point, query.outward, reach, wheel_boxes)
		if hit.is_empty():
			continue
		var point: Vector3 = hit.position
		var outward: Vector3 = query.outward
		result.append({"point": point, "outward": outward,
			"score": point.distance_squared_to(center) + (1.0 - facing.dot(outward)) * 0.0025})
	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.score) < float(b.score))
	return result


static func _cross(a: Vector2, b: Vector2) -> float:
	return a.x * b.y - a.y * b.x


static func _clip(subject: PackedVector2Array, clip: PackedVector2Array) -> PackedVector2Array:
	var result: PackedVector2Array = subject
	for edge: int in range(clip.size()):
		if result.is_empty():
			return result
		var start: Vector2 = clip[edge]
		var line: Vector2 = clip[(edge + 1) % clip.size()] - start
		var previous: Vector2 = result[result.size() - 1]
		var previous_distance: float = _cross(line, previous - start)
		var output: PackedVector2Array = PackedVector2Array()
		for current: Vector2 in result:
			var distance: float = _cross(line, current - start)
			var previous_inside: bool = previous_distance >= -1.0e-9
			var inside: bool = distance >= -1.0e-9
			if inside != previous_inside:
				var denominator: float = previous_distance - distance
				if absf(denominator) > 1.0e-12:
					output.append(previous.lerp(current, clampf(previous_distance / denominator, 0.0, 1.0)))
			if inside:
				output.append(current)
			previous = current
			previous_distance = distance
		result = output
	return result


static func _point_on_face(point: Vector2, flat: PackedVector2Array, triangle: PackedVector3Array) -> Vector3:
	var first: Vector2 = flat[1] - flat[0]
	var second: Vector2 = flat[2] - flat[0]
	var relative: Vector2 = point - flat[0]
	var denominator: float = _cross(first, second)
	var u: float = _cross(relative, second) / denominator
	var v: float = _cross(first, relative) / denominator
	# Stay strictly inside the source face; exact shared-edge ray hits can flip
	# to a distant surface because of floating-point rounding.
	var longest_edge: float = maxf(first.length(), maxf(second.length(), (flat[2] - flat[1]).length()))
	var inset: float = clampf(0.00005 * longest_edge / absf(denominator), 0.001, 0.15)
	var weights: Vector3 = Vector3(maxf(inset, 1.0 - u - v), maxf(inset, u), maxf(inset, v))
	weights /= weights.x + weights.y + weights.z
	return triangle[0] * weights.x + triangle[1] * weights.y + triangle[2] * weights.z


static func _front_triangle(hull: TriangleMesh, triangle: PackedVector3Array, outward: Vector3,
		reach: float, wheel_boxes: Array[AABB]) -> bool:
	for weights: Vector3 in [Vector3.RIGHT, Vector3.UP, Vector3.BACK, Vector3(0.5, 0.5, 0.0), Vector3(0.5, 0.0, 0.5), Vector3(0.0, 0.5, 0.5), Vector3(0.6, 0.2, 0.2), Vector3(0.2, 0.6, 0.2), Vector3(0.2, 0.2, 0.6), Vector3.ONE / 3.0]:
		var sample: Vector3 = triangle[0] * weights.x + triangle[1] * weights.y + triangle[2] * weights.z
		var placed: Vector3 = sample + outward * SKIN_OFFSET
		var hit: Dictionary = _hit(hull, placed, outward, maxf(10.0, reach), wheel_boxes)
		if hit.is_empty():
			return false
		var gap: float = (placed - (hit.position as Vector3)).dot(outward)
		if absf(gap - SKIN_OFFSET) > 0.00015:
			return false
	for point: Vector3 in triangle:
		if _on_wheel(point, wheel_boxes):
			return false
	return true


static func _projection_grid(faces: PackedVector3Array, u_axis: Vector3, v_axis: Vector3) -> Dictionary:
	var points: PackedVector2Array = PackedVector2Array()
	for vertex: Vector3 in faces:
		points.append(Vector2(vertex.dot(u_axis), vertex.dot(v_axis)))
	var cells: Dictionary = {}
	for at: int in range(0, points.size(), 3):
		var box: Rect2 = Rect2(points[at], Vector2.ZERO).expand(points[at + 1]).expand(points[at + 2])
		var first: Vector2i = Vector2i((box.position / 0.12).floor())
		var last: Vector2i = Vector2i((box.end / 0.12).floor())
		for x: int in range(first.x, last.x + 1):
			for y: int in range(first.y, last.y + 1):
				var key: Vector2i = Vector2i(x, y)
				if not cells.has(key):
					cells[key] = []
				var entries: Array = cells[key]
				entries.append(at)
	return {"points": points, "cells": cells}


static func _nearby_faces(grid: Dictionary, box: Rect2) -> Array:
	var first: Vector2i = Vector2i((box.position / 0.12).floor())
	var last: Vector2i = Vector2i((box.end / 0.12).floor())
	var result: Dictionary = {}
	for x: int in range(first.x, last.x + 1):
		for y: int in range(first.y, last.y + 1):
			for at: int in grid.cells.get(Vector2i(x, y), []):
				result[at] = true
	return result.keys()


static func _project(hull: TriangleMesh, faces: PackedVector3Array, points: PackedVector3Array,
		exposed: PackedInt32Array, center: Vector3, facing: Vector3, anchor: Dictionary,
		reach: float, wheel_boxes: Array[AABB], projections: Dictionary, scales: Array[float]) -> Dictionary:
	if exposed.is_empty():
		return {}
	var source_u: Vector3 = facing.cross(Vector3.UP).normalized() if absf(facing.y) < 0.9 else Vector3.RIGHT
	var source_v: Vector3 = facing.cross(source_u).normalized()
	var outward: Vector3 = anchor.outward
	var rotation: Basis = Basis(Quaternion(facing, outward))
	var u_axis: Vector3 = rotation * source_u
	var v_axis: Vector3 = rotation * source_v
	var projection_key: Array = [u_axis, v_axis]
	if not projections.has(projection_key):
		projections[projection_key] = _projection_grid(faces, u_axis, v_axis)
	var grid: Dictionary = projections[projection_key]
	var anchor_flat: Vector2 = Vector2((anchor.point as Vector3).dot(u_axis), (anchor.point as Vector3).dot(v_axis))
	var raw_flat: Dictionary = {}
	var bounds: Rect2 = Rect2()
	var first_point: bool = true
	for index: int in exposed:
		if raw_flat.has(index):
			continue
		var local: Vector3 = points[index] - center
		var point: Vector2 = Vector2(local.dot(source_u), local.dot(source_v))
		raw_flat[index] = point
		bounds = Rect2(point, Vector2.ZERO) if first_point else bounds.expand(point)
		first_point = false
	# Long decorative rails from the old exterior become deliberate compact
	# light accents. Their original thin width is kept; they never bridge wheels.
	var length_scale: Vector2 = Vector2.ONE
	if bounds.size.x > 0.36:
		length_scale.x = 0.36 / bounds.size.x
	if bounds.size.y > 0.36:
		length_scale.y = 0.36 / bounds.size.y
	for fit_scale: float in scales:
		var footprints: Array[Dictionary] = []
		var footprint_box: Rect2 = Rect2()
		var footprint_area: float = 0.0
		for at: int in range(0, exposed.size(), 3):
			var flat: PackedVector2Array = PackedVector2Array()
			for offset: int in range(3):
				flat.append((raw_flat[exposed[at + offset]] as Vector2) * length_scale * fit_scale)
			var area: float = _cross(flat[1] - flat[0], flat[2] - flat[0])
			if absf(area) <= 1.0e-10:
				continue
			if area < 0.0:
				var swap: Vector2 = flat[1]
				flat[1] = flat[2]
				flat[2] = swap
			var box: Rect2 = Rect2(flat[0], Vector2.ZERO).expand(flat[1]).expand(flat[2])
			footprint_box = box if footprints.is_empty() else footprint_box.merge(box)
			footprints.append({"points": flat, "box": box})
			footprint_area += absf(area) * 0.5
		if footprint_area <= 1.0e-7:
			continue
		# Convex lenses need only their outer boundary. Keeping every internal
		# source triangle would unnecessarily split the same body face many times.
		# Concave or perforated footprints retain their original triangle union.
		var boundary_points: PackedVector2Array = PackedVector2Array()
		for point: Vector2 in raw_flat.values():
			boundary_points.append(point * length_scale * fit_scale)
		var boundary: PackedVector2Array = Geometry2D.convex_hull(boundary_points)
		if boundary.size() > 3 and boundary[0].is_equal_approx(boundary[boundary.size() - 1]):
			boundary.resize(boundary.size() - 1)
		var boundary_area: float = 0.0
		for index: int in range(boundary.size()):
			boundary_area += _cross(boundary[index], boundary[(index + 1) % boundary.size()])
		boundary_area *= 0.5
		if boundary.size() >= 3 and absf(absf(boundary_area) - footprint_area) <= footprint_area * 0.005:
			if boundary_area < 0.0:
				boundary.reverse()
			footprints = [{"points": boundary, "box": footprint_box}]
		var fitted: PackedVector3Array = PackedVector3Array()
		var normals: PackedVector3Array = PackedVector3Array()
		var uvs: PackedVector2Array = PackedVector2Array()
		var indices: PackedInt32Array = PackedInt32Array()
		var covered_area: float = 0.0
		var query_box: Rect2 = Rect2(footprint_box.position + anchor_flat, footprint_box.size)
		for face: int in _nearby_faces(grid, query_box):
			var triangle: PackedVector3Array = PackedVector3Array([faces[face], faces[face + 1], faces[face + 2]])
			var flat: PackedVector2Array = PackedVector2Array()
			for offset: int in range(3):
				flat.append((grid.points[face + offset] as Vector2) - anchor_flat)
			var box: Rect2 = Rect2(flat[0], Vector2.ZERO).expand(flat[1]).expand(flat[2])
			if not box.intersects(footprint_box, true):
				continue
			var denominator: float = _cross(flat[1] - flat[0], flat[2] - flat[0])
			if absf(denominator) <= 1.0e-10:
				continue
			var normal: Vector3 = (triangle[1] - triangle[0]).cross(triangle[2] - triangle[0]).normalized()
			if normal.dot(outward) < 0.0:
				normal = -normal
			if normal.dot(outward) < 0.12:
				continue
			for footprint: Dictionary in footprints:
				if not box.intersects(footprint.box, true):
					continue
				var polygon: PackedVector2Array = _clip(flat, footprint.points)
				for corner: int in range(1, polygon.size() - 1):
					var clipped: PackedVector2Array = PackedVector2Array([polygon[0], polygon[corner], polygon[corner + 1]])
					var area: float = absf(_cross(clipped[1] - clipped[0], clipped[2] - clipped[0])) * 0.5
					if area <= 1.0e-9:
						continue
					var actual: PackedVector3Array = PackedVector3Array()
					for point: Vector2 in clipped:
						actual.append(_point_on_face(point, flat, triangle))
					if not _front_triangle(hull, actual, outward, reach, wheel_boxes):
						continue
					if (actual[1] - actual[0]).cross(actual[2] - actual[0]).length_squared() <= MIN_AREA_SQUARED:
						continue
					var first: int = fitted.size()
					for index: int in range(3):
						fitted.append(actual[index] + outward * SKIN_OFFSET)
						normals.append(normal)
						uvs.append(clipped[index])
					var winding: float = (actual[1] - actual[0]).cross(actual[2] - actual[0]).dot(normal)
					indices.append_array(PackedInt32Array([first, first + (2 if winding > 0.0 else 1), first + (1 if winding > 0.0 else 2)]))
					covered_area += absf((actual[1] - actual[0]).cross(actual[2] - actual[0]).dot(outward)) * 0.5
		var coverage: float = covered_area / footprint_area
		if indices.size() >= 3 and is_finite(coverage) and coverage >= 0.90 and coverage <= 1.01:
			return {"points": fitted, "normals": normals, "uvs": uvs, "indices": indices,
				"anchor": anchor.point, "outward": outward, "scale": fit_scale, "coverage": coverage,
				"length_scale": length_scale}
	return {}
