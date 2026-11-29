extends RefCounted
## Reuses the authored Sonnenhafen kit and its original atlas in the kart world.
## A completed house is one indexed surface, not one draw call per window.
## Imported UVs, normals, tile coordinates and relative vertex colours survive
## assembly. Godot generates geometric LODs for the combined silhouette once.
const SHADER = preload("res://assets/creative/village3d/shaders/village_building.gdshader")
const ALBEDO = preload("res://assets/creative/village3d/textures/village_atlas_albedo.png")
const NORMAL = preload("res://assets/creative/village3d/textures/village_atlas_normal.png")
const MODULES: Dictionary = {
	"wall_planks": preload("res://assets/creative/lumo_world/sonnenhafen/kit/wall_planks.glb"),
	"roof_bay_slate": preload("res://assets/creative/lumo_world/sonnenhafen/kit/roof_bay_slate.glb"),
	"wall_plaster": preload("res://assets/creative/lumo_world/sonnenhafen/kit/wall_plaster.glb"),
	"window_sash": preload("res://assets/creative/lumo_world/sonnenhafen/kit/window_sash.glb"),
	"shutters": preload("res://assets/creative/lumo_world/sonnenhafen/kit/shutters.glb"),
	"door_house": preload("res://assets/creative/lumo_world/sonnenhafen/kit/door_house.glb"),
	"balcony": preload("res://assets/creative/lumo_world/sonnenhafen/kit/balcony.glb"),
	"flower_box": preload("res://assets/creative/lumo_world/sonnenhafen/kit/flower_box.glb"),
	"cornice": preload("res://assets/creative/lumo_world/sonnenhafen/kit/cornice.glb"),
	"plinth": preload("res://assets/creative/lumo_world/sonnenhafen/kit/plinth.glb"),
	"corner": preload("res://assets/creative/lumo_world/sonnenhafen/kit/corner.glb"),
	"roof_bay": preload("res://assets/creative/lumo_world/sonnenhafen/kit/roof_bay.glb"),
	"roof_end": preload("res://assets/creative/lumo_world/sonnenhafen/kit/roof_end.glb"),
	"roof_end_trim": preload("res://assets/creative/lumo_world/sonnenhafen/kit/roof_end_trim.glb"),
	"chimney": preload("res://assets/creative/lumo_world/sonnenhafen/kit/chimney.glb"),
	"lighthouse": preload("res://assets/creative/lumo_world/sonnenhafen/kit/lighthouse.glb")
}
const PREFIX: String = "reference_architecture_"
const SOURCE: String = "assets/creative/lumo_world/sonnenhafen/kit"
const BAY: float = 3.2
const STOREY: float = 4.0
const HALF_WIDTH: float = 6.4
const HALF_DEPTH: float = 4.8
const PLASTER_MEAN := Vector3(0.8104, 0.7377, 0.59075)
const TILE_MEAN := Vector3(0.39586, 0.10768, 0.04026)
const PLANK_MEAN := Vector3(0.41933, 0.19519, 0.06745)
const SLATE_MEAN := Vector3(0.09633, 0.13743, 0.20116)
static var _parts: Dictionary = {}
static var _meshes: Dictionary = {}


static func material(low_detail: bool) -> ShaderMaterial:
	var result := ShaderMaterial.new()
	result.shader = SHADER
	result.set_shader_parameter("atlas_albedo", ALBEDO)
	result.set_shader_parameter("atlas_normal", NORMAL)
	result.set_shader_parameter("normal_strength", 0.0 if low_detail else 0.65)
	result.set_shader_parameter("night", 0.0)
	result.set_shader_parameter("wind_strength", 0.25)
	return result


static func villa(world, at: Vector3, basis: Basis, variant: int) -> void:
	var key: String = PREFIX + "villa_%d" % posmod(variant, 3)
	world.meshes[key] = villa_mesh(posmod(variant, 3))
	world._prop(key, at, Vector3.ONE, Color.WHITE, basis)


static func lighthouse(world, at: Vector3, basis: Basis = Basis.IDENTITY) -> void:
	var key: String = PREFIX + "lighthouse"
	if not _meshes.has(key):
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		_append(tool, "lighthouse", Transform3D.IDENTITY)
		_meshes[key] = _finish_mesh(tool, key)
	world.meshes[key] = _meshes[key]
	world._prop(key, at, Vector3.ONE * 1.25, Color.WHITE, basis)


