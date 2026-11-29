extends Node3D
## Standalone asset studio. This pilot is not registered as a production race kart.
@export var auto_rotate: bool = true
var holder: Node3D
var camera: Camera3D
var detail_label: Label
var selected_lod: int = 0
var _dragging: bool = false

func _ready() -> void:
	_build_stage()
	set_lod(0)

func set_lod(level: int) -> void:
	selected_lod = clampi(level, 0, 2)
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	var path: String = "res://assets/kart/prototypes/sternenretter/sternenretter_lod%d.glb" % selected_lod
	if document.append_from_file(path, state) != OK:
		push_error("Cannot load pilot source: " + path)
		return
	var model: Node3D = document.generate_scene(state)
	if model == null:
		push_error("Pilot scene generation failed")
		return
	for child: Node in holder.get_children():
		holder.remove_child(child)
		child.queue_free()
	holder.add_child(model)
	detail_label.text = "Modell-Pilot · Detailstufe %d · Ziehen zum Drehen" % selected_lod

func _process(delta: float) -> void:
	if auto_rotate and not _dragging and is_instance_valid(holder):
		holder.quaternion = Quaternion(Vector3.UP, delta * 0.18) * holder.quaternion

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_dragging = event.pressed
	elif event is InputEventScreenTouch:
		_dragging = event.pressed
	elif event is InputEventMouseMotion and _dragging:
		_rotate_preview(event.relative.x)
	elif event is InputEventScreenDrag:
		_rotate_preview(event.relative.x)

func _rotate_preview(distance: float) -> void:
	auto_rotate = false
	holder.quaternion = Quaternion(Vector3.UP, distance * 0.006) * holder.quaternion

func _build_stage() -> void:
	holder = Node3D.new()
	holder.name = "KartHolder"
	add_child(holder)
	var world := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("07192f")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("a5c2dd")
	environment.ambient_light_energy = 0.52
	world.environment = environment
	add_child(world)
	var floor_mesh := MeshInstance3D.new()
	var platform := CylinderMesh.new()
	platform.top_radius = 1.8
	platform.bottom_radius = 1.9
	platform.height = 0.14
	platform.radial_segments = 64
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("193047")
	mat.metallic = 0.22
	mat.roughness = 0.42
	platform.material = mat
	floor_mesh.mesh = platform
	floor_mesh.position.y = -0.07
	add_child(floor_mesh)
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 1.78
	torus.outer_radius = 1.82
	torus.rings = 64
	torus.ring_segments = 8
	var light_mat := StandardMaterial3D.new()
	light_mat.albedo_color = Color("2dc5e1")
	light_mat.emission_enabled = true
	light_mat.emission = Color("147f9a")
	torus.material = light_mat
	ring.mesh = torus
	ring.position.y = -0.02
	add_child(ring)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-45, -35, 0)
	key.light_color = Color("ffe6cf")
	key.light_energy = 1.2
	key.shadow_enabled = true
	add_child(key)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-20, 145, 0)
	fill.light_color = Color("99c4ff")
	fill.light_energy = 0.5
	add_child(fill)
	camera = Camera3D.new()
	camera.position = Vector3(3.8, 2.8, 5.1)
	camera.fov = 42
	add_child(camera)
	camera.look_at(Vector3(0.0, 0.77, 0.0))
	camera.make_current()
	var layer := CanvasLayer.new()
	add_child(layer)
	var panel := VBoxContainer.new()
	panel.position = Vector2(28, 22)
	panel.add_theme_constant_override("separation", 10)
	layer.add_child(panel)
	var title := Label.new()
	title.text = "STERNENRETTER"
	title.add_theme_font_size_override("font_size", 34)
	panel.add_child(title)
	detail_label = Label.new()
	detail_label.add_theme_font_size_override("font_size", 19)
	panel.add_child(detail_label)
	var choices := HBoxContainer.new()
	choices.add_theme_constant_override("separation", 12)
	panel.add_child(choices)
	var labels: Array[String] = ["Nahansicht", "Mittlere Distanz", "Ferne Ansicht"]
	for level: int in range(3):
		var button := Button.new()
		button.text = labels[level]
		button.custom_minimum_size = Vector2(142, 52)
		button.pressed.connect(set_lod.bind(level))
		choices.add_child(button)

