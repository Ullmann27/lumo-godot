extends Control
## Compare three trajectories in an explicitly simplified offline model.
signal back_requested

const MODEL := preload("res://scripts/learning/weltraum/gravity_model.gd")
const UI := preload("res://scripts/learning/weltraum/mission_theme.gd")
const INFO := {
	"bounded": "Die Sonde kreist. Seitliche Bewegung und die Anziehung nach innen halten sie auf ihrer Bahn.",
	"escape": "Die Gravitation biegt ihre Bahn. Die Sonde bleibt außerhalb der Grenze und fliegt weiter.",
	"capture": "Die Sonde erreicht den Ereignishorizont. Von innen kann selbst Licht nicht mehr entkommen.",
}
const OUTCOMES := {"bounded": "Sie kreist", "escape": "Sie fliegt weiter", "capture": "Sie wird eingefangen"}
const PRESET_LABELS := {"orbit": "Seitwärts starten", "flyby": "Weiter außen vorbei", "capture": "Dicht vorbei"}
const PATH_COLORS := {"bounded": Color("#bcb5ff"), "escape": Color("#76e6f4"), "capture": Color("#ffbc74")}

var trail := PackedVector2Array()
var result := ""
var elapsed := 0.0
var cursor := 0
var reduce_motion := false
var caption: Label
var comparison: Label
var graph: Control
var start_buttons: Dictionary = {}
var back_button: Button
var prediction := ""
var prediction_buttons: Dictionary = {}
var tested: Dictionary = {}
var status_label: Label
var selection := ""
var current_finished := false
var finale: PanelContainer
var finale_feedback: Label
var finale_done := false
var finale_return: Button
var finale_answers: Array[Button] = []

