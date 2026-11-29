extends RefCounted
## Fits Original Lumo to the actual seat, pedals and clear space above the back.
## Positions the existing adapter and solves only leg and tail joint angles.
## The authored actor, skeleton proportions, clips and chassis remain unchanged.

## The authored DriverSeat marker supplies the nominal adapter placement.
## The visible cushion is fitted separately to the evaluated buttock skin.
const SEAT_TO_ADAPTER := Vector3(0.0, -0.637, 0.052)
## Pedal contact inside the footwell, in Coachwork space (see build_karts.py).
const PEDAL_SUPPORT := Vector3(0.15, 0.2295, -0.40)
const TAIL_BONES := ["TailBase", "Tail1"]
## The tail leaves the cockpit through the gap under the seat back and rises
## behind it.
const TAIL_PITCHES := [-38.0, -78.0]
const TAIL_YAWS := [0.0, 0.0]
const TOE_LIFT := 0.25
const SOLE_CLEARANCE := 0.003
const SEAT_CLEARANCE := 0.008
const MAX_SEAT_CORRECTION := 0.18
const TAIL_MOTION = preload("res://scripts/games/kart_lumo_tail_motion.gd")
const SOLE_SKIN = preload("res://scripts/games/kart_lumo_sole_skin.gd")
var sole_skin_report: Dictionary = {}
var _pelvis_support_samples: Array = []
var _cockpit: Node3D
var kart: Node3D
var skeleton: Skeleton3D
var tail_motion: RefCounted = TAIL_MOTION.new()
var _adapter: Node3D
var _sprung_body: Node3D
var _body_frame := Transform3D.IDENTITY
var _pedal_up := Vector3.UP
var maximum_foot_error := 0.0
var seat_contact_error := INF
var seat_contact_verified := false
var support_points: Array[Vector3] = []
var foot_targets: Array[Vector3] = []
var _legs: Array[PackedInt32Array] = []
var _foot_bases: Array[Basis] = []
var _neutral_rotations: Dictionary = {}
var _lengths: Array[Vector2] = []
var _foot_samples: Array = [[], []]
var _sole_samples: Array = [[], []]
var _skin_bone_poses: Array[Transform3D] = []
var _tail_bones := PackedInt32Array()
var _sampled_tail_rotations: Array[Quaternion] = []
var _applied_tail_rotations: Array[Quaternion] = []
var _tail_applied := false
## Knees point up and outwards, past the steering column, as in a real kart.
var _knee_poles: Array[Vector3] = [Vector3(-0.52, 0.80, -0.05), Vector3(0.52, 0.80, -0.05)]


