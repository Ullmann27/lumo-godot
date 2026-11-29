extends RefCounted
## Conservative finish for the existing opaque, albedo-only Meshy shells.
## Rich authored PBR materials remain intact until the paint pipeline has an
## explicit material mask. This adapter never edits the shared imported material.

const PAINT_SHADER = preload("res://assets/shaders/kart_meshy_paint.gdshader")


static func create(
	original: StandardMaterial3D, factory: Color, selected: Color
) -> Material:
	if original == null or not _supports_finish(original):
		return original
	var result := ShaderMaterial.new()
	result.shader = PAINT_SHADER
	result.set_shader_parameter("original_albedo", original.albedo_texture)
	result.set_shader_parameter("original_albedo_factor", original.albedo_color)
	result.set_shader_parameter("source_uv_scale", original.uv1_scale)
	result.set_shader_parameter("source_uv_offset", original.uv1_offset)
	result.set_shader_parameter("factory_paint", factory)
	result.set_shader_parameter("selected_paint", selected)
	result.set_shader_parameter("repaint_enabled", not selected.is_equal_approx(factory))
	result.set_shader_parameter("factory_roughness", original.roughness)
	result.set_shader_parameter("factory_metallic", original.metallic)
	result.set_shader_parameter("factory_specular", original.metallic_specular)
	return result


static func _supports_finish(original: StandardMaterial3D) -> bool:
	return (
		original.albedo_texture != null
		and original.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED
		and original.albedo_color.a >= 1.0
		and original.shading_mode == BaseMaterial3D.SHADING_MODE_PER_PIXEL
		and original.cull_mode == BaseMaterial3D.CULL_DISABLED
		and not original.vertex_color_use_as_albedo
		and not original.uv1_triplanar
		and not original.normal_enabled
		and not original.ao_enabled
		and not original.emission_enabled
		and not original.detail_enabled
		and not original.clearcoat_enabled
		and not original.heightmap_enabled
		and not original.rim_enabled
		and not original.refraction_enabled
		and not original.subsurf_scatter_enabled
		and not original.anisotropy_enabled
		and original.metallic_texture == null
		and original.roughness_texture == null
	)
