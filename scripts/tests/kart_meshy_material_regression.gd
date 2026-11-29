extends SceneTree

const ADAPTER = preload("res://scripts/games/kart_meshy_material.gd")
var checks := 0
var failures: Array[String] = []
var source_assets := 0


func _initialize() -> void:
	var texture := _texture()
	var source := StandardMaterial3D.new()
	source.albedo_texture = texture
	source.albedo_color = Color(0.7, 0.8, 0.9, 1.0)
	source.cull_mode = BaseMaterial3D.CULL_DISABLED
	source.roughness = 0.8
	source.metallic = 0.07
	source.metallic_specular = 0.42
	source.uv1_scale = Vector3(2.0, 3.0, 1.0)
	source.uv1_offset = Vector3(0.2, 0.3, 0.0)
	# Comet, light Glider, dark Phantom and the named Iva Aurora exercise the
	# actual palette values; all factory choices retain the original albedo.
	for factory in [Color("2557d6"), Color("dff0ff"), Color("1b1233"), Color("a0a6e9")]:
		var stock := ADAPTER.create(source, factory, factory) as ShaderMaterial
		_check(stock != null, "factory material adapter")
		if stock == null:
			continue
		_check(stock.get_shader_parameter("repaint_enabled") == false, "factory albedo is not recoloured")
		_check(stock.get_shader_parameter("original_albedo") == texture, "original texture retained")
		_check(stock.get_shader_parameter("original_albedo_factor") == source.albedo_color, "albedo factor retained")
		_check(stock.get_shader_parameter("factory_roughness") == source.roughness, "roughness retained outside paint")
		_check(stock.get_shader_parameter("factory_metallic") == source.metallic, "metallic retained outside paint")
		_check(stock.get_shader_parameter("factory_specular") == source.metallic_specular, "specular retained")
		_check(stock.get_shader_parameter("source_uv_scale") == source.uv1_scale, "texture scale retained")
		_check(stock.get_shader_parameter("source_uv_offset") == source.uv1_offset, "texture offset retained")
		var custom := ADAPTER.create(source, factory, Color("b3202a")) as ShaderMaterial
		_check(custom != null and custom != stock, "instance material is independent")
		_check(custom.get_shader_parameter("repaint_enabled") == true, "custom repaint retained")
		_check(custom.get_shader_parameter("selected_paint") == Color("b3202a"), "selected colour forwarded")
	_check(source.albedo_texture == texture and source.albedo_color == Color(0.7, 0.8, 0.9, 1.0), "shared import never mutated")
	_check(is_equal_approx(source.roughness, 0.8) and is_equal_approx(source.metallic, 0.07), "shared PBR values never mutated")
	_check(ADAPTER.create(null, Color.WHITE, Color.RED) == null, "null import remains null")
	for feature in ["normal_enabled", "ao_enabled", "emission_enabled", "detail_enabled", "clearcoat_enabled", "heightmap_enabled", "rim_enabled", "refraction_enabled", "subsurf_scatter_enabled", "anisotropy_enabled", "vertex_color_use_as_albedo", "uv1_triplanar"]:
		var rich := source.duplicate() as StandardMaterial3D
		rich.set(feature, true)
		_check(ADAPTER.create(rich, Color.BLUE, Color.RED) == rich, "preserve authored " + feature)
	for channel in ["metallic_texture", "roughness_texture"]:
		var rich := source.duplicate() as StandardMaterial3D
		rich.set(channel, texture)
		_check(ADAPTER.create(rich, Color.BLUE, Color.RED) == rich, "preserve authored " + channel)
	var glass := source.duplicate() as StandardMaterial3D
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_check(ADAPTER.create(glass, Color.BLUE, Color.RED) == glass, "transparent glass preserved")
	var alpha := source.duplicate() as StandardMaterial3D
	alpha.albedo_color.a = 0.5
	_check(ADAPTER.create(alpha, Color.BLUE, Color.RED) == alpha, "albedo alpha preserved")
	var culled := source.duplicate() as StandardMaterial3D
	culled.cull_mode = BaseMaterial3D.CULL_BACK
	_check(ADAPTER.create(culled, Color.BLUE, Color.RED) == culled, "authored culling preserved")
	var plain := StandardMaterial3D.new()
	_check(ADAPTER.create(plain, Color.BLUE, Color.RED) == plain, "untextured material preserved")
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--asset-dir="):
			_check_actual_sources(argument.trim_prefix("--asset-dir="))
	print("[MeshyMaterial] checks=%d failures=%d source_assets=%d engine=%s" % [checks, failures.size(), source_assets, Engine.get_version_info().string])
	for failure in failures:
		push_error(failure)
	quit(0 if failures.is_empty() else 1)


func _texture() -> ImageTexture:
	var image := Image.create(2, 2, false, Image.FORMAT_RGBA8)
	image.fill(Color.WHITE)
	return ImageTexture.create_from_image(image)


func _check(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures.append(description)


func _check_actual_sources(directory: String) -> void:
	for entry in [["comet", Color("2557d6")], ["glider", Color("dff0ff")], ["phantom", Color("1b1233")]]:
		var id: String = entry[0]
		var document := GLTFDocument.new()
		var state := GLTFState.new()
		var error := document.append_from_file(directory.path_join(id + ".glb"), state)
		_check(error == OK, id + " real source decodes")
		if error != OK:
			continue
		var asset := document.generate_scene(state) as Node3D
		_check(asset != null, id + " real source instantiates")
		if asset == null:
			continue
		var meshes: Array[Node] = asset.find_children("*", "MeshInstance3D", true, false)
		if asset is MeshInstance3D:
			meshes.append(asset)
		_check(meshes.size() == 1, id + " inspected single-mesh contract")
		if meshes.size() == 1:
			var mesh := meshes[0] as MeshInstance3D
			var original := mesh.mesh.surface_get_material(0) as StandardMaterial3D
			var finish := ADAPTER.create(original, entry[1], entry[1]) as ShaderMaterial
			_check(finish != null, id + " actual imported material supported")
			if finish != null:
				_check(finish.get_shader_parameter("original_albedo") == original.albedo_texture, id + " exact source texture retained")
				_check(finish.get_shader_parameter("repaint_enabled") == false, id + " stock colour unchanged")
				_check(is_equal_approx(original.roughness, 1.0) and is_zero_approx(original.metallic), id + " actual source untouched")
				source_assets += 1
		asset.free()
