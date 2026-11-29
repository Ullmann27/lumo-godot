extends RefCounted
## Original Lumo arm fit. The live steering wheel owns both grip targets.
## Solve shoulder/elbow/wrist analytically and approach each grip from behind
## the wheel plane. Do not stretch bones, move the chassis or relax contacts.

# Original Lumo's two source sleeves have different bind roll. The measured
# cuff envelopes require these anatomical forearm/wrist rolls; they are shared
# by every vehicle, while the live wheel still owns position and approach.
const FOREARM_ROLL_DEGREES := Vector2(-50.0, -15.0)
const WRIST_ROLL_DEGREES := Vector2(-20.0, 0.0)

var kart: Node3D
var adapter: Node3D
var skeleton: Skeleton3D
var wheel: Node3D
var _chains: Array[PackedInt32Array] = []
var _neutral: Array[Dictionary] = []
var _wrist_frames: Array[Basis] = []
var _bend_poles: Array[Vector3] = []
var endpoint_errors: Array[float] = [0.0, 0.0]
var reach_errors: Array[float] = [0.0, 0.0]


func bind(vehicle: Node3D, visual_adapter: Node3D) -> bool:
	if not is_instance_valid(vehicle) or not is_instance_valid(visual_adapter):
		return false
	var actor: Node3D = visual_adapter.get("actor") as Node3D
	if not is_instance_valid(actor):
		return false
	var rig: Skeleton3D = actor.get("skeleton") as Skeleton3D
	var control: Node3D = vehicle.get("steering_wheel") as Node3D
	if not is_instance_valid(rig) or not is_instance_valid(control):
		return false
	var grips: Array = vehicle.get("wheel_rest_grips")
	if grips.size() != 2:
		return false
	kart = vehicle
	adapter = visual_adapter
	skeleton = rig
	wheel = control
	skeleton.force_update_all_bone_transforms()
	for side: int in range(2):
		var suffix := "L" if side == 0 else "R"
		var chain := PackedInt32Array()
		for part: String in ["Clavicle.", "UpperArm.", "Forearm.", "Wrist.", "Hand."]:
			var bone := skeleton.find_bone(part + suffix)
			if bone < 0:
				_clear()
				return false
			chain.append(bone)
		for index: int in range(1, chain.size()):
			if skeleton.get_bone_parent(chain[index]) != chain[index - 1]:
				_clear()
				return false
		var wrist := skeleton.get_bone_global_pose(chain[3])
		var hand := skeleton.get_bone_global_pose(chain[4])
		var wrist_to_hand := wrist.affine_inverse() * hand.origin
		if wrist_to_hand.length_squared() < 0.000001:
			_clear()
			return false
		var neutral: Dictionary = {}
		for bone: int in chain:
			neutral[bone] = skeleton.get_bone_pose_rotation(bone)
		# The source grip has a real wrist-to-palm segment. Align that segment
		# toward the wheel from the driver's side; the sleeve then terminates
		# behind the rim instead of being folded through it by wrist CCD.
		var in_wheel := wheel.global_basis.orthonormalized().inverse() * (
			skeleton.global_basis.orthonormalized() * wrist.basis.orthonormalized())
		var approach := (in_wheel * wrist_to_hand).normalized()
		var palm_turn := Basis(Quaternion(approach, Vector3.FORWARD))
		var wrist_frame := (palm_turn * in_wheel).orthonormalized()
		wrist_frame *= Basis(Vector3.UP, deg_to_rad(WRIST_ROLL_DEGREES[side]))
		_wrist_frames.append(wrist_frame)
		# The bend pole stays in the sprung driver's frame, independently of
		# wheel rotation. Its dimensions come from the real neutral elbow/grip.
		var elbow := skeleton.to_global(skeleton.get_bone_global_pose(chain[2]).origin)
		var pole := wheel.to_local(elbow)
		var grip: Vector3 = grips[side]
		var sign_x := -1.0 if side == 0 else 1.0
		pole.x = sign_x * maxf(absf(pole.x), absf(grip.x) + 0.10)
		pole.y = minf(pole.y, -0.10)
		pole.z = maxf(pole.z, 0.18)
		_bend_poles.append(adapter.to_local(wheel.to_global(pole)))
		_chains.append(chain)
		_neutral.append(neutral)
	return is_usable()