func _ready() -> void:
	var background := ColorRect.new()
	background.color = UI.BACKGROUND
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = SIZE_EXPAND_FILL
	margin.size_flags_vertical = SIZE_EXPAND_FILL
	for edge in ["top", "bottom", "left", "right"]:
		margin.add_theme_constant_override("margin_" + edge, 12)
	scroll.add_child(margin)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 10)
	margin.add_child(layout)

	var header := UI.flow()
	layout.add_child(header)
	back_button = UI.button("‹ Zurück zur Reise", func(): back_requested.emit())
	header.add_child(back_button)
	var motion := CheckButton.new()
	motion.text = "Ohne Animation"
	motion.custom_minimum_size.y = 48
	motion.button_pressed = reduce_motion
	motion.disabled = reduce_motion
	motion.toggled.connect(_set_reduced_motion)
	header.add_child(motion)

	layout.add_child(UI.label("LUMO FORSCHERLABOR  /  MISSION 02", 13, UI.CYAN))
	layout.add_child(UI.label("Schwarzes Loch", 32))
	layout.add_child(UI.label("Wie verändert sich die Flugbahn einer Sonde, wenn sie näher vorbeifliegt?", 16, UI.MUTED))

	var stage := PanelContainer.new()
	stage.add_theme_stylebox_override("panel", UI.surface(Color("#0c1731"), Color("#304768"), 18, 8))
	stage.size_flags_vertical = SIZE_EXPAND_FILL
	layout.add_child(stage)
	var stage_content := VBoxContainer.new()
	stage.add_child(stage_content)
	status_label = UI.label("FLUGKARTE  ·  0 VON 3 BAHNEN", 13, UI.CYAN)
	stage_content.add_child(status_label)
	graph = Control.new()
	graph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	graph.size_flags_vertical = SIZE_EXPAND_FILL
	graph.custom_minimum_size.y = 190
	graph.clip_contents = true
	graph.draw.connect(_draw_graph)
	graph.resized.connect(graph.queue_redraw)
	stage_content.add_child(graph)
	stage_content.add_child(UI.label("Goldene Linie: Grenze im Modell  ·  Farbige Linie: Flugbahn", 13, UI.MUTED))

	var exercise := PanelContainer.new()
	exercise.add_theme_stylebox_override("panel", UI.surface(Color("#101e37"), Color("#334c70")))
	layout.add_child(exercise)
	var controls := VBoxContainer.new()
	controls.add_theme_constant_override("separation", 8)
	exercise.add_child(controls)
	controls.add_child(UI.label("1   Was vermutest du?", 18))
	var predictions := UI.flow()
	controls.add_child(predictions)
	for key: String in OUTCOMES:
		var button := UI.button(OUTCOMES[key], _predict.bind(key))
		button.toggle_mode = true
		predictions.add_child(button)
		prediction_buttons[key] = button
	controls.add_child(UI.label("2   Starte eine Sonde", 18))
	var launches := UI.flow()
	controls.add_child(launches)
	for key: String in PRESET_LABELS:
		var button := UI.button(PRESET_LABELS[key], launch.bind(key), true)
		button.toggle_mode = true
		launches.add_child(button)
		start_buttons[key] = button
	# Preserve the existing preset keys and callbacks used by native harnesses.
	caption = UI.label("Tipp: Vergleiche die beiden Vorbeiflüge. Die Sonden starten gleich schnell.", 16, UI.INK)
	caption.custom_minimum_size.y = 52
	controls.add_child(caption)
	comparison = UI.label("Vergleich: Bei gleicher Startgeschwindigkeit kann der seitliche Abstand die Bahn entscheiden.", 15, UI.CYAN)
	comparison.hide()
	controls.add_child(comparison)
	finale = PanelContainer.new()
	finale.add_theme_stylebox_override("panel", UI.surface(Color("#142a3e"), UI.CYAN))
	finale.hide()
	layout.add_child(finale)
	var final_content := VBoxContainer.new()
	final_content.add_theme_constant_override("separation", 8)
	finale.add_child(final_content)
	final_content.add_child(UI.label("FINALE  /  LUMOS FORSCHUNGSBERICHT", 13, UI.CYAN))
	final_content.add_child(UI.label("Beide Sonden starten gleich schnell. Was hat ihre Bahnen verändert?", 18))
	var answers := UI.flow()
	final_content.add_child(answers)
	for answer in ["Der seitliche Abstand", "Die Farbe der Sonde"]:
		var button := UI.button(answer, _answer_finale.bind(answer == "Der seitliche Abstand"))
		answers.add_child(button)
		finale_answers.append(button)
	finale_feedback = UI.label("Vergleiche die Linien der beiden Vorbeiflüge auf der Flugkarte.", 16, UI.INK)
	final_content.add_child(finale_feedback)
	finale_return = UI.button("Forschungsbericht abschließen", func(): back_requested.emit(), true)
	finale_return.hide()
	final_content.add_child(finale_return)
	layout.add_child(UI.label("Vereinfachtes Schwerkraftmodell. Größen und Entfernungen sind nicht maßstabsgetreu.", 13, UI.MUTED))

func _predict(key: String) -> void:
	if not trail.is_empty() and not current_finished:
		return
	prediction = key if key != prediction else ""
	for choice: String in prediction_buttons:
		prediction_buttons[choice].set_pressed_no_signal(choice == prediction)
	if current_finished or trail.is_empty():
		caption.text = "Vermutung gewählt. Starte jetzt eine Sonde." if not prediction.is_empty() else "Wähle eine Vermutung oder starte direkt."

func launch(kind: String) -> void:
	var sim := MODEL.simulate(kind)
	if sim.is_empty():
		return
	selection = kind
	trail = sim.points
	result = sim.outcome
	elapsed = 0.0
	current_finished = false
	cursor = trail.size() - 1 if reduce_motion else 0
	for key: String in start_buttons:
		start_buttons[key].set_pressed_no_signal(key == kind)
	for key: String in prediction_buttons:
		prediction_buttons[key].disabled = true
	caption.text = "Beobachte, wie die Schwerkraft die Flugbahn verändert …"
	if reduce_motion:
		_finish()
	graph.queue_redraw()