func bind_visual(vehicle: Node3D, adapter) -> bool:
	if not is_instance_valid(vehicle.get("production_vehicle")) or adapter == null:
		return false
	kart = vehicle
	_adapter = adapter
	skeleton = adapter.actor.skeleton
	if skeleton == null or skeleton.get_bone_count() != 65:
		return false
	sole_skin_report = SOLE_SKIN.apply(adapter.actor, skeleton)
	if not bool(sole_skin_report.get("active", false)):
		push_error("Original Lumo sole fitting failed: " + str(sole_skin_report))
		return false
	for tail_name in TAIL_BONES:
		var bone := skeleton.find_bone(tail_name)
		if bone < 0:
			return false
		_tail_bones.append(bone)
	_sampled_tail_rotations.resize(_tail_bones.size())
	_applied_tail_rotations.resize(_tail_bones.size())
	var coachwork: Node3D = vehicle.production_vehicle.asset_root.find_child("Coachwork", true, false)
	if coachwork == null:
		return false
	# The previous procedural seat sits lower and farther back. Keep its
	# source pose untouched; place this adapter in the imported seat frame.
	var seat_marker: Node3D = vehicle.production_vehicle.asset_root.find_child("DriverSeat", true, false)
	if seat_marker == null:
		return false
	adapter.position = kart.to_local(seat_marker.global_position) + SEAT_TO_ADAPTER
	# The old 2031 karts keep their existing seat position; R02 receives measured contact.
	if vehicle.production_vehicle.has_method("is_r02") and vehicle.production_vehicle.is_r02():
		if vehicle.production_vehicle.has_method("driver_origin_offset"):
			adapter.position += vehicle.production_vehicle.driver_origin_offset()
		if not _fit_seat_surface(vehicle, adapter):
			return false
	_capture_foot_samples(adapter.actor)
	for side_name in ["L", "R"]:
		var side := -1.0 if side_name == "L" else 1.0
		var thigh := skeleton.find_bone("Thigh." + side_name)
		var shin := skeleton.find_bone("Shin." + side_name)
		var foot := skeleton.find_bone("Foot." + side_name)
		var toe := skeleton.find_bone("Toe." + side_name)
		var tip := skeleton.find_bone("ToeTip." + side_name)
		if mini(mini(thigh, shin), mini(foot, mini(toe, tip))) < 0:
			return false
		_legs.append(PackedInt32Array([thigh, shin, foot]))
		for bone in [thigh, shin, foot, toe, tip]:
			_neutral_rotations[bone] = skeleton.get_bone_pose_rotation(bone)
		var hip_pose := skeleton.get_bone_global_pose(thigh)
		var knee_pose := skeleton.get_bone_global_pose(shin)
		var foot_pose := skeleton.get_bone_global_pose(foot)
		_lengths.append(Vector2(hip_pose.origin.distance_to(knee_pose.origin), knee_pose.origin.distance_to(foot_pose.origin)))
		var to_kart := kart.global_transform.affine_inverse() * skeleton.global_transform
		var neutral: Transform3D = to_kart * foot_pose
		var toe_point := to_kart * skeleton.get_bone_global_pose(toe).origin
		var forward := toe_point - neutral.origin
		forward.y = 0.0
		if forward.length_squared() < 0.000001:
			return false
		# Straighten the existing outward toe direction, then lift the toe
		# slightly so the long original shoe clears the rounded bonnet.
		var yaw := Basis(Quaternion(forward.normalized(), Vector3.FORWARD))
		var desired := Basis(Quaternion(Vector3.RIGHT, TOE_LIFT)) * yaw * neutral.basis
		_foot_bases.append(desired)
		var samples := _foot_vertices(side_name, neutral)
		if samples.is_empty():
			return false
		var lowest := INF
		for vertex in samples:
			lowest = minf(lowest, (desired * vertex).y)
		var contact := Vector3.ZERO
		var count := 0
		for vertex in samples:
			var offset := desired * vertex
			if offset.y <= lowest + 0.0005:
				contact += offset
				count += 1
		contact /= float(count)
		contact.y = lowest
		# The front rubber grip is at y=.7175,z=-.30 inside Coachwork.
		# Its actual imported stance transform supplies the pedal's X scale.
		var support := kart.to_local(coachwork.to_global(Vector3(side * PEDAL_SUPPORT.x, PEDAL_SUPPORT.y, PEDAL_SUPPORT.z)))
		support_points.append(support)
		foot_targets.append(support + Vector3.UP * SOLE_CLEARANCE - contact)
	_fit_sole_height()
	_capture_sole_contacts()
	if not _install_physical_supports(vehicle):
		return false
	if vehicle.production_vehicle.has_method("sprung_node"):
		_sprung_body = vehicle.production_vehicle.sprung_node() as Node3D
		if is_instance_valid(_sprung_body):
			_body_frame = kart.global_transform.affine_inverse() * _sprung_body.global_transform
	if not adapter.bind_production_controls():
		return false
	return true


