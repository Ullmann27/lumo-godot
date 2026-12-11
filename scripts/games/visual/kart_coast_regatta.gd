extends Node3D
## A small sailing regatta off Sonnenhafen's coast road. Scenery only: the
## boats follow a closed course on the open sea, heel in the wind and bob on
## the swell. No collider; pausing the game stops them with everything else.

const NAVY := Color("1d3d58")
const WOOD := Color("b9926b")
const SAILS: Array[Color] = [
	Color("f6f1e2"), Color("f08a5d"), Color("3aa8a6"), Color("f0d56a"), Color("e28bb8"),
	Color("f6f1e2"),
]
const SEA_LEVEL := -2.17
const SPEED_MPS := 5.2

var centre := Vector3.ZERO
var axis_along := Vector3.FORWARD
var axis_out := Vector3.RIGHT
var radius := Vector2(170.0, 46.0)
var boats: Array[Node3D] = []
var phases := PackedFloat32Array()
var time := 0.0


static func install(world, sea: float, from_m: float, to_m: float) -> int:
	var middle: float = (from_m + to_m) * 0.5
	var here: Vector3 = world.position_at(middle, sea * 118.0)
	if world._ground_height(here.x, here.z) > -1.6:
		return 0
	var regatta = new()
	regatta.name = "SonnenhafenCoastRegatta"
	regatta.centre = Vector3(here.x, SEA_LEVEL, here.z)
	var chord: Vector3 = world.position_at(to_m, 0.0) - world.position_at(from_m, 0.0)
	regatta.axis_along = Vector3(chord.x, 0.0, chord.z).normalized()
	var road: Vector3 = world.position_at(middle, 0.0)
	regatta.axis_out = Vector3(here.x - road.x, 0.0, here.z - road.z).normalized()
	regatta.radius = Vector2(minf(chord.length() * 0.46, 190.0), 44.0)
	world.add_child(regatta)
	var count: int = 3 if world.low_detail else 6
	for i in range(count):
		# Keep the whole course on open water and clear of the road.
		var probe: Vector3 = regatta._course(float(i) / float(count) * TAU)
		if world._ground_height(probe.x, probe.z) > -1.6 or world._near_road(probe, 26.0):
			continue
		regatta._add_boat(world, i, float(i) / float(count) * TAU)
	regatta._place()
	return regatta.boats.size()


func _course(angle: float) -> Vector3:
	return centre + axis_along * cos(angle) * radius.x + axis_out * sin(angle) * radius.y


func _add_boat(world, index: int, phase: float) -> void:
	var boat := Node3D.new()
	boat.name = "RegattaBoat%d" % index
	var sail_color: Color = SAILS[index % SAILS.size()]
	_part(world, boat, "hull", Vector3.ZERO, Vector3(1.3, 0.95, 1.3), NAVY)
	_part(world, boat, "box", Vector3(0.0, 0.44, 0.4), Vector3(1.75, 0.16, 3.0), WOOD)
	_part(world, boat, "cylinder", Vector3(0.0, 3.4, -0.45), Vector3(0.075, 6.2, 0.075), Color("f6f1e2"))
	_part(world, boat, "sail", Vector3(0.0, 0.9, -0.45), Vector3(1.0, 1.08, 1.0), sail_color)
	_part(world, boat, "sail", Vector3(0.04, 1.0, -0.62), Vector3(1.0, 0.8, -0.64), Color("f6f1e2"))
	boat.scale = Vector3.ONE * 1.55
	add_child(boat)
	boats.append(boat)
	phases.append(phase)


func _part(world, boat: Node3D, kind: String, at: Vector3, size: Vector3, color: Color) -> void:
	var piece := MeshInstance3D.new()
	piece.mesh = world._shape(kind)
	var material: StandardMaterial3D = world._material(color).duplicate()
	if kind == "sail":
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
	piece.material_override = material
	piece.position = at
	piece.scale = size
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	piece.visibility_range_end = 420.0
	boat.add_child(piece)


func _process(delta: float) -> void:
	time += delta
	_place()


func _place() -> void:
	var lap: float = TAU * sqrt((radius.x * radius.x + radius.y * radius.y) * 0.5)
	var turn: float = time * SPEED_MPS / maxf(lap, 1.0) * TAU
	for i in range(boats.size()):
		var angle: float = phases[i] + turn
		var at: Vector3 = _course(angle)
		var ahead: Vector3 = _course(angle + 0.02)
		var boat: Node3D = boats[i]
		var swell: float = sin(time * 0.9 + float(i) * 1.7)
		boat.position = at + Vector3.UP * swell * 0.14
		var heading: Vector3 = (ahead - at).normalized()
		# The hull's bow points to local -Z.
		boat.basis = Basis.looking_at(heading, Vector3.UP).scaled(boat.scale)
		boat.rotate_object_local(Vector3.FORWARD, 0.14 + 0.05 * swell)
		boat.rotate_object_local(Vector3.RIGHT, 0.03 * cos(time * 0.9 + float(i) * 1.7))
