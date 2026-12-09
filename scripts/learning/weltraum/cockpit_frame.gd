extends Control
## Canvas-only cockpit glass frame. All motion beyond the window is true 3D.
var power := 0.0
var command := 0.0
var active := false
var calm := false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)

func _process(delta: float) -> void:
	var old := power
	power = command if calm else move_toward(power, command, delta * 1.8)
	if not is_equal_approx(old, power):
		queue_redraw()

func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, size / Vector2(960, 540))
	var cyan := Color("#75edf4")
	var metal := Color("#192e3d")
	var rim := Color("#345869")
	for side: int in [-1, 1]:
		var inner := PackedVector2Array()
		for p: Vector2 in [Vector2(0, 0), Vector2(235, 0), Vector2(128, 67), Vector2(74, 160), Vector2(48, 288), Vector2(74, 358), Vector2(161, 408), Vector2(305, 441), Vector2(356, 540), Vector2(0, 540)]:
			inner.append(_mirror(p, side))
		draw_colored_polygon(inner, metal)
		var shield := PackedVector2Array()
		for p: Vector2 in [Vector2(0, 0), Vector2(188, 0), Vector2(109, 54), Vector2(52, 152), Vector2(27, 290), Vector2(45, 367), Vector2(125, 427), Vector2(290, 464), Vector2(333, 540), Vector2(0, 540)]:
			shield.append(_mirror(p, side))
		draw_colored_polygon(shield, Color("#0a141f"))
		var border := inner.slice(1, 9)
		draw_polyline(border, Color("#182b38"), 7.0, true)
		draw_polyline(border, rim, 2.0, true)
		var traced := PackedVector2Array()
		for p: Vector2 in [Vector2(60, 179), Vector2(44, 253), Vector2(38, 285), Vector2(52, 327)]:
			traced.append(_mirror(p, side))
		draw_polyline(traced, Color(cyan, 0.13 + 0.18 * power), 8.0, true)
		draw_polyline(traced, Color(cyan, 0.5 + 0.4 * power), 2.0, true)
		for p: Vector2 in [Vector2(76, 58), Vector2(51, 143), Vector2(28, 303), Vector2(95, 404), Vector2(145, 434)]:
			draw_circle(_mirror(p, side), 2.0, Color("#8aacbd"), true, -1.0, true)
	draw_colored_polygon(PackedVector2Array([Vector2(170, 540), Vector2(225, 477), Vector2(315, 431), Vector2(645, 431), Vector2(735, 477), Vector2(790, 540)]), Color("#0c1723"))
	draw_polyline(PackedVector2Array([Vector2(170, 540), Vector2(225, 477), Vector2(315, 431), Vector2(645, 431), Vector2(735, 477), Vector2(790, 540)]), rim, 2.0, true)
	if not active:
		return
	var center := Vector2(480, 270)
	for dir: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		draw_line(center + dir * 16.0, center + dir * 26.0, Color(cyan, 0.62), 1.0, true)

func _mirror(p: Vector2, side: int) -> Vector2:
	return Vector2(p.x if side == 1 else 960.0 - p.x, p.y)
