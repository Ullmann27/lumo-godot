extends RefCounted
## Original Label3D shaping and glyph-cache data, composited into a CPU image.
## Layout follows Godot4.6.3 scene/3d/label_3d.cpp. No contour triangulation,
## replacement font, missing-text fallback, or native-raster-equivalence claim.

const RASTER_SCALE := 2.0
const MAX_IMAGE_SIDE := 4096
var failures: Array[String] = []
var _ts: TextServer
var _atlases := {}
var _atlas_rows: Array[Dictionary] = []
var _source_font_rids: Array[RID] = []


func _fail(message: String) -> void:
	failures.append(message)


func make(label: Label3D, path: String) -> Dictionary:
	_ts = TextServerManager.get_primary_interface()
	if _ts == null:
		_fail("Actual TextServer interface unavailable: " + path)
		return {}
	if label.fixed_size or label.no_depth_test:
		_fail("Screen-size/depth-override text needs separate projection transfer: " + path)
		return {}
	if label.material_override != null or label.material_overlay != null:
		_fail("Label material override/overlay needs explicit transfer: " + path)
		return {}
	if label.structured_text_bidi_override == TextServer.STRUCTURED_TEXT_CUSTOM:
		_fail("Custom text-shaping callback is not transferred: " + path)
		return {}
	var font: Font = _original_font(label)
	if font == null:
		_fail("Actual Label3D font unavailable: " + path)
		return {}
	_source_font_rids = font.get_rids()
	if _source_font_rids.is_empty():
		_fail("Actual Label3D font has no valid resource handles: " + path)
		return {}
	var language := _language(label)
	var text: String = label.atr(label.text)
	if label.uppercase:
		text = _ts.string_to_upper(text, language)
	var main := _ts.create_shaped_text(label.text_direction)
	if not _ts.shaped_text_add_string(main, text, _source_font_rids, label.font_size, font.get_opentype_features(), language):
		_ts.free_rid(main)
		_fail("Actual font shaping failed: " + path)
		return {}
	_ts.shaped_text_set_bidi_override(main, _ts.parse_structured_text(
		label.structured_text_bidi_override, label.structured_text_bidi_override_options, text))
	var flags: int = TextServer.BREAK_MANDATORY | label.autowrap_trim_flags
	match label.autowrap_mode:
		TextServer.AUTOWRAP_WORD_SMART: flags |= TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
		TextServer.AUTOWRAP_WORD: flags |= TextServer.BREAK_WORD_BOUND
		TextServer.AUTOWRAP_ARBITRARY: flags |= TextServer.BREAK_GRAPHEME_BOUND
	var breaks := _ts.shaped_text_get_line_breaks(main, label.width, 0, flags)
	var lines: Array[RID] = []
	var max_width := 0.0
	for index in range(0, breaks.size(), 2):
		var line := _ts.shaped_text_substr(main, breaks[index], breaks[index + 1] - breaks[index])
		lines.append(line)
		max_width = maxf(max_width, _ts.shaped_text_get_width(line))
	if label.horizontal_alignment == HORIZONTAL_ALIGNMENT_FILL:
		var count := lines.size()
		var jf: int = label.justification_flags
		if not (count == 1 and jf & TextServer.JUSTIFICATION_DO_NOT_SKIP_SINGLE_LINE):
			if jf & TextServer.JUSTIFICATION_SKIP_LAST_LINE:
				count = lines.size() - 1
			if jf & TextServer.JUSTIFICATION_SKIP_LAST_LINE_WITH_VISIBLE_CHARS:
				for index in range(lines.size() - 1, -1, -1):
					if _ts.shaped_text_has_visible_chars(lines[index]):
						count = index
						break
		for index in range(count):
			_ts.shaped_text_fit_to_width(lines[index], label.width if label.width > 0 else max_width, jf)
	var height := 0.0
	for line in lines:
		height += _ts.shaped_text_get_size(line).y + label.line_spacing
	var y := label.offset.y
	if label.vertical_alignment == VERTICAL_ALIGNMENT_CENTER:
		y += (height - label.line_spacing) * 0.5
	elif label.vertical_alignment == VERTICAL_ALIGNMENT_BOTTOM:
		y += height - label.line_spacing
	var draws: Array[Dictionary] = []
	for line in lines:
		var width := _ts.shaped_text_get_width(line)
		var x := label.offset.x
		if label.horizontal_alignment in [HORIZONTAL_ALIGNMENT_CENTER, HORIZONTAL_ALIGNMENT_FILL]:
			x -= width * 0.5
		elif label.horizontal_alignment == HORIZONTAL_ALIGNMENT_RIGHT:
			x -= width
		y -= _ts.shaped_text_get_ascent(line)
		var glyphs := _ts.shaped_text_get_glyphs(line)
		if label.outline_size > 0 and label.outline_modulate.a != 0.0:
			_append_glyphs(draws, glyphs, Vector2(x, y), label.outline_size,
				label.outline_modulate, label.outline_render_priority, path)
		_append_glyphs(draws, glyphs, Vector2(x, y), 0, label.modulate, label.render_priority, path)
		y -= _ts.shaped_text_get_descent(line) + label.line_spacing
	for line in lines:
		_ts.free_rid(line)
	_ts.free_rid(main)
	if not failures.is_empty():
		return {}
	if draws.is_empty():
		if not text.strip_edges().is_empty():
			_fail("Nonempty label produced no visible glyphs: " + path)
		return {}
	# Composite outline and fill in the original priorities into one plane;
	# this preserves the glyphs without coplanar Cycles z-fighting.
	draws.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a.priority < b.priority or (a.priority == b.priority and a.order < b.order))
	var bounds: Rect2 = draws[0].rect
	for row in draws:
		bounds = bounds.merge(row.rect)
	var top_left := Vector2(floorf(bounds.position.x * RASTER_SCALE) / RASTER_SCALE,
		floorf(bounds.position.y * RASTER_SCALE) / RASTER_SCALE)
	var end := Vector2(ceilf(bounds.end.x * RASTER_SCALE) / RASTER_SCALE,
		ceilf(bounds.end.y * RASTER_SCALE) / RASTER_SCALE)
	var size := Vector2i(roundi((end.x - top_left.x) * RASTER_SCALE), roundi((end.y - top_left.y) * RASTER_SCALE))
	if size.x < 1 or size.y < 1 or size.x > MAX_IMAGE_SIDE or size.y > MAX_IMAGE_SIDE:
		_fail("Label raster exceeds explicit bounded dimensions: " + path)
		return {}
	# Original Label3D uses source-color texture/vertex inputs. Composite in
	# linear color for the Cycles transfer, then encode the exported sRGB image.
	var image := Image.create(size.x, size.y, false, Image.FORMAT_RGBAF)
	image.fill(Color.TRANSPARENT)
	for row in draws:
		var glyph: Image = _glyph_image(row, path)
		if glyph == null:
			return {}
		var rectangle: Rect2 = row.rect
		var first := Vector2i(roundi((rectangle.position.x - top_left.x) * RASTER_SCALE),
			roundi((rectangle.position.y - top_left.y) * RASTER_SCALE))
		var last := Vector2i(roundi((rectangle.end.x - top_left.x) * RASTER_SCALE),
			roundi((rectangle.end.y - top_left.y) * RASTER_SCALE))
		if last.x <= first.x or last.y <= first.y:
			_fail("Nonempty glyph collapsed during raster transfer: " + path)
			return {}
		glyph.resize(last.x - first.x, last.y - first.y, Image.INTERPOLATE_BILINEAR)
		image.blend_rect(glyph, Rect2i(Vector2i.ZERO, glyph.get_size()), first)
	for row_index in range(image.get_height()):
		for column in range(image.get_width()):
			image.set_pixel(column, row_index, image.get_pixel(column, row_index).linear_to_srgb())
	image.convert(Image.FORMAT_RGBA8)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	var left := top_left.x * label.pixel_size
	var right := end.x * label.pixel_size
	var top := -top_left.y * label.pixel_size
	var bottom := -end.y * label.pixel_size
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(left, top, 0), Vector3(right, top, 0), Vector3(right, bottom, 0), Vector3(left, bottom, 0)])
	arrays[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector3.BACK])
	arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
	var material := StandardMaterial3D.new()
	material.albedo_texture = ImageTexture.create_from_image(image)
	material.albedo_color = Color.WHITE
	material.roughness = 1.0
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED if label.double_sided else BaseMaterial3D.CULL_BACK
	material.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL if label.shaded else BaseMaterial3D.SHADING_MODE_UNSHADED
	material.texture_filter = label.texture_filter
	if label.alpha_cut == Label3D.ALPHA_CUT_DISCARD:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		material.alpha_scissor_threshold = label.alpha_scissor_threshold
	elif label.alpha_cut not in [Label3D.ALPHA_CUT_DISABLED, Label3D.ALPHA_CUT_OPAQUE_PREPASS]:
		_fail("Label alpha-hash coverage requires explicit transfer: " + path)
		return {}
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, material)
	return {"mesh": mesh, "row": {"path": path, "text": text, "source_text": label.text,
		"font": font.resource_path, "font_size": label.font_size, "pixel_size": label.pixel_size,
		"transfer": "actual_TextServer_shaping_and_glyph_cache", "glyph_draws": draws.size(),
		"source_outline_pixels": label.outline_size, "outline_raster_transferred": true,
		"image_sha256": _hash(image.get_data()), "image_width": size.x, "image_height": size.y,
		"raster_scale": RASTER_SCALE, "atlas_sources": _atlas_rows,
		"resolved_language": language, "explicit_font_resource_count": _source_font_rids.size(),
		"color_compositing": "linear_sRGB_then_sRGB_image",
		"msdf_sampling": "native_distance_equation_at_one_atlas_texel_then_bilinear_resample",
		"native_raster_equivalent": false}}


