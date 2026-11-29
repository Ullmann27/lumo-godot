extends Node3D
## Visible seat, footwell and pedal surfaces for the opened production cockpit.
## The seat owner supplies the already fitted body/foot contacts once at bind.
## All parts then follow the existing sprung chassis; no second animation clock.

const VISIBLE_GEOMETRY = preload("res://scripts/games/kart_visible_geometry.gd")

var _kart: Node3D
var _contact_parts: Dictionary = {}


func build(
	kart: Node3D, seat_top: Vector3, pedals: Array[Vector3], shoe_bounds: AABB
) -> bool:
	if not is_instance_valid(kart) or pedals.size() != 2 or not seat_top.is_finite():
		return false
	for point: Vector3 in pedals:
		if not point.is_finite():
			return false
	_kart = kart
	name = "DriverCockpit"
	var upholstery := _finish("DriverSeatPadding", Color("1c293b"), 0.93, 0.0)
	var metal := _finish("DriverPedalMount", Color("485c73"), 0.38, 0.72)
	var rubber := _finish("DriverPedalRubber", Color("142333"), 0.89, 0.0)
	var floor_top := minf(pedals[0].y, pedals[1].y) - 0.075
	var floor_min := Vector2(minf(shoe_bounds.position.x - 0.035, seat_top.x - 0.25),
		minf(shoe_bounds.position.z - 0.035, seat_top.z - 0.25))
	var floor_max := Vector2(maxf(shoe_bounds.end.x + 0.035, seat_top.x + 0.25),
		maxf(shoe_bounds.end.z + 0.035, seat_top.z + 0.25))
	var floor_center := (floor_min + floor_max) * 0.5
	_part("FootwellFloor", Vector3(floor_center.x, floor_top - 0.0125, floor_center.y),
		Vector3(floor_max.x - floor_min.x, 0.025, floor_max.y - floor_min.y), 0.009, metal)
	var mount_height := seat_top.y - 0.065 - floor_top + 0.004
	if mount_height <= 0.02:
		return false
	_part("SeatMount", Vector3(seat_top.x, floor_top - 0.004 + mount_height * 0.5, seat_top.z),
		Vector3(0.38, mount_height, 0.34), minf(0.009, mount_height * 0.25), metal)
	_part("SeatCushion", seat_top - Vector3(0.0, 0.0325, 0.0),
		Vector3(0.46, 0.065, 0.46), 0.018, upholstery, true)
	for side: int in range(2):
		var suffix := "L" if side == 0 else "R"
		var height := pedals[side].y - 0.018 - floor_top
		if height <= 0.0:
			return false
		_part("PedalMount_" + suffix,
			Vector3(pedals[side].x, floor_top + height * 0.5, pedals[side].z),
			Vector3(0.23, height, 0.23), 0.008, metal)
		_part("Pedal_" + suffix, pedals[side] - Vector3(0.0, 0.009, 0.0),
			Vector3(0.30, 0.018, 0.30), 0.005, rubber, true)
	return true


func _part(
	label: String, center: Vector3, dimensions: Vector3, radius: float,
	material: Material, contact: bool = false
) -> void:
	var visual := MeshInstance3D.new()
	visual.name = label
	visual.position = center
	visual.mesh = _rounded_box(dimensions, radius)
	visual.material_override = material
	add_child(visual)
	if contact:
		_contact_parts[label] = {"node": visual, "faces": VISIBLE_GEOMETRY.triangles(visual.mesh)}


func _finish(label: String, color: Color, roughness: float, metalness: float) -> Material:
	var material := StandardMaterial3D.new()
	material.resource_name = label
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = metalness
	return material


func _rounded_box(dimensions: Vector3, radius: float) -> ArrayMesh:
	var half := dimensions * 0.5
	var inner := half - Vector3.ONE * radius
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for normal: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.UP,
		Vector3.DOWN, Vector3.FORWARD, Vector3.BACK]:
		var u := Vector3.RIGHT if normal.x == 0.0 else Vector3.UP
		var v := normal.cross(u)
		var u_extent := absf(u.dot(half))
		var v_extent := absf(v.dot(half))
		var n_extent := absf(normal.dot(half))
		var us := _edge_samples(u_extent, radius)
		var vs := _edge_samples(v_extent, radius)
		for row: int in range(vs.size() - 1):
			for column: int in range(us.size() - 1):
				var corners: Array[Vector3] = [
					normal * n_extent + u * us[column] + v * vs[row],
					normal * n_extent + u * us[column + 1] + v * vs[row],
					normal * n_extent + u * us[column + 1] + v * vs[row + 1],
					normal * n_extent + u * us[column] + v * vs[row + 1]]
				# Godot front faces are clockwise. The analytic normal is outward.
				for index: int in [0, 2, 1, 0, 3, 2]:
					var point := corners[index]
					var inset := Vector3(clampf(point.x, -inner.x, inner.x),
						clampf(point.y, -inner.y, inner.y), clampf(point.z, -inner.z, inner.z))
					var rounded_normal := (point - inset).normalized()
					surface.set_normal(rounded_normal)
					surface.add_vertex(inset + rounded_normal * radius)
	surface.index()
	return surface.commit()


func _edge_samples(extent: float, radius: float) -> PackedFloat32Array:
	return PackedFloat32Array([-extent, -extent + radius * 0.5, -extent + radius,
		0.0, extent - radius, extent - radius * 0.5, extent])


## A real triangle query against the same visible pad/cushion mesh captured by QA.
## Returns kart-space metres; INF means there is no supporting surface.
func support_distance(point: Vector3, up: Vector3, part: String) -> float:
	if not _contact_parts.has(part) or not is_instance_valid(_kart):
		return INF
	var record: Dictionary = _contact_parts[part]
	var visual: MeshInstance3D = record.node
	var origin := visual.to_local(_kart.to_global(point))
	var direction := visual.global_basis.inverse() * (_kart.global_basis * -up)
	var faces: PackedVector3Array = record.faces
	var nearest := INF
	for index: int in range(0, faces.size(), 3):
		var hit: Variant = Geometry3D.ray_intersects_triangle(
			origin, direction, faces[index], faces[index + 1], faces[index + 2])
		if hit is Vector3:
			var in_kart := _kart.to_local(visual.to_global(hit))
			var distance := (point - in_kart).dot(up)
			if distance >= -0.000001:
				nearest = minf(nearest, distance)
	return nearest