static func finish(world) -> void:
	var atlas: ShaderMaterial = material(bool(world.low_detail))
	var batches: int = 0
	var instances: int = 0
	for child: Node in world.get_children():
		if child is MultiMeshInstance3D and str(child.name).begins_with("Decor_" + PREFIX):
			child.material_override = atlas
			batches += 1
			instances += child.multimesh.instance_count
	world.set_meta("reference_authored_architecture", {
		"source": SOURCE, "source_atlas": ALBEDO.resource_path,
		"batch_count": batches, "instances": instances,
		"one_surface_per_assembled_building": true, "generated_lods": true,
		"reuses_existing_project_assets": true, "visual_acceptance": false})


static func villa_mesh(variant: int) -> ArrayMesh:
	var key: String = PREFIX + "villa_%d" % posmod(variant, 3)
	if _meshes.has(key):
		return _meshes[key]
	var plaster: Color = [Color("dbcbb1"), Color("d7ccba"), Color("dfbda0")][posmod(variant, 3)]
	var roof: Color = [Color("ad593e"), Color("b35f43"), Color("97523d")][posmod(variant, 3)]
	var shutter: Color = [Color("307989"), Color("4b8479"), Color("407a99")][posmod(variant, 3)]
	var wall_factor: Color = _factor(plaster, PLASTER_MEAN)
	var roof_factor: Color = _factor(roof, TILE_MEAN)
	var shutter_factor: Color = _factor(shutter, PLANK_MEAN)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for face in range(4):
		var turn := Basis(Vector3.UP, float(face) * PI * 0.5)
		var bays: int = 4 if face % 2 == 0 else 3
		var depth: float = HALF_DEPTH if face % 2 == 0 else HALF_WIDTH
		for bay in range(bays):
			var x: float = (float(bay) - float(bays - 1) * 0.5) * BAY
			for floor_index in range(2):
				var local := Vector3(x, float(floor_index) * STOREY, depth)
				var transform := Transform3D(turn, turn * local)
				_append(tool, "wall_plaster", transform, wall_factor)
				var is_door: bool = face == 0 and floor_index == 0 and bay == 1
				_append(tool, "door_house" if is_door else "window_sash", transform)
				if face == 0 and not is_door:
					_append(tool, "shutters", transform, shutter_factor)
				if floor_index == 0:
					_append(tool, "plinth", transform)
				var band := transform
				band.origin += Vector3.UP * STOREY
				_append(tool, "cornice", band)
				if face == 0 and floor_index == 1 and bay in [1, 2]:
					var balcony := transform
					balcony.origin += Vector3.UP * 0.92
					_append(tool, "balcony", balcony)
				elif face == 0 and floor_index == 0 and bay in [0, 3]:
					_append(tool, "flower_box", transform)
	for x: float in [-HALF_WIDTH, HALF_WIDTH]:
		for z: float in [-HALF_DEPTH, HALF_DEPTH]:
			for floor_index in range(2):
				_append(tool, "corner", Transform3D(Basis.IDENTITY,
					Vector3(x, float(floor_index) * STOREY, z)))
	for bay in range(4):
		var x: float = (float(bay) - 1.5) * BAY
		_append(tool, "roof_bay", Transform3D(Basis.IDENTITY, Vector3(x, 8.0, 0.0)), roof_factor)
	for side: float in [-1.0, 1.0]:
		var end_basis := Basis(Vector3.UP, 0.0 if side > 0.0 else PI)
		var end_transform := Transform3D(end_basis, Vector3(side * HALF_WIDTH, 8.0, 0.0))
		_append(tool, "roof_end", end_transform, wall_factor)
		_append(tool, "roof_end_trim", end_transform)
	_append(tool, "chimney", Transform3D(Basis.IDENTITY, Vector3(-3.5, 11.0, -1.0)))
	_meshes[key] = _finish_mesh(tool, key)
	return _meshes[key]


static func mountain_hut(world, at: Vector3, basis: Basis, variant: int) -> void:
	var key: String = PREFIX + "mountain_hut_%d" % posmod(variant, 3)
	world.meshes[key] = mountain_hut_mesh(posmod(variant, 3))
	world._prop(key, at, Vector3.ONE, Color.WHITE, basis)