func _original_font(label: Label3D) -> Font:
	if label.font != null:
		return label.font
	# Match Label3D::_get_font_or_default and the default ThemeContext: the
	# project's theme first, then the actual engine theme, each native type.
	var themes: Array[Theme] = [ThemeDB.get_project_theme(), ThemeDB.get_default_theme()]
	for theme in themes:
		if theme == null:
			continue
		var type_name := StringName(label.get_class())
		while not type_name.is_empty():
			if theme.has_font("font", type_name):
				return theme.get_font("font", type_name)
			type_name = ClassDB.get_parent_class(type_name)
	var fallback := ThemeDB.get_default_theme()
	return fallback.get_font("font", "") if fallback != null else null


func _language(label: Label3D) -> String:
	if not label.language.is_empty():
		return label.language
	# Match Object::_get_locale(), including an existing domain override.
	var domain_name := label.get_translation_domain()
	if TranslationServer.has_domain(domain_name):
		var domain := TranslationServer.get_or_add_domain(domain_name)
		if domain != null:
			var locale_override := domain.get_locale_override()
			if not locale_override.is_empty():
				return locale_override
	return TranslationServer.get_locale()


func _append_glyphs(draws: Array[Dictionary], glyphs: Array[Dictionary], offset: Vector2,
	outline: int, color: Color, priority: int, path: String) -> void:
	for glyph in glyphs:
		var font: RID = glyph.font_rid
		var advance := float(glyph.advance)
		var repeat_count := int(glyph.repeat)
		if int(glyph.index) == 0:
			offset.x += advance * repeat_count
			continue
		if not font.is_valid():
			_fail("Missing original glyph/font (no replacement box): " + path)
			return
		if not _source_font_rids.has(font):
			_fail("System fallback glyph is outside the original font resources: " + path)
			return
		var size := Vector2i(int(glyph.font_size), outline)
		_ts.font_render_glyph(font, size, int(glyph.index))
		var uv := _ts.font_get_glyph_uv_rect(font, size, int(glyph.index))
		if uv.size.x <= 2 or uv.size.y <= 2:
			offset.x += advance * repeat_count
			continue
		var index := _ts.font_get_glyph_texture_idx(font, size, int(glyph.index))
		if index < 0:
			_fail("Original glyph raster unavailable: " + path)
			return
		var glyph_offset: Vector2 = _ts.font_get_glyph_offset(font, size, int(glyph.index)) + glyph.offset
		var glyph_size := _ts.font_get_glyph_size(font, size, int(glyph.index))
		for repetition in range(repeat_count):
			draws.append({"font": font, "size": size, "texture_index": index, "uv": uv,
				"rect": Rect2(Vector2(offset.x + glyph_offset.x, -offset.y + glyph_offset.y), glyph_size),
				"color": color, "priority": priority, "order": draws.size(),
				"msdf": _ts.font_is_multichannel_signed_distance_field(font),
				"range": _ts.font_get_msdf_pixel_range(font), "outline": outline})
			offset.x += advance