func _install_physical_supports(vehicle: Node3D) -> bool:
	if not vehicle.production_vehicle.has_method("install_driver_cockpit"):
		return false
	_capture_pelvis_support_samples()
	if _pelvis_support_samples.is_empty():
		return false
	_read_skin_poses()
	var to_kart := kart.global_transform.affine_inverse() * skeleton.global_transform
	var hips := (to_kart * skeleton.get_bone_global_pose(_legs[0][0]).origin
		+ to_kart * skeleton.get_bone_global_pose(_legs[1][0]).origin) * 0.5
	var knees := (to_kart * skeleton.get_bone_global_pose(_legs[0][1]).origin
		+ to_kart * skeleton.get_bone_global_pose(_legs[1][1]).origin) * 0.5
	var thigh_axis := knees - hips
	if thigh_axis.length_squared() < 0.0001:
		return false
	# The original buttocks are largely weighted to Thigh.L/Thigh.R and
	# blend a little with TailBase. Root/SpineLower alone samples the waist.
	# Keep the proximal upper leg; a bent knee must not set the seat height.
	var proximal: Array = []
	var low := INF
	for record: Dictionary in _pelvis_support_samples:
		var point := to_kart * _skin_point(record)
		var along := (point - hips).dot(thigh_axis) / thigh_axis.length_squared()
		if along > 0.70:
			continue
		proximal.append(record)
		low = minf(low, point.y)
	_pelvis_support_samples = proximal
	var selected: Array = []
	var center := Vector3.ZERO
	for record: Dictionary in _pelvis_support_samples:
		var point := to_kart * _skin_point(record)
		if point.y <= low + 0.018:
			selected.append(record)
			center += point
	if selected.is_empty() or not is_finite(low):
		return false
	_pelvis_support_samples = selected
	center /= float(selected.size())
	# Vertex density differs across the two halves of the original mesh.
	# The real hip midpoint keeps the cushion centred beneath both buttocks.
	center.x = hips.x
	center.y = low - SEAT_CLEARANCE
	var bounds_min := Vector3.INF
	var bounds_max := -Vector3.INF
	for side_name: String in ["L", "R"]:
		for point: Vector3 in _foot_vertices(side_name, Transform3D.IDENTITY):
			bounds_min = bounds_min.min(point)
			bounds_max = bounds_max.max(point)
	if not bounds_min.is_finite() or not bounds_max.is_finite():
		return false
	_cockpit = vehicle.production_vehicle.install_driver_cockpit(
		kart, center, support_points, AABB(bounds_min, bounds_max - bounds_min))
	if not is_instance_valid(_cockpit):
		return false
	var contact := physical_support_evidence()
	var distance: float = contact.seat.distance_m
	seat_contact_error = absf(distance - SEAT_CLEARANCE)
	seat_contact_verified = is_finite(distance) and distance >= 0.0 and seat_contact_error < 0.003
	return seat_contact_verified


func _capture_pelvis_support_samples() -> void:
	for item in _adapter.actor.find_children("*", "MeshInstance3D", true, false):
		var mesh := item as MeshInstance3D
		if mesh.skin == null:
			continue
		var bones := PackedInt32Array()
		var binds: Array[Transform3D] = []
		var pelvis: Array[bool] = []
		var tail: Array[bool] = []
		for bind: int in range(mesh.skin.get_bind_count()):
			var bone := mesh.skin.get_bind_bone(bind)
			if bone < 0:
				bone = skeleton.find_bone(mesh.skin.get_bind_name(bind))
			if bone < 0:
				return
			bones.append(bone)
			binds.append(mesh.skin.get_bind_pose(bind))
			var label := skeleton.get_bone_name(bone)
			pelvis.append(label in ["Root", "Pelvis", "SpineLower", "Thigh.L", "Thigh.R"])
			# TailBase blending is part of the anatomical rump, not free fur.
			tail.append(label.begins_with("Tail") and label != "TailBase")
		for surface: int in range(mesh.mesh.get_surface_count()):
			var arrays := mesh.mesh.surface_get_arrays(surface)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var joints: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
			if vertices.is_empty() or joints.is_empty():
				continue
			var stride: int = joints.size() / vertices.size()
			for vertex: int in range(vertices.size()):
				var pelvis_weight := 0.0
				var tail_weight := 0.0
				for slot: int in range(stride):
					var offset := vertex * stride + slot
					if pelvis[joints[offset]]:
						pelvis_weight += weights[offset]
					if tail[joints[offset]]:
						tail_weight += weights[offset]
				if pelvis_weight < 0.65 or tail_weight > 0.05:
					continue
				var record := {"bones": PackedInt32Array(),
					"points": PackedVector3Array(), "weights": PackedFloat32Array()}
				for slot: int in range(stride):
					var offset := vertex * stride + slot
					if weights[offset] <= 0.0:
						continue
					var bind: int = joints[offset]
					record.bones.append(bones[bind])
					record.points.append(binds[bind] * vertices[vertex])
					record.weights.append(weights[offset])
				_pelvis_support_samples.append(record)


## QA samples use evaluated visible skin and actual cushion/pedal triangles.
## The original endpoint/SOLE_CLEARANCE checks remain separate IK diagnostics.
func physical_support_evidence() -> Dictionary:
	if not is_instance_valid(_cockpit):
		return {"active": false}
	_read_skin_poses()
	var result := {"active": true, "up": [_pedal_up.x, _pedal_up.y, _pedal_up.z],
		"sole_skin": sole_skin_report, "feet": [], "seat": {}}
	for side: int in range(2):
		result.feet.append(_support_evidence(_sole_samples[side],
			"Pedal_L" if side == 0 else "Pedal_R"))
	result.seat = _support_evidence(_pelvis_support_samples, "SeatCushion")
	return result