static func mountain_hut_mesh(variant: int) -> ArrayMesh:
	var key: String = PREFIX + "mountain_hut_%d" % posmod(variant, 3)
	if _meshes.has(key):
		return _meshes[key]
	var timber: Color = [Color("a47a52"), Color("92734f"), Color("ab825b")][posmod(variant, 3)]
	var roof: Color = [Color("536876"), Color("5a6c78"), Color("4c6470")][posmod(variant, 3)]
	var boards: Color = _factor(timber, PLANK_MEAN)
	var slate: Color = _factor(roof, SLATE_MEAN)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for face in range(4):
		var turn := Basis(Vector3.UP, float(face) * PI * 0.5)
		for bay in range(3):
			var x: float = (float(bay) - 1.0) * BAY
			var transform := Transform3D(turn, turn * Vector3(x, 0.0, HALF_DEPTH))
			_append(tool, "wall_planks", transform, boards)
			_append(tool, "door_house" if face == 0 and bay == 1 else "window_sash", transform)
			_append(tool, "plinth", transform)
			if face == 0 and bay != 1:
				_append(tool, "flower_box", transform)
				_append(tool, "shutters", transform, _factor(Color("52747b"), PLANK_MEAN))
			var band := transform
			band.origin += Vector3.UP * STOREY
			_append(tool, "cornice", band)
	for bay in range(3):
		_append(tool, "roof_bay_slate", Transform3D(Basis.IDENTITY,
			Vector3((float(bay) - 1.0) * BAY, STOREY, 0.0)), slate)
	for side: float in [-1.0, 1.0]:
		var turn := Basis(Vector3.UP, 0.0 if side > 0.0 else PI)
		var transform := Transform3D(turn, Vector3(side * HALF_DEPTH, STOREY, 0.0))
		_append(tool, "roof_end", transform, _factor(timber, PLASTER_MEAN))
		_append(tool, "roof_end_trim", transform)
	for x: float in [-HALF_DEPTH, HALF_DEPTH]:
		for z: float in [-HALF_DEPTH, HALF_DEPTH]:
			_append(tool, "corner", Transform3D(Basis.IDENTITY, Vector3(x, 0.0, z)))
	_append(tool, "chimney", Transform3D(Basis.IDENTITY, Vector3(-2.5, 7.0, -1.0)))
	_meshes[key] = _finish_mesh(tool, key)
	return _meshes[key]


static func _factor(color: Color, mean: Vector3) -> Color:
	# The kit shader consumes linear relative tile factors, not sRGB colours.
	# Tintable GLBs carry neutral COLOR=(1,1,1), while other kit colours already
	# contain this authored ratio and must not be converted a second time.
	var linear: Color = color.srgb_to_linear()
	return Color(linear.r / (2.0 * mean.x), linear.g / (2.0 * mean.y),
		linear.b / (2.0 * mean.z), 1.0)


static func _module(name: String) -> Array:
	if not _parts.has(name):
		var packed: PackedScene = MODULES[name]
		var root: Node = packed.instantiate()
		var pieces: Array = []
		_collect(root, Transform3D.IDENTITY, pieces)
		root.free()
		_parts[name] = pieces
	return _parts[name]


static func _collect(node: Node, parent_transform: Transform3D, pieces: Array) -> void:
	var transform: Transform3D = parent_transform
	if node is Node3D:
		transform = parent_transform * node.transform
	if node is MeshInstance3D and node.mesh != null:
		pieces.append({"mesh": node.mesh, "transform": transform})
	for child: Node in node.get_children():
		_collect(child, transform, pieces)


static func _append(tool: SurfaceTool, name: String, placement: Transform3D,
		factor: Color = Color.WHITE) -> void:
	for part: Dictionary in _module(name):
		var source: Mesh = part.mesh
		for surface in range(source.get_surface_count()):
			if factor == Color.WHITE:
				tool.append_from(source, surface, placement * (part.transform as Transform3D))
			else:
				var arrays: Array = source.surface_get_arrays(surface).duplicate(true)
				var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
				for index in range(colors.size()):
					colors[index] *= factor
				arrays[Mesh.ARRAY_COLOR] = colors
				var tinted := ArrayMesh.new()
				tinted.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
				tool.append_from(tinted, 0, placement * (part.transform as Transform3D))


static func _finish_mesh(tool: SurfaceTool, label: String) -> ArrayMesh:
	tool.index()
	var importer := ImporterMesh.new()
	importer.add_surface(Mesh.PRIMITIVE_TRIANGLES, tool.commit_to_arrays())
	importer.generate_lods(60.0, 25.0, [])
	var mesh: ArrayMesh = importer.get_mesh()
	mesh.resource_name = label
	mesh.set_meta("source_kit", SOURCE)
	mesh.set_meta("lod_count", importer.get_surface_lod_count(0))
	return mesh
