extends RefCounted
## Kart-only bind-weight repair for the original Lumo boot heels.
## The source mesh, silhouettes, UVs, morph targets and original asset stay intact.
## Its plantar heel vertices were mostly weighted to Shin, so a seated ankle bend
## pulled the visible heel below the Foot-based pedal plane.

const FULL_HEEL_HEIGHT := 0.030
const COLLAR_BLEND_HEIGHT := 0.100
static var _cache: Dictionary = {}


static func apply(actor: Node3D, skeleton: Skeleton3D) -> Dictionary:
	if not is_instance_valid(actor) or not is_instance_valid(skeleton):
		return {"active": false, "reason": "missing_original_rig"}
	var result := {"active": true, "changed_vertices": 0, "mesh_count": 0,
		"original_surface_data_preserved": true, "maximum_weight_sum_error": 0.0}
	for item in actor.find_children("*", "MeshInstance3D", true, false):
		var visual := item as MeshInstance3D
		if visual.skin == null or not visual.mesh is ArrayMesh:
			continue
		if visual.has_meta("kart_sole_skin_r02"):
			var previous: Dictionary = visual.get_meta("kart_sole_skin_r02")
			result.changed_vertices += int(previous.changed_vertices)
			result.mesh_count += 1
			continue
		var source := visual.mesh as ArrayMesh
		var bindings := PackedInt32Array()
		for side: String in ["L", "R"]:
			for part: String in ["Shin.", "Foot."]:
				var bone := skeleton.find_bone(part + side)
				if bone < 0:
					return {"active": false, "reason": "missing_foot_chain"}
				var found := -1
				for bind: int in range(visual.skin.get_bind_count()):
					var bound := visual.skin.get_bind_bone(bind)
					if bound < 0:
						bound = skeleton.find_bone(visual.skin.get_bind_name(bind))
					if bound == bone:
						found = bind
						break
				bindings.append(found)
		if bindings.has(-1):
			continue
		var key := "%s:%s:%s" % [source.get_instance_id(), bindings,
			visual.skin.get_instance_id()]
		if not _cache.has(key):
			_cache[key] = _copy_boot_weights(source, visual.skin, skeleton, bindings)
		var prepared: Dictionary = _cache[key]
		if not bool(prepared.get("valid", false)):
			return {"active": false, "reason": prepared.get("reason", "invalid_heel_weights")}
		if int(prepared.changed_vertices) == 0:
			continue
		var values := PackedFloat32Array()
		for index: int in range(source.get_blend_shape_count()):
			values.append(visual.get_blend_shape_value(index))
		visual.mesh = prepared.mesh
		for index: int in range(values.size()):
			visual.set_blend_shape_value(index, values[index])
		var audit: Dictionary = prepared.duplicate()
		audit.erase("mesh")
		visual.set_meta("kart_sole_skin_r02", audit)
		result.changed_vertices += int(prepared.changed_vertices)
		result.mesh_count += 1
		result.maximum_weight_sum_error = maxf(
			float(result.maximum_weight_sum_error), float(prepared.maximum_weight_sum_error))
	result.active = int(result.changed_vertices) > 0
	if not result.active:
		result.reason = "no_measured_original_boot_region"
	return result


