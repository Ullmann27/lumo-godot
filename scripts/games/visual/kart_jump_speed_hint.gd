extends Control
## Small, calm speed hint shown on the run-up to a precision jump.
## Red = too slow ("Gib Gas!"), green = fits ("Tempo passt!"),
## orange = too fast ("Etwas bremsen!"). A needle shows where the kart would
## land at its current speed; the green band is the real landing zone.
## Pure display: it never changes speed or flight.

const PRECISION = preload("res://scripts/games/kart_precision_jump.gd")
const BASE_SIZE := Vector2(280.0, 48.0)
## Keep the existing lap/place/speed/star display readable beside the hint.
const RACE_BAR_MIN_WIDTH_DP: float = 280.0

var status: String = PRECISION.STATUS_GOOD
var predicted: float = 0.0
var zone_min: float = 1.0
var zone_max: float = 2.0
var text: String = ""
var display_scale: float = 1.0
var stacked: bool = false


func _init() -> void:
	name = "JumpSpeedHint"
	custom_minimum_size = BASE_SIZE
	size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


## Measure all three real captions, so changing speed cannot resize the header.
func required_size(ui_scale: float, use_stacked: bool) -> Vector2:
	var font: Font = get_theme_default_font()
	var font_size: int = roundi((16.0 if use_stacked else 18.0) * ui_scale)
	var caption_width: float = 0.0
	for value in [PRECISION.STATUS_SLOW, PRECISION.STATUS_GOOD, PRECISION.STATUS_FAST]:
		caption_width = maxf(caption_width, font.get_string_size(
			str(PRECISION.hint(value).text), HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x)
	# HBox sorts on whole layout pixels; a fractional minimum otherwise shifts
	# a vertically centred child above its row on dense landscape displays.
	return Vector2(ceilf(caption_width + (40.0 if use_stacked else 148.0) * ui_scale), ceilf(BASE_SIZE.y * ui_scale))


func apply_layout(ui_scale: float, use_stacked: bool, available_width: float) -> void:
	display_scale = ui_scale
	stacked = use_stacked
	custom_minimum_size = required_size(ui_scale, use_stacked)
	custom_minimum_size.x = minf(custom_minimum_size.x, available_width)
	queue_redraw()


## The draw path and regression use these same caption and meter rectangles.
func content_rects() -> Dictionary:
	var k: float = display_scale
	var font_size: int = roundi((16.0 if stacked else 18.0) * k)
	var font: Font = get_theme_default_font()
	var caption_height: float = font.get_ascent(font_size) + font.get_descent(font_size)
	var mid: float = 4.0 * k + caption_height * 0.5 if stacked else size.y * 0.5
	var meter := Rect2(12.0 * k, 36.0 * k, maxf(0.0, size.x - 24.0 * k), 8.0 * k)
	if not stacked:
		meter = Rect2(size.x - 108.0 * k, mid - 5.0 * k, 96.0 * k, 10.0 * k)
	var caption_width: float = size.x - 40.0 * k if stacked else meter.position.x - 40.0 * k
	return {"font_size": font_size, "mid": mid,
		"caption": Rect2(28.0 * k, mid - caption_height * 0.5, maxf(0.0, caption_width), caption_height),
		"meter": meter}


func show_for(speed: float, kicker: Dictionary) -> void:
	var result: Dictionary = PRECISION.prediction(speed, kicker)
	show_prediction(result, kicker)


func show_prediction(result: Dictionary, kicker: Dictionary) -> void:
	var predicted_distance: float = float(result.get("predicted_distance", 0.0))
	if result.has("longitudinal"):
		predicted_distance = (float(kicker.landing_min) + float(kicker.landing_max)) * 0.5 + float(result.longitudinal)
	var changed: bool = not visible or str(result.status) != status or absf(predicted_distance - predicted) > 0.05
	status = str(result.status)
	predicted = predicted_distance
	zone_min = float(kicker.landing_min)
	zone_max = float(kicker.landing_max)
	text = str(PRECISION.hint(status).text)
	visible = true
	if changed:
		queue_redraw()


func hide_hint() -> void:
	visible = false


func _draw() -> void:
	var k: float = display_scale
	var rect := Rect2(Vector2.ZERO, size)
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color(0.035, 0.085, 0.16, 0.74)
	panel.set_corner_radius_all(roundi(12.0 * k))
	var accent: Color = PRECISION.hint(status).color
	panel.border_color = Color(accent, 0.9)
	panel.set_border_width_all(maxi(1, roundi(2.0 * k)))
	draw_style_box(panel, rect)
	# Wide header: text beside the meter. Narrow header: full text above it.
	var font: Font = get_theme_default_font()
	var layout: Dictionary = content_rects()
	var font_size: int = int(layout.font_size)
	var caption: Rect2 = layout.caption
	var mid: float = float(layout.mid)
	draw_circle(Vector2(14.0 * k, mid), 6.0 * k, accent)
	var baseline: float = mid + (font.get_ascent(font_size) - font.get_descent(font_size)) * 0.5
	draw_string(font, Vector2(caption.position.x, baseline), text,
		HORIZONTAL_ALIGNMENT_LEFT, caption.size.x, font_size, Color("f4f8ff"))
	var bar: Rect2 = layout.meter
	var scale_max: float = zone_max * 1.35
	var x_min: float = bar.position.x + bar.size.x * clampf(zone_min / scale_max, 0.0, 1.0)
	var x_max: float = bar.position.x + bar.size.x * clampf(zone_max / scale_max, 0.0, 1.0)
	var slow: Color = PRECISION.hint(PRECISION.STATUS_SLOW).color
	var good: Color = PRECISION.hint(PRECISION.STATUS_GOOD).color
	var fast: Color = PRECISION.hint(PRECISION.STATUS_FAST).color
	var dim: float = 0.55
	draw_rect(Rect2(bar.position, Vector2(x_min - bar.position.x, bar.size.y)),
		Color(slow, 1.0 if status == PRECISION.STATUS_SLOW else dim))
	draw_rect(Rect2(Vector2(x_min, bar.position.y), Vector2(x_max - x_min, bar.size.y)),
		Color(good, 1.0 if status == PRECISION.STATUS_GOOD else dim))
	draw_rect(Rect2(Vector2(x_max, bar.position.y), Vector2(bar.end.x - x_max, bar.size.y)),
		Color(fast, 1.0 if status == PRECISION.STATUS_FAST else dim))
	var needle_x: float = bar.position.x + bar.size.x * clampf(predicted / scale_max, 0.0, 1.0)
	var tip := Vector2(needle_x, bar.position.y - 2.0 * k)
	var needle_height: float = (6.0 if stacked else 9.0) * k
	draw_colored_polygon(PackedVector2Array([
		tip, tip + Vector2(-5.0 * k, -needle_height), tip + Vector2(5.0 * k, -needle_height)
	]), Color("f4f8ff"))
	draw_line(Vector2(needle_x, bar.position.y), Vector2(needle_x, bar.end.y), Color("f4f8ff"), maxf(2.0, 3.0 * k))