func _support_evidence(records: Array, part: String) -> Dictionary:
	var to_kart := kart.global_transform.affine_inverse() * skeleton.global_transform
	var low := INF
	var points: Array[Vector3] = []
	for record: Dictionary in records:
		var point := to_kart * _skin_point(record)
		points.append(point)
		low = minf(low, point.dot(_pedal_up))
	var selected: Array = []
	var nearest := INF
	for point: Vector3 in points:
		if point.dot(_pedal_up) > low + 0.001:
			continue
		selected.append([point.x, point.y, point.z])
		nearest = minf(nearest, float(_cockpit.support_distance(point, _pedal_up, part)))
	return {"part": part, "points": selected, "surface_found": is_finite(nearest),
		"distance_m": nearest if is_finite(nearest) else -1.0,
		"expected_gap_m": SEAT_CLEARANCE if part == "SeatCushion" else SOLE_CLEARANCE}


func _fit_seat_surface(vehicle: Node3D, adapter: Node3D) -> bool:
	var seat: Node3D = vehicle.production_vehicle.asset_root.find_child("SeatAnchor", true, false) as Node3D
	if seat == null:
		return false
	var pelvis_bone: int = skeleton.find_bone("Pelvis")
	if pelvis_bone < 0:
		return false
	var seat_in_kart: Vector3 = kart.to_local(seat.to_global(Vector3.ZERO))
	skeleton.force_update_all_bone_transforms()
	var to_kart: Transform3D = kart.global_transform.affine_inverse() * skeleton.global_transform
	var pose_cache: Array[Transform3D] = []
	for bone in range(skeleton.get_bone_count()):
		pose_cache.append(skeleton.get_bone_global_pose(bone))
	var lowest := INF
	var matching_vertices := 0
	for item in adapter.actor.visual.find_children("*", "MeshInstance3D", true, false):
		var mesh: MeshInstance3D = item as MeshInstance3D
		if mesh.skin == null or mesh.mesh == null:
			continue
		var binding: Array[int] = []
		var inverses: Array[Transform3D] = []
		for index in range(mesh.skin.get_bind_count()):
			var bone: int = mesh.skin.get_bind_bone(index)
			if bone < 0:
				bone = skeleton.find_bone(mesh.skin.get_bind_name(index))
			binding.append(bone)
			inverses.append(mesh.skin.get_bind_pose(index))
		for surface in range(mesh.mesh.get_surface_count()):
			var arrays: Array = mesh.mesh.surface_get_arrays(surface)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var joints: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
			if vertices.is_empty() or joints.is_empty() or joints.size() != weights.size():
				continue
			var stride: int = joints.size() / vertices.size()
			if stride <= 0:
				continue
			for index in range(vertices.size()):
				var weight_on_pelvis := 0.0
				for slot in range(stride):
					var bind_index: int = joints[index * stride + slot]
					if bind_index >= 0 and bind_index < binding.size() and binding[bind_index] == pelvis_bone:
						weight_on_pelvis += weights[index * stride + slot]
				if weight_on_pelvis < 0.42:
					continue
				var skinned := Vector3.ZERO
				for slot in range(stride):
					var bind_index: int = joints[index * stride + slot]
					var weight: float = weights[index * stride + slot]
					if weight <= 0.0 or bind_index >= binding.size() or binding[bind_index] < 0:
						continue
					skinned += (pose_cache[binding[bind_index]] * inverses[bind_index] * vertices[index]) * weight
				var point: Vector3 = to_kart * skinned
				if absf(point.x - seat_in_kart.x) > 0.34 or absf(point.z - seat_in_kart.z) > 0.41:
					continue
				if absf(point.y - seat_in_kart.y) > 0.64:
					continue
				lowest = minf(lowest, point.y)
				matching_vertices += 1
	if matching_vertices < 4 or not is_finite(lowest):
		# Never claim a seated contact when a mesh does not provide real skin data.
		return false
	var target: float = seat_in_kart.y + SEAT_CLEARANCE
	var correction := clampf(target - lowest, -MAX_SEAT_CORRECTION, MAX_SEAT_CORRECTION)
	adapter.position.y += correction
	seat_contact_error = absf(target - (lowest + correction))
	seat_contact_verified = seat_contact_error < 0.012
	return seat_contact_verified


