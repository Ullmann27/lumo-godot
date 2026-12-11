extends RefCounted
## Shared controls for the offline space lessons.

const INK := Color("#edf6ff")
const MUTED := Color("#a9bedb")
const CYAN := Color("#75e8fa")
const GOLD := Color("#ffcf83")
const BACKGROUND := Color("#080f22")

static func surface(color: Color, edge: Color, radius: int = 18, inset: int = 14) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = edge
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	style.content_margin_left = inset
	style.content_margin_right = inset
	style.content_margin_top = inset
	style.content_margin_bottom = inset
	return style

static func label(copy: String, size: int = 16, color: Color = INK) -> Label:
	var item := Label.new()
	item.text = copy
	item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	item.add_theme_font_size_override("font_size", size)
	item.add_theme_color_override("font_color", color)
	return item

static func button(copy: String, handler: Callable, primary: bool = false) -> Button:
	var item := Button.new()
	item.text = copy
	item.custom_minimum_size.y = 48
	item.add_theme_font_size_override("font_size", 16)
	item.add_theme_color_override("font_color", INK)
	item.add_theme_color_override("font_pressed_color", INK)
	item.add_theme_color_override("font_hover_color", INK)
	item.add_theme_stylebox_override("normal", surface(Color("#185770") if primary else Color("#142641"), Color("#56b8d5") if primary else Color("#334c70"), 12, 12))
	item.add_theme_stylebox_override("pressed", surface(Color("#215d75"), CYAN, 12, 12))
	item.add_theme_stylebox_override("hover", surface(Color("#213957"), CYAN, 12, 12))
	var focus := surface(Color.TRANSPARENT, GOLD, 12, 12)
	focus.set_border_width_all(2)
	item.add_theme_stylebox_override("focus", focus)
	item.pressed.connect(handler)
	return item

static func flow() -> HFlowContainer:
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 8)
	row.add_theme_constant_override("v_separation", 8)
	return row
