extends Control
## Native adaptation of the offline LUMO Schwarzes-Loch-Labor prototype.
signal back_requested
const MODEL := preload("res://scripts/learning/weltraum/gravity_model.gd")
const INFO := {
	"bounded": "Die Sonde bleibt auf einer Umlaufbahn. Gravitation zieht sie nach innen, aber sie fliegt schnell genug seitwärts.",
	"escape": "Die Sonde fliegt vorbei. Ihre Bahn wird abgelenkt, doch sie bleibt weit genug draußen und fliegt weiter.",
	"capture": "Die Sonde erreicht den Ereignishorizont. Von jenseits dieser Grenze kann nicht einmal Licht nach draußen gelangen."
}
var trail := PackedVector2Array()
var result := ""
var elapsed := 0.0
var cursor := 0
var reduce_motion := false
var caption: Label
var graph: Control
var start_buttons: Dictionary = {}
var back_button: Button

func _ready() -> void:
	var background := ColorRect.new()
	background.color = Color("#090e23")
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var margin := MarginContainer.new()
	scroll.add_child(margin)
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for edge in ["top", "bottom", "left", "right"]:
		margin.add_theme_constant_override("margin_" + edge, 12)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 8)
	margin.add_child(layout)
	var header := Label.new()
	header.text = "Mission: Schwarzes Loch"
	header.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	header.add_theme_font_size_override("font_size", 24)
	layout.add_child(header)
	var hint := Label.new()
	hint.text = "Starte eine Sonde. Was ändert sich, wenn sie näher am schwarzen Loch vorbeifliegt?"
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	layout.add_child(hint)
	graph = Control.new()
	graph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	graph.size_flags_vertical = Control.SIZE_EXPAND_FILL
	graph.custom_minimum_size.y = 96
	graph.clip_contents = true
	graph.draw.connect(_draw_graph)
	graph.resized.connect(graph.queue_redraw)
	layout.add_child(graph)
	var row := HFlowContainer.new()
	layout.add_child(row)
	for spec in [["Umlaufbahn", "orbit"], ["Vorbeiflug", "flyby"], ["Nah dran", "capture"]]:
		var button := Button.new()
		button.text = spec[0]
		button.custom_minimum_size = Vector2(48, 48)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(launch.bind(spec[1]))
		row.add_child(button)
		start_buttons[spec[1]] = button
	var motion := CheckButton.new()
	motion.text = "Ohne Animation"
	motion.button_pressed = reduce_motion
	motion.disabled = reduce_motion
	motion.toggled.connect(_set_reduced_motion)
	layout.add_child(motion)
	caption = Label.new()
	caption.custom_minimum_size.y = 62
	caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	layout.add_child(caption)
	caption.text = "Vereinfachtes Modell, nicht maßstabsgetreu. Ein schwarzes Loch saugt nicht alles ein."
	back_button = Button.new()
	back_button.text = "Zurück zur Reise"
	back_button.custom_minimum_size.y = 48
	back_button.pressed.connect(func(): back_requested.emit())
	layout.add_child(back_button)

func launch(kind: String) -> void:
	var sim := MODEL.simulate(kind)
	if sim.is_empty():
		return
	trail = sim.points
	result = sim.outcome
	elapsed = 0.0
	cursor = trail.size() - 1 if reduce_motion else 0
	caption.text = INFO[result] if reduce_motion else "Beobachte die Bahn der Sonde …"
	graph.queue_redraw()

func _set_reduced_motion(value: bool) -> void:
	reduce_motion = value
	if value and not trail.is_empty():
		cursor = trail.size() - 1
		caption.text = INFO[result]
		graph.queue_redraw()

func _process(delta: float) -> void:
	if trail.is_empty() or cursor >= trail.size() - 1:
		return
	elapsed += delta
	cursor = mini(trail.size() - 1, int((elapsed / 3.0) * (trail.size() - 1)))
	if cursor == trail.size() - 1:
		caption.text = INFO[result]
	graph.queue_redraw()

func _draw_graph() -> void:
	var center := graph.size * 0.5
	var scale_factor := minf(graph.size.x / 16.0, graph.size.y / 8.0)
	for ring in range(7, 0, -1):
		var radius := scale_factor * MODEL.HORIZON + float(ring) * 2.6
		graph.draw_arc(center, radius, 0.0, TAU, 48, Color(0.90, 0.53, 0.27, 0.10 + 0.035 * (7 - ring)), 2.1, true)
	graph.draw_circle(center, scale_factor * MODEL.HORIZON, Color("#020308"), true, -1, true)
	graph.draw_arc(center, scale_factor * MODEL.HORIZON, 0.0, TAU, 48, Color("#f9ba79"), 1.5, true)
	if not trail.is_empty():
		var shown := PackedVector2Array()
		for i in range(0, cursor + 1, 4):
			shown.append(center + trail[i] * scale_factor)
		var tip := center + trail[cursor] * scale_factor
		shown.append(tip)
		if shown.size() > 1:
			graph.draw_polyline(shown, Color("#7de9fb"), 2.0, true)
		if result != "capture" or cursor < trail.size() - 1:
			graph.draw_circle(tip, 4.5, Color("#f2feff"), true, -1, true)
