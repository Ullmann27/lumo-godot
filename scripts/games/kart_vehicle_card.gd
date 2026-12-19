extends Button
## Auswahlkarte für ein Kart: Vorschaubild, Name, Klasse, fünf Wertebalken und – wenn noch
## gesperrt – wie viele Fortschrittssterne fehlen. Kinder fassen den ganzen Button an, die
## Teile darauf fangen keine Tipps ab.
const UI = preload("res://scripts/games/kart_ui_theme.gd")
const BARS = preload("res://scripts/games/kart_stat_bars.gd")
const FLEET = preload("res://scripts/games/kart_fleet.gd")
const POWERTRAIN = preload("res://scripts/games/kart_powertrain.gd")
const THUMBNAIL: String = "res://assets/kart/menu/fleet/%s.webp"
var item: Dictionary = {}
var equipped := false
var locked: bool = false
var missing_stars: int = 0
var tuning_level: int = 0
var stats: Dictionary = {}
var bonus: Dictionary = {}
## Mounted parts, upgrades and fine tuning: the same factors consumed by the race.
var performance_factors: Dictionary = {}
var thumb: TextureRect
var title_label: Label
var role_label: Label
var lock_label: Label
var bars
var margin: MarginContainer
var badge: Label


func _init() -> void:
	# Forward touch drags to the garage scroll, which cancels accidental selection.
	mouse_filter = Control.MOUSE_FILTER_PASS
	# Skaliert sich selbst; die Garage soll Mindestgrößen hier nicht ein zweites Mal setzen.
	set_meta("kart_self_sized", true)


func _ready() -> void:
	text = ""
	tooltip_text = "%s · %s" % [item.name, item.role]
	margin = MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(margin)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 12)
	margin.add_child(row)
	thumb = TextureRect.new()
	thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var path: String = THUMBNAIL % str(item.id)
	if ResourceLoader.exists(path):
		thumb.texture = load(path)
	row.add_child(thumb)
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 1)
	row.add_child(column)
	title_label = Label.new()
	title_label.text = str(item.name)
	title_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title_label.add_theme_font_override("font", UI.HEADING)
	title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(title_label)
	role_label = Label.new()
	var tag_text: String = str(item.tag).to_lower()
	role_label.text = "Licht wechseln" if equipped else tag_text.capitalize()
	if not equipped and not locked and not performance_factors.is_empty():
		role_label.text = "%d km/h  ·  %s" % [roundi(POWERTRAIN.report(performance_factors).top_kmh),tag_text.capitalize()]
	role_label.add_theme_color_override("font_color", Color("ffe075") if equipped else Color("74e5f5"))
	role_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	role_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	column.add_child(role_label)
	bars = BARS.new()
	bars.show_labels = true
	bars.compact_labels = true
	# Two immediate comparisons; the parts workshop shows all twelve physical readings.
	bars.only_keys = ["speed", "handling"] as Array[String]
	bars.show_numbers = false
	bars.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_child(bars)
	if performance_factors.is_empty():
		bars.set_values(stats, bonus, true)
	else:
		# Bars have no numbered stat points: half-length is the neutral Comet.
		# Multiplying by six preserves that reference and reflects real proportional changes.
		bars.set_values({
			"speed": FLEET.NEUTRAL * float(performance_factors.get("speed", 1.0)),
			"handling": FLEET.NEUTRAL * float(performance_factors.get("turn", 1.0)),
		}, {}, true)
		var top := POWERTRAIN.top_speed(performance_factors, POWERTRAIN.race_pace())
		var steering := POWERTRAIN.turn_rate(performance_factors, top, false, false)
		tooltip_text += "\nMontierter Aufbau: %.0f km/h · Lenken %.2f rad/s\nTeile, Ausbaustufen und Feineinstellung sind eingerechnet." % [top * 3.6, steering]
	lock_label = Label.new()
	lock_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lock_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lock_label.add_theme_color_override("font_color", Color("ffd06a"))
	lock_label.text = "Gesperrt · ab %d ★" % int(item.unlock) if missing_stars <= 0 else "Gesperrt · noch %d ★" % missing_stars
	lock_label.visible = locked
	column.add_child(lock_label)
	badge = Label.new()
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.add_theme_color_override("font_color", Color("ffd06a"))
	badge.visible = tuning_level > 0 and not locked
	badge.text = "Tuning %d" % tuning_level
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	badge.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	badge.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	badge.offset_top = 6
	badge.offset_right = -12
	add_child(badge)
	if locked:
		thumb.modulate = Color(0.74, 0.80, 0.86)
		title_label.modulate = Color("96acc5")
		bars.modulate = Color(1, 1, 1, 0.45)
	apply_size(1.0, false)


## The paint swatch stays readable even when the kart is locked.
func _draw() -> void:
	if not is_instance_valid(thumb):
		return
	var paint: Color = item.get("look", {}).get("paint", Color("537da8"))
	var box := Rect2(thumb.global_position - global_position, thumb.size)
	if box.size.x < 1 or box.size.y < 1:
		return
	# A painted turntable and a chequered finish strip distinguish the active kart
	# even without colour. All decoration stays underneath the vehicle artwork.
	var accent := Color("ffe075") if equipped else paint.lightened(0.32)
	var radius := minf(box.size.x * 0.45, box.size.y * 0.44)
	var centre := box.get_center()
	draw_circle(centre, radius, Color(accent, 0.16 if equipped else 0.08))
	draw_arc(centre, radius, -2.7, -0.44, 28, accent, maxf(1.5, radius * 0.065), true)
	draw_arc(centre, radius, 0.44, 2.7, 28, Color(accent, 0.55), maxf(1.5, radius * 0.065), true)
	if equipped:
		var unit := maxf(2.0, radius * 0.12)
		for col in range(6):
			for row_index in range(2):
				var tint := accent if (col + row_index) % 2 == 0 else Color("12223a")
				draw_rect(Rect2(Vector2(box.position.x + col * unit, box.position.y + row_index * unit), Vector2.ONE * unit), tint)
	var band := minf(box.size.x * 0.19, size.y * 0.28)
	var mid := box.get_center()
	var h := minf(size.y * 0.35, box.size.y * 0.4)
	for i in 2:
		var at := mid + Vector2(-band * (1.4 - i * 1.2), 0)
		draw_colored_polygon(PackedVector2Array([
			at + Vector2(-band, h), at + Vector2(0, h),
			at + Vector2(band, -h), at + Vector2(0, -h)
		]), Color(paint.lightened(0.2), 0.13))


func apply_size(scale_factor: float, compact: bool) -> void:
	if not is_instance_valid(title_label):
		return
	var thumb_width: float = (105.0 if compact else 150.0) * scale_factor
	thumb.custom_minimum_size = Vector2(thumb_width, 0)
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, roundi(10 * scale_factor))
	for side in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, roundi((4 if compact else 8) * scale_factor))
	title_label.add_theme_font_size_override("font_size", roundi((15 if compact else 21) * scale_factor))
	role_label.add_theme_font_size_override("font_size", roundi((10 if compact else 12) * scale_factor))
	lock_label.add_theme_font_size_override("font_size", roundi((11 if compact else 13) * scale_factor))
	badge.add_theme_font_size_override("font_size", roundi(11 * scale_factor))
	bars.row_height = (15.0 if compact else 16.0) * scale_factor
	bars.font_scale = scale_factor
	bars.visible = not compact or not locked
	role_label.visible = true
	queue_redraw()