func _clear() -> void:
	_chains.clear()
	_neutral.clear()
	_wrist_frames.clear()
	_bend_poles.clear()


func is_usable() -> bool:
	return is_instance_valid(skeleton) and is_instance_valid(wheel) and _chains.size() == 2


func solve(side: int, hand_target: Vector3) -> float:
	if not is_usable() or side < 0 or side > 1 or not hand_target.is_finite():
		return INF
	var chain: PackedInt32Array = _chains[side]
	# Every correction starts from the same measured seated arm. Source chest
	# movement remains live; no previous IK twist can accumulate at 60 Hz.
	for bone: int in _neutral[side]:
		skeleton.set_bone_pose_rotation(bone, _neutral[side][bone])
	skeleton.force_update_all_bone_transforms()
	var upper := skeleton.get_bone_global_pose(chain[1])
	var forearm := skeleton.get_bone_global_pose(chain[2])
	var wrist := skeleton.get_bone_global_pose(chain[3])
	var hand := skeleton.get_bone_global_pose(chain[4])
	var wrist_to_hand := wrist.affine_inverse() * hand.origin
	var wrist_basis := (skeleton.global_basis.orthonormalized().inverse() * (
		wheel.global_basis.orthonormalized() * _wrist_frames[side])).orthonormalized()
	var wrist_target := hand_target - wrist_basis * wrist_to_hand
	var first := forearm.origin - upper.origin
	var second := wrist.origin - forearm.origin
	var toward := wrist_target - upper.origin
	var length_a := first.length()
	var length_b := second.length()
	var distance := toward.length()
	if minf(length_a, length_b) < 0.00001 or distance < 0.00001:
		return INF
	var direction := toward / distance
	var reach := clampf(distance, absf(length_a - length_b) + 0.00001, length_a + length_b - 0.00001)
	var along := (length_a * length_a - length_b * length_b + reach * reach) / (2.0 * reach)
	var height := sqrt(maxf(0.0, length_a * length_a - along * along))
	var pole := skeleton.to_local(adapter.to_global(_bend_poles[side])) - upper.origin
	var bend := pole - direction * pole.dot(direction)
	if bend.length_squared() < 0.00000001:
		bend = first - direction * first.dot(direction)
	if bend.length_squared() < 0.00000001:
		return INF
	var elbow_target := upper.origin + direction * along + bend.normalized() * height
	var upper_turn := Quaternion(first.normalized(), (elbow_target - upper.origin).normalized())
	_set_global_rotation(chain[1], upper_turn * upper.basis.get_rotation_quaternion())
	forearm = skeleton.get_bone_global_pose(chain[2])
	wrist = skeleton.get_bone_global_pose(chain[3])
	var forearm_turn := Quaternion(
		(wrist.origin - forearm.origin).normalized(), (wrist_target - forearm.origin).normalized())
	var forearm_rotation := forearm_turn * forearm.basis.get_rotation_quaternion()
	# Rotate around the actual bone axis after locating the elbow and wrist.
	# Endpoints and source lengths stay fixed; sleeve volume clears the rim.
	forearm_rotation *= Quaternion(Vector3.UP, deg_to_rad(FOREARM_ROLL_DEGREES[side]))
	_set_global_rotation(chain[2], forearm_rotation)
	_set_global_rotation(chain[3], wrist_basis.get_rotation_quaternion())
	var actual := skeleton.to_global(skeleton.get_bone_global_pose(chain[4]).origin)
	endpoint_errors[side] = actual.distance_to(skeleton.to_global(hand_target))
	reach_errors[side] = absf(distance - reach) * skeleton.global_basis.get_scale().x
	return endpoint_errors[side]


func _set_global_rotation(bone: int, desired: Quaternion) -> void:
	var parent := skeleton.get_bone_parent(bone)
	var parent_frame := Quaternion.IDENTITY
	if parent >= 0:
		parent_frame = skeleton.get_bone_global_pose(parent).basis.get_rotation_quaternion()
	skeleton.set_bone_pose_rotation(bone, (parent_frame.inverse() * desired).normalized())
	skeleton.force_update_all_bone_transforms()