func _fit_sole_height() -> void:
	# A few heel vertices blend across the ankle/shin. Fit their actual skin
	# after IK once at bind time; rigid-foot bounds alone are insufficient.
	for iteration in range(14):
		advance_tick()
		var error := 0.0
		for side in range(2):
			var points := _foot_vertices("L" if side == 0 else "R", Transform3D.IDENTITY)
			var lowest := INF
			for point in points:
				lowest = minf(lowest, point.dot(_pedal_up))
			var correction := support_points[side].dot(_pedal_up) + SOLE_CLEARANCE - lowest
			error = maxf(error, absf(correction))
			foot_targets[side] += _pedal_up * correction
		if error < 0.00005:
			break
	advance_tick()


func _capture_foot_samples(actor: Node3D) -> void:
	for item in actor.find_children("*", "MeshInstance3D", true, false):
		var mesh := item as MeshInstance3D
		if mesh.skin == null:
			continue
		var bones: Array[int] = []
		var bind_poses: Array[Transform3D] = []
		var selected: Array[int] = []
		for bind in range(mesh.skin.get_bind_count()):
			var bone := mesh.skin.get_bind_bone(bind)
			if bone < 0:
				bone = skeleton.find_bone(mesh.skin.get_bind_name(bind))
			bones.append(bone)
			bind_poses.append(mesh.skin.get_bind_pose(bind))
			var bone_name := str(skeleton.get_bone_name(bone))
			var is_foot := bone_name.begins_with("Foot.") or bone_name.begins_with("Toe.") or bone_name.begins_with("ToeTip.")
			selected.append((0 if bone_name.ends_with(".L") else 1) if is_foot else -1)
		for surface in range(mesh.mesh.get_surface_count()):
			var arrays := mesh.mesh.surface_get_arrays(surface)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var joints: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
			var influences: int = joints.size() / vertices.size()
			var labels: Array[Vector2] = []
			for index in range(vertices.size()):
				var foot_weight := Vector2.ZERO
				for slot in range(influences):
					var offset := index * influences + slot
					var weight := weights[offset]
					if weight <= 0.0:
						continue
					var joint := joints[offset]
					if selected[joint] >= 0:
						foot_weight[selected[joint]] += weight
				labels.append(foot_weight)
			var included: Array[PackedByteArray] = [PackedByteArray(), PackedByteArray()]
			for side in range(2):
				included[side].resize(vertices.size())
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			for offset in range(0, indices.size(), 3):
				for side in range(2):
					if labels[indices[offset]][side] >= 0.49 or labels[indices[offset + 1]][side] >= 0.49 or labels[indices[offset + 2]][side] >= 0.49:
						for corner in range(3):
							included[side][indices[offset + corner]] = 1
			for index in range(vertices.size()):
				if included[0][index] or included[1][index]:
					var record := {"bones": PackedInt32Array(), "points": PackedVector3Array(), "weights": PackedFloat32Array()}
					for slot in range(influences):
						var offset := index * influences + slot
						if weights[offset] > 0.0:
							var joint := joints[offset]
							record.bones.append(bones[joint])
							record.points.append(bind_poses[joint] * vertices[index])
							record.weights.append(weights[offset])
					for side in range(2):
						if included[side][index]:
							_foot_samples[side].append(record)


func _foot_vertices(side_name: String, foot_in_kart: Transform3D) -> Array[Vector3]:
	var result: Array[Vector3] = []
	var to_foot := foot_in_kart.affine_inverse() * kart.global_transform.affine_inverse() * skeleton.global_transform
	var matrices: Array[Transform3D] = []
	for bone in range(skeleton.get_bone_count()):
		matrices.append(skeleton.get_bone_global_pose(bone))
	for record in _foot_samples[0 if side_name == "L" else 1]:
		var posed := Vector3.ZERO
		for index in range(record.bones.size()):
			posed += (matrices[record.bones[index]] * record.points[index]) * record.weights[index]
		result.append(to_foot * posed)
	return result


func _capture_sole_contacts() -> void:
	_skin_bone_poses.resize(skeleton.get_bone_count())
	_read_skin_poses()
	var to_kart := kart.global_transform.affine_inverse() * skeleton.global_transform
	for side in range(2):
		# Retain the underside band, including weighted ankle/heel transitions.
		# Animation changes the nearby blend slightly; it cannot make upper-shoe
		# vertices become the lowest surface while this fixed foot basis is held.
		for record in _foot_samples[side]:
			var point := to_kart * _skin_point(record)
			if point.y < support_points[side].y + SOLE_CLEARANCE + 0.03:
				_sole_samples[side].append(record)