func _glyph_image(row: Dictionary, path: String) -> Image:
	var cache_size: Vector2i = row["size"]
	var key := str(row.font) + ":" + str(cache_size) + ":" + str(row.texture_index)
	if not _atlases.has(key):
		var atlas := _ts.font_get_texture_image(row.font, cache_size, row.texture_index)
		if atlas == null or atlas.is_empty() or atlas.is_compressed():
			_fail("CPU original font atlas unavailable: " + path)
			return null
		_atlases[key] = atlas
		_atlas_rows.append({"sha256": _hash(atlas.get_data()), "width": atlas.get_width(),
			"height": atlas.get_height(), "format": atlas.get_format(), "size": [cache_size.x, cache_size.y],
			"texture_index": row.texture_index, "msdf": row.msdf, "msdf_range": row.range})
	var atlas: Image = _atlases[key]
	var uv: Rect2 = row.uv
	if uv.position != uv.position.round() or uv.size != uv.size.round():
		_fail("Fractional font-cache rectangle requires explicit sampling: " + path)
		return null
	var rectangle := Rect2i(uv)
	if not Rect2i(Vector2i.ZERO, atlas.get_size()).encloses(rectangle):
		_fail("Glyph cache rectangle outside original atlas: " + path)
		return null
	var glyph := atlas.get_region(rectangle)
	glyph.convert(Image.FORMAT_RGBAF)
	var source_color: Color = row.color
	var color := source_color.srgb_to_linear()
	if row.msdf and float(row.range) < 2.0:
		_fail("MSDF range is too small for the original outline equation: " + path)
		return null
	for y in range(glyph.get_height()):
		for x in range(glyph.get_width()):
			var pixel := glyph.get_pixel(x, y)
			if row.msdf:
				var distance := maxf(minf(pixel.r, pixel.g), minf(maxf(pixel.r, pixel.g), pixel.b))
				var pixel_range := maxf(float(row.range), 1.0)
				var alpha: float
				if int(row.outline) > 0:
					var expansion := clampf(float(row.outline), 0.0, pixel_range * 0.5 - 1.0) / pixel_range
					alpha = clampf((minf(distance, pixel.a) - 0.5 + expansion) * pixel_range, 0.0, 1.0)
				else:
					alpha = clampf((distance - 0.5) * pixel_range + 0.5, 0.0, 1.0)
				pixel = Color(1, 1, 1, alpha)
			# The shader reverses texture sRGB conversion before the MSDF median;
			# cache pixels above are already raw. Color glyphs use sRGB texture data.
			else:
				pixel = pixel.srgb_to_linear()
			glyph.set_pixel(x, y, pixel * color)
	return glyph


func _hash(bytes: PackedByteArray) -> String:
	var context := HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	if not bytes.is_empty():
		context.update(bytes)
	return context.finish().hex_encode()