func _finish() -> void:
	if current_finished:
		return
	current_finished = true
	tested[selection] = {"points": trail, "outcome": result}
	status_label.text = "FLUGKARTE  ·  %d VON 3 BAHNEN" % tested.size()
	var feedback := ""
	if not prediction.is_empty():
		feedback = "Deine Vermutung stimmt! " if prediction == result else "Schau, was bei diesem Start passiert. "
		prediction = ""
		for key: String in prediction_buttons:
			prediction_buttons[key].set_pressed_no_signal(false)
	for key: String in prediction_buttons:
		prediction_buttons[key].disabled = false
	caption.text = feedback + INFO[result]
	comparison.visible = tested.has("flyby") and tested.has("capture")
	if tested.size() == PRESET_LABELS.size():
		finale.show()

func _answer_finale(correct: bool) -> void:
	if not finale.visible or finale_done:
		return
	if not correct:
		finale_feedback.text = "Die Farbe spielt keine Rolle. Schau auf die Bahnen: Welche Sonde kam näher an die goldene Linie?"
		return
	finale_done = true
	finale_feedback.text = "Mission abgeschlossen! Bei gleicher Geschwindigkeit hat der seitliche Abstand entschieden, ob die Sonde vorbeiflog oder eingefangen wurde."
	for button in finale_answers:
		button.disabled = true
	finale_return.show()

func _set_reduced_motion(value: bool) -> void:
	reduce_motion = value
	if value and not trail.is_empty():
		cursor = trail.size() - 1
		_finish()
		graph.queue_redraw()

func _process(delta: float) -> void:
	if trail.is_empty() or current_finished:
		return
	elapsed += delta
	cursor = mini(trail.size() - 1, int((elapsed / 3.0) * (trail.size() - 1)))
	if cursor == trail.size() - 1:
		_finish()
	graph.queue_redraw()

func _draw_graph() -> void:
	var center := graph.size * 0.5
	var scale_factor := minf(graph.size.x / 16.0, graph.size.y / 8.0)
	if scale_factor <= 0.0:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 61207
	for i in range(90):
		var point := Vector2(rng.randf_range(0, graph.size.x), rng.randf_range(0, graph.size.y))
		graph.draw_circle(point, 1.5 if i % 12 == 0 else 0.8, Color(0.65, 0.76, 0.97, rng.randf_range(0.22, 0.65)), true, -1.0, true)
	var horizon := scale_factor * MODEL.HORIZON
	for ring in range(17, 0, -1):
		var size := horizon * (1.3 + float(ring) * 0.16)
		var arc := PackedVector2Array()
		for i in range(73):
			var angle := TAU * float(i) / 72.0
			arc.append(center + Vector2(cos(angle) * size, sin(angle) * size * 0.31).rotated(-0.3))
		graph.draw_polyline(arc, Color(1.0, 0.43 + float(17 - ring) * 0.021, 0.17, 0.09 + float(17 - ring) * 0.023), 2.4, true)
	graph.draw_circle(center, horizon, Color("#03040c"), true, -1.0, true)
	graph.draw_arc(center, horizon, 0.0, TAU, 64, UI.GOLD, 1.8, true)
	for key: String in tested:
		if key != selection:
			var prior: PackedVector2Array = tested[key].points
			var faded: Color = PATH_COLORS[tested[key].outcome]
			faded.a = 0.42
			_draw_path(prior, prior.size() - 1, center, scale_factor, faded)
	if trail.is_empty():
		var marker := center + MODEL.PRESETS["flyby"][0] * scale_factor
		graph.draw_line(marker, marker + Vector2(18, 0), UI.CYAN, 2.0, true)
		graph.draw_circle(marker, 4.0, UI.CYAN, true, -1.0, true)
		return
	_draw_path(trail, cursor, center, scale_factor, PATH_COLORS[result])
	var tip := center + trail[cursor] * scale_factor
	graph.draw_circle(tip, 6.0, Color("#203856"), true, -1.0, true)
	graph.draw_circle(tip, 3.5, Color("#f3fcff"), true, -1.0, true)

func _draw_path(points: PackedVector2Array, last: int, center: Vector2, factor: float, color: Color) -> void:
	var shown := PackedVector2Array()
	for i in range(0, last + 1, 4):
		shown.append(center + points[i] * factor)
	if last % 4 != 0:
		shown.append(center + points[last] * factor)
	if shown.size() > 1:
		graph.draw_polyline(shown, color, 2.4, true)
