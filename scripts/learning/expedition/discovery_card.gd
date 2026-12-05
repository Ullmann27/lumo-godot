extends PanelContainer

var heading := Label.new()
var detail := Label.new()
var action := Button.new()


func _ready() -> void:
	var skin := StyleBoxFlat.new()
	skin.bg_color = Color("201a32ed")
	skin.set_corner_radius_all(12)
	skin.content_margin_left = 14
	skin.content_margin_right = 14
	skin.content_margin_top = 6
	skin.content_margin_bottom = 6
	add_theme_stylebox_override("panel", skin)
	var stack := VBoxContainer.new()
	add_child(stack)
	stack.add_child(heading)
	heading.add_theme_font_size_override("font_size", 24)
	stack.add_child(detail)
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stack.add_child(action)
	action.custom_minimum_size.y = 48


func present(title: String, information: String, verb: String, callback: Callable) -> void:
	heading.text = title
	detail.text = information
	action.text = verb
	for link in action.pressed.get_connections():
		action.pressed.disconnect(link.callable)
	action.pressed.connect(callback)
