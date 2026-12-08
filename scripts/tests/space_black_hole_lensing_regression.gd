extends SceneTree

const LAB := preload("res://scripts/learning/weltraum/gravity_lab.tscn")
const SHADER := preload("res://scripts/learning/weltraum/black_hole_lensing.gdshader")
const TEXTURE := preload("res://assets/learning/weltraum/gaia_milky_way.webp")

var checks := 0
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("[BlackHoleLensing] FAIL: " + message)


func _run() -> void:
	var lab := LAB.instantiate()
	lab.reduce_motion = true
	root.add_child(lab)
	await process_frame
	var view: VBoxContainer = lab.black_hole_view
	_check(view != null and view.is_inside_tree() and view.visible, "lens view reached in actual gravity lab")
	if view == null:
		quit(1)
		return
	var visual: ColorRect = view.display
	var material := visual.material as ShaderMaterial
	_check(material.shader == SHADER and material.get_shader_parameter("survey") == TEXTURE, "real survey is input to actual lens shader")
	_check(visual.mouse_filter == Control.MOUSE_FILTER_IGNORE, "shader does not intercept gestures")
	_check(not material.get_shader_parameter("animate_gas"), "existing reduced-motion preference also freezes the gas")
	_check(is_equal_approx(material.get_shader_parameter("camera_elevation"), 14.0), "initial flattish observer orientation")
	var graph_preset := "flyby"
	lab.launch(graph_preset)
	var before: PackedVector2Array = lab.trail.duplicate()
	_check(lab.current_finished and lab.tested.has(graph_preset), "reduced-motion flight experiment stays usable")
	view.high_button.pressed.emit()
	_check(is_equal_approx(material.get_shader_parameter("camera_elevation"), 48.0), "touch button changes observer direction")
	_check(view.high_button.button_pressed and not view.near_button.button_pressed, "direction buttons reflect selected view")
	_check(lab.trail == before and lab.selection == graph_preset, "observer direction does not alter physics results")
	view.set_observer(90.0)
	_check(is_equal_approx(material.get_shader_parameter("camera_elevation"), 60.0), "observer parameter clamped")
	view.near_button.pressed.emit()
	_check(is_equal_approx(material.get_shader_parameter("camera_elevation"), 14.0), "observer returns to shallow view")
	view.simple_toggle.set_pressed(true)
	_check(material.get_shader_parameter("simple_visuals"), "optional simplified appearance is wired")
	lab._set_reduced_motion(false)
	_check(material.get_shader_parameter("animate_gas"), "motion preference changes apply immediately")
	lab._set_reduced_motion(true)
	_check(not material.get_shader_parameter("animate_gas"), "motion can be stopped again")
	visual.size = Vector2(1024, 240)
	view._update_aspect()
	_check(is_equal_approx(material.get_shader_parameter("panel_aspect"), 1024.0 / 240.0), "lens correction tracks actual aspect")
	visual.size = Vector2(1024, 10)
	view._update_aspect()
	_check(material.get_shader_parameter("panel_aspect") <= 5.0, "extreme aspect is safely bounded")
	lab.back_requested.connect(func(): lab.set_meta("back_requested_test", true))
	lab.back_button.pressed.emit()
	_check(lab.get_meta("back_requested_test", false), "existing lab return action stays wired")
	lab.queue_free()
	# The real pressed handlers also schedule 60 ms UI sounds via the global soundscape.
	# Let audio mix and release them before ending the headless process.
	await create_timer(0.25).timeout
	await process_frame
	print("[BlackHoleLensing] %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