static func _copy_boot_weights(
	source: ArrayMesh, skin: Skin, skeleton: Skeleton3D, bindings: PackedInt32Array
) -> Dictionary:
	# Duplicate the original serialized surface buffers. Rebuilding every array
	# would requantize normals/morph targets and lose renderer-owned LOD buffers.
	var output := source.duplicate(false) as ArrayMesh
	if output == null or output.get_rid() == source.get_rid():
		return {"valid": false, "reason": "source_mesh_not_independently_copied"}
	output.shadow_mesh = null
	output.resource_name = source.resource_name + "_KartSoleR02"
	# _surfaces is ArrayMesh's bound serialized surface property in Godot
	# 4.6.3 (scene/resources/mesh.cpp). Populate its buffers once, rather than
	# a GPU-only region update which the headless inspection cannot read back.
	var prepared_surfaces: Array = source.get("_surfaces").duplicate(true)
	if prepared_surfaces.size() != source.get_surface_count():
		return {"valid": false, "reason": "missing_serialized_source_surfaces"}
	var changes := 0
	var maximum_sum_error := 0.0
	var source_to_rig: Array[Transform3D] = []
	var ankle_heights := PackedFloat32Array()
	for side: int in range(2):
		var foot := skeleton.find_bone("Foot." + ("L" if side == 0 else "R"))
		var rest := skeleton.get_bone_global_rest(foot)
		source_to_rig.append(rest * skin.get_bind_pose(bindings[side * 2 + 1]))
		ankle_heights.append(rest.origin.y)
	for surface: int in range(source.get_surface_count()):
		var arrays := source.surface_get_arrays(surface)
		var positions: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var joints: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var raw: Dictionary = RenderingServer.mesh_get_surface(source.get_rid(), surface)
		var skin_data: PackedByteArray = raw.get("skin_data", PackedByteArray())
		var format: int = source.surface_get_format(surface)
		var skin_stride := RenderingServer.mesh_surface_get_format_skin_stride(format, positions.size())
		var weight_offset := RenderingServer.mesh_surface_get_format_offset(
			format, positions.size(), Mesh.ARRAY_WEIGHTS)
		if not joints.is_empty():
			if positions.is_empty() or joints.size() != weights.size():
				return {"valid": false, "reason": "invalid_source_skin_arrays"}
			var stride: int = joints.size() / positions.size()
			if stride not in [4, 8] or stride * positions.size() != joints.size():
				return {"valid": false, "reason": "unsupported_source_skin_stride"}
			if skin_data.size() != skin_stride * positions.size() or weight_offset < 0 \
				or weight_offset + stride * 2 > skin_stride:
				return {"valid": false, "reason": "invalid_source_skin_buffer_layout"}
			for vertex: int in range(positions.size()):
				for side: int in range(2):
					var shin_slot := -1
					var foot_slot := -1
					var original_sum := 0.0
					for slot: int in range(stride):
						var offset := vertex * stride + slot
						original_sum += weights[offset]
						if joints[offset] == bindings[side * 2] and weights[offset] > 0.0:
							shin_slot = offset
						if joints[offset] == bindings[side * 2 + 1] and weights[offset] > 0.0:
							foot_slot = offset
					if shin_slot < 0:
						continue
					var rest_point := source_to_rig[side] * positions[vertex]
					var height := rest_point.y - ankle_heights[side]
					var amount := 1.0 - smoothstep(
						FULL_HEEL_HEIGHT, COLLAR_BLEND_HEIGHT, height)
					if amount <= 0.0:
						continue
					# Every affected heel in the original asset already contains
					# its own Foot influence. Never discard another joint to add one.
					if foot_slot < 0:
						return {"valid": false, "reason": "heel_missing_existing_foot_influence"}
					# Godot 4.6 stores skin weights as unsigned 16-bit values.
					# Transfer integer units between the two existing slots, keeping
					# the exact source sum and every unrelated skin byte unchanged.
					var shin_byte := vertex * skin_stride + weight_offset + (shin_slot % stride) * 2
					var foot_byte := vertex * skin_stride + weight_offset + (foot_slot % stride) * 2
					var shin_units := skin_data.decode_u16(shin_byte)
					var foot_units := skin_data.decode_u16(foot_byte)
					var transfer := clampi(roundi(float(shin_units) * amount), 0, shin_units)
					if transfer == 0:
						continue
					if foot_units + transfer > 65535:
						return {"valid": false, "reason": "invalid_source_weight_sum"}
					skin_data.encode_u16(shin_byte, shin_units - transfer)
					skin_data.encode_u16(foot_byte, foot_units + transfer)
					weights[shin_slot] = float(shin_units - transfer) / 65535.0
					weights[foot_slot] = float(foot_units + transfer) / 65535.0
					var final_sum := 0.0
					for slot: int in range(stride):
						final_sum += weights[vertex * stride + slot]
					maximum_sum_error = maxf(maximum_sum_error, absf(original_sum - final_sum))
					changes += 1
			prepared_surfaces[surface]["skin_data"] = skin_data
	output.set("_surfaces", prepared_surfaces)
	for surface: int in range(source.get_surface_count()):
		var raw: Dictionary = RenderingServer.mesh_get_surface(source.get_rid(), surface)
		var arrays := source.surface_get_arrays(surface)
		var copied_raw: Dictionary = RenderingServer.mesh_get_surface(output.get_rid(), surface)
		for field: String in ["vertex_data", "attribute_data", "index_data", "lods",
			"blend_shape_data", "format", "vertex_count", "index_count", "aabb", "uv_scale"]:
			if raw.get(field) != copied_raw.get(field):
				return {"valid": false, "reason": "source_surface_buffer_changed:" + field}
		var copied := output.surface_get_arrays(surface)
		for field: int in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TANGENT,
			Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2, Mesh.ARRAY_INDEX]:
			if arrays[field] != copied[field]:
				return {"valid": false, "reason": "source_surface_attribute_changed:%s" % field}
	if maximum_sum_error > 0.000001:
		return {"valid": false, "reason": "heel_weight_sum_changed"}
	# Use the repaired visible mesh for shadows too; an old auxiliary shadow
	# skin would still show the heel in the incorrect position.
	return {"valid": true, "mesh": output, "changed_vertices": changes,
		"original_surface_data_preserved": true, "maximum_weight_sum_error": maximum_sum_error}