func _read_skin_poses() -> void:
	for bone in range(_skin_bone_poses.size()):
		_skin_bone_poses[bone] = skeleton.get_bone_global_pose(bone)


func _skin_point(record: Dictionary) -> Vector3:
	var point := Vector3.ZERO
	for index in range(record.bones.size()):
		point += (_skin_bone_poses[record.bones[index]] * record.points[index]) * record.weights[index]
	return point


func _sole_height(side: int) -> float:
	var to_kart := kart.global_transform.affine_inverse() * skeleton.global_transform
	var lowest := INF
	for record in _sole_samples[side]:
		lowest = minf(lowest, (to_kart * _skin_point(record)).dot(_pedal_up))
	return lowest


func is_usable() -> bool:
	return is_instance_valid(skeleton) and _legs.size() == 2 and foot_targets.size() == 2


func advance_tick(delta: float = 0.0) -> void:
	if not is_usable():
		return
	if delta > 0.0 and is_instance_valid(_adapter):
		tail_motion.advance(delta, float(kart.get("motion_speed")), float(kart.get("motion_steer")),
			bool(kart.get("motion_drift")), bool(kart.get("motion_boost")), bool(kart.get("driver_airborne")),
			float(_adapter.get("landing_amount")), float(_adapter.get("hit_amount")), bool(kart.get("reduced_motion")))
	_solve_pose()
	_apply_tail_clearance()
	if _sole_samples[0].is_empty() or _sole_samples[1].is_empty():
		return
	# The existing celebration animates the pelvis. A weighted heel therefore
	# needs a small skin-based correction even with an exact ankle endpoint.
	# Reuse the cached underside band and pose array; no full-mesh scan per frame.
	for iteration in range(3):
		_read_skin_poses()
		var largest_error := 0.0
		for side in range(2):
			var correction := support_points[side].dot(_pedal_up) + SOLE_CLEARANCE - _sole_height(side)
			largest_error = maxf(largest_error, absf(correction))
			foot_targets[side] += _pedal_up * correction
		if largest_error < 0.00005:
			break
		_solve_pose()


func prepare_animation_frame() -> void:
	if not is_instance_valid(skeleton):
		return
	# Remove only our previous correction before the source clip is sampled.
	# An external clip change may already have replaced this bone; preserve it.
	if _tail_applied:
		for index in range(_tail_bones.size()):
			var current := skeleton.get_bone_pose_rotation(_tail_bones[index])
			if current.is_equal_approx(_applied_tail_rotations[index]):
				skeleton.set_bone_pose_rotation(_tail_bones[index], _sampled_tail_rotations[index])
	skeleton.force_update_all_bone_transforms()
	_tail_applied = false
	_follow_sprung_seat()


func _follow_sprung_seat() -> void:
	if not is_instance_valid(_sprung_body) or not is_instance_valid(_adapter):
		return
	var current: Transform3D = kart.global_transform.affine_inverse() * _sprung_body.global_transform
	var change: Transform3D = current * _body_frame.affine_inverse()
	_body_frame = current
	if change.is_equal_approx(Transform3D.IDENTITY):
		return
	# Follow the real sprung seat and pedals, including shell roll and heave.
	# The unchanged animation adapter then solves hands against the live wheel.
	_adapter.transform = change * _adapter.transform
	var rotation: Basis = change.basis.orthonormalized()
	_pedal_up = (rotation * _pedal_up).normalized()
	for side: int in range(2):
		support_points[side] = change * support_points[side]
		foot_targets[side] = change * foot_targets[side]
		_knee_poles[side] = change * _knee_poles[side]
		_foot_bases[side] = rotation * _foot_bases[side]


func sole_support_error() -> float:
	if not is_usable() or _sole_samples[0].is_empty() or _sole_samples[1].is_empty():
		return INF
	_read_skin_poses()
	return maxf(absf(_sole_height(0) - support_points[0].dot(_pedal_up) - SOLE_CLEARANCE),
		absf(_sole_height(1) - support_points[1].dot(_pedal_up) - SOLE_CLEARANCE))


