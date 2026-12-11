extends VBoxContainer
## Shader illustration and controls are self-contained; they cannot modify an exercise result.

const EFFECT := preload("res://scripts/learning/weltraum/black_hole_lensing.gdshader")
const SURVEY := preload("res://assets/learning/weltraum/gaia_milky_way.webp")
const UI := preload("res://scripts/learning/weltraum/mission_theme.gd")

var effect: ShaderMaterial
var display: ColorRect
var near_button: Button
var high_button: Button
var simple_toggle: CheckButton
var reduced_motion := false


func _ready() -> void:
	add_theme_constant_override("separation", 6)
	add_child(UI.label("BLICK AUF DAS SCHWARZE LOCH", 13, UI.CYAN))
	display = ColorRect.new()
	display.name = "Linsenansicht"
	display.color = Color("#050710")
	display.custom_minimum_size = Vector2(0, 144)
	display.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(display)
	effect = ShaderMaterial.new()
	effect.shader = EFFECT
	effect.set_shader_parameter("survey", SURVEY)
	display.material = effect
	display.resized.connect(_update_aspect)
	_update_aspect()
	call_deferred("_update_aspect")
	var row := UI.flow()
	add_child(row)
	near_button = UI.button("Flacher Blick", set_observer.bind(14.0))
	high_button = UI.button("Blick von oben", set_observer.bind(48.0))
	near_button.toggle_mode = true
	high_button.toggle_mode = true
	row.add_child(near_button)
	row.add_child(high_button)
	simple_toggle = CheckButton.new()
	simple_toggle.text = "Einfache Grafik"
	simple_toggle.custom_minimum_size.y = 48
	simple_toggle.toggled.connect(set_simple_visuals)
	row.add_child(simple_toggle)
	var explanatory := UI.label("Ein Ring aus heißem Gas leuchtet. Die Schwerkraft lenkt das Licht der Sterne ab. Auch Gas auf der Rückseite kann dadurch sichtbar werden. Die Ansicht ist vereinfacht.", 14, UI.MUTED)
	explanatory.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(explanatory)
	var credit := UI.label("Sternkarte: NASA/GSFC Scientific Visualization Studio · ESA/Gaia/DPAC", 12, UI.MUTED)
	credit.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(credit)
	set_observer(14.0)
	set_reduced_motion(reduced_motion)


func _update_aspect() -> void:
	if effect != null:
		effect.set_shader_parameter("panel_aspect", clampf(display.size.x / maxf(display.size.y, 1.0), 1.0, 5.0))


func set_observer(elevation: float) -> void:
	if effect == null:
		return
	var angle := clampf(elevation, 3.0, 60.0)
	effect.set_shader_parameter("camera_elevation", angle)
	near_button.set_pressed_no_signal(angle < 30.0)
	high_button.set_pressed_no_signal(angle >= 30.0)


func set_reduced_motion(value: bool) -> void:
	reduced_motion = value
	if effect != null:
		effect.set_shader_parameter("animate_gas", not value)


func set_simple_visuals(value: bool) -> void:
	if effect != null:
		effect.set_shader_parameter("simple_visuals", value)
