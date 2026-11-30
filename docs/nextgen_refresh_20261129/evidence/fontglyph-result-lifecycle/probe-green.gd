extends SceneTree
const WIDGETS = preload("res://scripts/games/kart_result_widgets.gd")
const UI = preload("res://scripts/games/kart_ui_theme.gd")
var garage: Control
var reference_landing: Control
var map_panel: Control
var modal_column: VBoxContainer
var modal: PanelContainer
var modal_backdrop: ColorRect
var player: Node
var result_view: bool = true

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var safe_ui := Control.new()
	safe_ui.theme = UI.create()
	root.add_child(safe_ui)
	modal = PanelContainer.new()
	safe_ui.add_child(modal)
	modal_backdrop = ColorRect.new()
	safe_ui.add_child(modal_backdrop)
	modal_column = VBoxContainer.new()
	modal.add_child(modal_column)
	var row = WIDGETS.Row.new().setup("time", "Gesamtzeit", "Milo")
	modal_column.add_child(row)
	modal.visibility_changed.connect(_on_modal_visibility_changed)
	await process_frame
	var viewport_size: Vector2 = root.get_visible_rect().size
	var window_size: Vector2 = Vector2(root.size)
	var ui_scale: float = maxf(viewport_size.x / window_size.x, viewport_size.y / window_size.y)
	print("[FontOwnership] window=", root.size, " viewport=", viewport_size, " ui_scale=", ui_scale)
	row.apply_result_scale(0.42 * ui_scale, ui_scale)
	var before: int = row.value.get_theme_font_size("font_size")
	print("[FontOwnership] result value font before exit=", before)
	modal.hide()
	for repeat in range(3):
		_apply_ui_scale(safe_ui, ui_scale)
	var after: int = row.value.get_theme_font_size("font_size")
	var retired: bool = not row.is_inside_tree()
	print("[FontOwnership] result value font after exit=", after)
	print("[FontOwnership] retired=", retired, " result_view=", result_view, " remaining_children=", modal_column.get_child_count())
	await process_frame
	var freed: bool = not is_instance_valid(row)
	print("[FontOwnership] freed_after_frame=", freed)
	root.remove_child(safe_ui)
	safe_ui.free()
	var passed: bool = before == after and retired and freed and not result_view
	print("[FontOwnership] PASS" if passed else "[FontOwnership] FAIL")
	quit(0 if passed else 1)

func _apply_ui_scale(control: Node, ui_scale: float) -> void:
	# These controls own their device-dp layout. In particular, the minimap
	# fits its child minimum to the actual gap between the HUD and pedals.
	# Recursing here would restore a larger cached minimum after a resize.
	if control == garage or control == reference_landing or control == map_panel:
		return
	# Die Ergebnistafel skaliert ihre Bausteine selbst (_apply_result_scale).
	if result_view and control == modal_column:
		return
	if control is Control:
		var ui_control: Control = control
		if not ui_control.has_meta("kart_base_minimum_size"):
			ui_control.set_meta("kart_base_minimum_size", ui_control.custom_minimum_size)
		ui_control.custom_minimum_size = (
			ui_control.get_meta("kart_base_minimum_size") * ui_scale
		)
		if ui_control is Label or ui_control is Button:
			if not ui_control.has_meta("kart_base_font_size"):
				ui_control.set_meta("kart_base_font_size", ui_control.get_theme_font_size("font_size"))
			ui_control.add_theme_font_size_override(
				"font_size", roundi(float(ui_control.get_meta("kart_base_font_size")) * ui_scale)
			)
	for child in control.get_children():
		_apply_ui_scale(child, ui_scale)


func _end_result_view() -> void:
	# Result widgets own their already-scaled fonts and minimum sizes. Retire
	# them before the ordinary modal scaler resumes, including a direct Cup
	# transition while the previous result is still awaiting its next frame.
	_clear_column(modal_column)
	result_view = false
	if is_instance_valid(player):
		var animator = player.get("lumo_animation")
		if is_instance_valid(animator):
			animator.clear_attention_target()
	modal.add_theme_stylebox_override("panel", _style(Color("0b1b32"), 24))
	modal_column.add_theme_constant_override("separation", 10)
	modal.queue_redraw()


func _on_modal_visibility_changed() -> void:
	if not modal.visible and result_view:
		_end_result_view()
	modal_backdrop.visible = modal.visible and not result_view


func _clear_column(column: VBoxContainer) -> void:
	for child in column.get_children():
		column.remove_child(child)
		child.queue_free()


func _style(color: Color, radius: int = 18) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.045, 0.10, 0.18, 0.96) if color.r > 0.75 and color.g > 0.65 else color
	style.border_color = Color(0.43, 0.77, 0.94, 0.42)
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	style.set_content_margin_all(14)
	style.shadow_color = Color(0.07, 0.16, 0.24, 0.22)
	style.shadow_size = 6
	style.shadow_offset = Vector2(0, 4)
	return style
