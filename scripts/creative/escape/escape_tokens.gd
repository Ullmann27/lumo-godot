extends RefCounted
## Leuchtende Kristall-Zeichen für den Zauberrahmen (Kreis, Dreieck, Quadrat,
## Stern) und das passende 2D-Bild für die Antwortknöpfe. Das sind Rätsel-
## Symbole, keine Figuren.

const STATE = preload("res://scripts/creative/escape/escape_state.gd")

static var _meshes: Dictionary = {}
static var _materials: Dictionary = {}


static func material(color: Color) -> StandardMaterial3D:
	var key := color.to_html()
	if _materials.has(key):
		return _materials[key]
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color.lightened(0.08)
	mat.metallic = 0.15
	mat.roughness = 0.22
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 0.55
	mat.rim_enabled = true
	mat.rim = 0.5
	# Die Prismen werden von Hand gebaut: beide Seiten zeichnen.
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_materials[key] = mat
	return mat


static func shape_mesh(shape: int) -> Mesh:
	if _meshes.has(shape):
		return _meshes[shape]
	var mesh: Mesh
	match shape:
		0:
			var disc := CylinderMesh.new()
			disc.top_radius = 0.5
			disc.bottom_radius = 0.5
			disc.height = 0.22
			disc.radial_segments = 40
			mesh = disc
		1:
			mesh = _prism(_polygon(3, 0.56, 0.56, -90.0))
		2:
			var box := BoxMesh.new()
			box.size = Vector3(0.84, 0.22, 0.84)
			mesh = box
		_:
			mesh = _prism(_polygon(10, 0.58, 0.25, -90.0))
	_meshes[shape] = mesh
	return mesh


## Ein Zeichen, das zur Kamera schaut (flach in der XY-Ebene, Dicke in Z).
static func token(shape: int, color: Color, size: float) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = shape_mesh(shape)
	node.material_override = material(color)
	node.scale = Vector3.ONE * size
	# Die Grundformen liegen in XZ; aufstellen, damit die Fläche nach vorne zeigt.
	node.rotation_degrees.x = 90
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


## Eine Rahmenzelle: 1 bis 3 gleiche Zeichen nebeneinander.
static func cell(data: Dictionary, size: float) -> Node3D:
	var root := Node3D.new()
	var count := int(data["count"])
	var color: Color = STATE.MATRIX_COLORS[int(data["color"])]["color"]
	var each := size if count == 1 else size * (0.62 if count == 2 else 0.46)
	var gap := each * 1.12
	for i in range(count):
		var item := token(int(data["shape"]), color, each)
		item.position.x = (float(i) - float(count - 1) * 0.5) * gap
		root.add_child(item)
	return root


static func _polygon(corners: int, outer: float, inner: float, start_deg: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	var star := corners > 5
	for i in range(corners):
		var angle := deg_to_rad(start_deg + 360.0 * float(i) / float(corners))
		var radius := outer if not star or i % 2 == 0 else inner
		points.append(Vector2(cos(angle), sin(angle)) * radius)
	return points


## Prisma aus einem Umriss in der XZ-Ebene, Höhe 0.22 (wie die anderen Formen).
static func _prism(outline: PackedVector2Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half := 0.11
	var n := outline.size()
	for side in [1.0, -1.0]:
		st.set_normal(Vector3(0, side, 0))
		for i in range(n):
			var a := outline[i]
			var b := outline[(i + 1) % n]
			var c := Vector3(0, side * half, 0)
			var pa := Vector3(a.x, side * half, a.y)
			var pb := Vector3(b.x, side * half, b.y)
			if side > 0:
				st.add_vertex(c)
				st.add_vertex(pb)
				st.add_vertex(pa)
			else:
				st.add_vertex(c)
				st.add_vertex(pa)
				st.add_vertex(pb)
	for i in range(n):
		var a := outline[i]
		var b := outline[(i + 1) % n]
		var normal := Vector3(b.y - a.y, 0, -(b.x - a.x)).normalized() * -1.0
		st.set_normal(normal)
		var top_a := Vector3(a.x, half, a.y)
		var top_b := Vector3(b.x, half, b.y)
		var bottom_a := Vector3(a.x, -half, a.y)
		var bottom_b := Vector3(b.x, -half, b.y)
		st.add_vertex(top_a)
		st.add_vertex(top_b)
		st.add_vertex(bottom_b)
		st.add_vertex(top_a)
		st.add_vertex(bottom_b)
		st.add_vertex(bottom_a)
	return st.commit()


## 2D-Zeichnung derselben Zeichen für Antwortknöpfe und Hinweise.
class Picture extends Control:
	var data: Dictionary = {}

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)

	func set_cell(value: Dictionary) -> void:
		data = value
		queue_redraw()

	func _draw() -> void:
		if data.is_empty():
			return
		var count := int(data["count"])
		var color: Color = STATE.MATRIX_COLORS[int(data["color"])]["color"]
		var each := minf(size.y * 0.74, size.x / (float(count) * 1.18))
		for i in range(count):
			var center := Vector2(
				size.x * 0.5 + (float(i) - float(count - 1) * 0.5) * each * 1.12, size.y * 0.5
			)
			_draw_shape(int(data["shape"]), center, each * 0.5, color)

	func _draw_shape(shape: int, center: Vector2, radius: float, color: Color) -> void:
		var outline := color.lightened(0.45)
		match shape:
			0:
				draw_circle(center, radius, color)
				draw_arc(center, radius, 0, TAU, 40, outline, 2.0, true)
			2:
				var rect := Rect2(center - Vector2.ONE * radius * 0.84, Vector2.ONE * radius * 1.68)
				draw_rect(rect, color)
				draw_rect(rect, outline, false, 2.0)
			_:
				var points := PackedVector2Array()
				var corners := 3 if shape == 1 else 10
				for i in range(corners):
					var angle := deg_to_rad(-90.0 + 360.0 * float(i) / float(corners))
					var r := radius if shape == 1 or i % 2 == 0 else radius * 0.45
					points.append(center + Vector2(cos(angle), sin(angle)) * r)
				draw_colored_polygon(points, color)
				points.append(points[0])
				draw_polyline(points, outline, 2.0, true)