func _apply_tail_clearance() -> void:
	if _tail_applied or _tail_bones.is_empty():
		return
	var skeleton_frame := skeleton.global_basis.get_rotation_quaternion()
	var kart_frame := _adapter.global_basis.get_rotation_quaternion() if is_instance_valid(_adapter) else kart.global_basis.get_rotation_quaternion()
	# Keep the first section behind the rump, then lift the next section over
	# the seat. Original lengths, downstream joints and live clip motion stay.
	for index in range(_tail_bones.size()):
		var bone := _tail_bones[index]
		_sampled_tail_rotations[index] = skeleton.get_bone_pose_rotation(bone)
		var original := skeleton.get_bone_global_pose(bone).basis.get_rotation_quaternion()
		# Keep the anatomically attached root fixed; bounded secondary response
		# begins at the next joint, above the physical gap behind the seat.
		var secondary: Vector2 = tail_motion.angles if index == 1 else Vector2.ZERO
		var tilt := Quaternion(Vector3.UP, deg_to_rad(TAIL_YAWS[index]) + secondary.x) * Quaternion(Vector3.RIGHT, deg_to_rad(TAIL_PITCHES[index]) + secondary.y)
		var delta := skeleton_frame.inverse() * kart_frame * tilt * kart_frame.inverse() * skeleton_frame
		_set_global_rotation(bone, (delta * original).normalized())
		_applied_tail_rotations[index] = skeleton.get_bone_pose_rotation(bone)
	_tail_applied = true


func _solve_pose() -> void:
	maximum_foot_error = 0.0
	# Every solve starts from the same authored seated leg orientations.
	# Keeping a prior IK rotation accumulates axial twist at 60 Hz and makes
	# the weighted heel skin jump whenever the 30 Hz source clip evaluates.
	for bone in _neutral_rotations:
		skeleton.set_bone_pose_rotation(int(bone), _neutral_rotations[bone])
	skeleton.force_update_all_bone_transforms()
	for side in range(2):
		_solve_leg(side)


func _set_global_rotation(bone: int, desired: Quaternion) -> void:
	var parent := skeleton.get_bone_parent(bone)
	var frame := Quaternion.IDENTITY
	if parent >= 0:
		# Imported Godot poses already contain the local rest orientation.
		frame = skeleton.get_bone_global_pose(parent).basis.get_rotation_quaternion()
	skeleton.set_bone_pose_rotation(bone, (frame.inverse() * desired).normalized())
	skeleton.force_update_all_bone_transforms()


func _solve_leg(side: int) -> void:
	var leg := _legs[side]
	var hip := skeleton.get_bone_global_pose(leg[0]).origin
	var knee := skeleton.get_bone_global_pose(leg[1]).origin
	var target := skeleton.to_local(kart.to_global(foot_targets[side]))
	var direction := target - hip
	var a := _lengths[side].x
	var b := _lengths[side].y
	var distance := clampf(direction.length(), absf(a - b) + 0.00001, a + b - 0.00001)
	direction = direction.normalized()
	var pole := skeleton.to_local(kart.to_global(_knee_poles[side])) - hip
	var bend := (pole - direction * pole.dot(direction)).normalized()
	var along := (a * a - b * b + distance * distance) / (2.0 * distance)
	var height := sqrt(maxf(0.0, a * a - along * along))
	var desired_knee := hip + direction * along + bend * height
	var thigh_delta := Quaternion((knee - hip).normalized(), (desired_knee - hip).normalized())
	_set_global_rotation(leg[0], thigh_delta * skeleton.get_bone_global_pose(leg[0]).basis.get_rotation_quaternion())
	knee = skeleton.get_bone_global_pose(leg[1]).origin

	# The second rotation preserves both bone lengths; only joint angles move.
	var shin_delta := Quaternion((skeleton.get_bone_global_pose(leg[2]).origin - knee).normalized(), (target - knee).normalized())
	_set_global_rotation(leg[1], shin_delta * skeleton.get_bone_global_pose(leg[1]).basis.get_rotation_quaternion())
	var desired_basis := skeleton.global_basis.inverse() * kart.global_basis * _foot_bases[side]
	_set_global_rotation(leg[2], desired_basis.get_rotation_quaternion())
	maximum_foot_error = maxf(maximum_foot_error,
		skeleton.to_global(skeleton.get_bone_global_pose(leg[2]).origin).distance_to(kart.to_global(foot_targets[side])))
