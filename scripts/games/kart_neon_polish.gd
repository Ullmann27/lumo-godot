extends RefCounted
## Bewegung für das Lumo-Kart-Hauptmenü (Fassung 10.12.2026): Glanzlauf auf der
## Start-Schaltfläche, gestaffeltes Einblenden der Flächen und eine langsame
## Bildfahrt im Streckenbild. Alles hier ändert nur Deckkraft, Glanz oder den
## Bildausschnitt innerhalb einer Fläche – Größe, Lage und Tippziele der
## Bedienelemente bleiben unverändert. Bei „Weniger Bewegung“ geschieht nichts.
const SHINE_SHADER := "res://assets/shaders/kart_menu_shine.gdshader"


## Legt den Glanzlauf über `button` (deckt die Fläche, nimmt keine Berührung an).
static func attach_shine(button: Control, corner_dp: float, reduced_motion: bool) -> ColorRect:
	var shader := load(SHINE_SHADER) as Shader
	if shader == null or button == null:
		return null
	var shine := ColorRect.new()
	shine.name = "StartShine"
	shine.color = Color.WHITE
	shine.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shine.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter("motion", 0.0 if reduced_motion else 1.0)
	shine.material = material
	shine.set_meta("corner_dp", corner_dp)
	button.add_child(shine)
	shine.visible = not reduced_motion
	return shine


## Nach jedem Layout: Glanz kennt die wirkliche Flächengröße in Pixeln.
static func fit_shine(shine: ColorRect, ui_scale: float) -> void:
	if shine == null or not is_instance_valid(shine):
		return
	var material := shine.material as ShaderMaterial
	if material == null:
		return
	material.set_shader_parameter("size_px", shine.size)
	material.set_shader_parameter("corner_px", float(shine.get_meta("corner_dp", 14.0)) * ui_scale)


## Blendet die Flächen nacheinander ein (nur Deckkraft). Unsichtbare oder
## ungültige Einträge werden übersprungen; am Ende steht jede Fläche bei 1.
static func entrance(host: Node, surfaces: Array, reduced_motion: bool) -> void:
	var index := 0
	for surface in surfaces:
		if not (surface is CanvasItem) or not is_instance_valid(surface):
			continue
		var item := surface as CanvasItem
		if item.has_meta("entrance_tween"):
			var running = item.get_meta("entrance_tween")
			if running is Tween and running.is_valid():
				running.kill()
		if reduced_motion or not host.is_inside_tree():
			item.modulate.a = 1.0
			continue
		item.modulate.a = 0.0
		var tween := host.create_tween()
		tween.tween_interval(0.05 * float(index))
		tween.tween_property(item, "modulate:a", 1.0, 0.26).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		item.set_meta("entrance_tween", tween)
		index += 1


## Langsame Bildfahrt im Streckenbild: höchstens 5 % näher, eine Runde in 14 s.
static func drift_image(host: Node, image: Control, reduced_motion: bool) -> void:
	if image == null or not is_instance_valid(image):
		return
	if image.has_meta("drift_tween"):
		var running = image.get_meta("drift_tween")
		if running is Tween and running.is_valid():
			running.kill()
	image.pivot_offset = image.size * 0.5
	image.scale = Vector2.ONE
	if reduced_motion or not host.is_inside_tree():
		return
	var tween := host.create_tween().set_loops()
	tween.tween_property(image, "scale", Vector2.ONE * 1.05, 7.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(image, "scale", Vector2.ONE, 7.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	image.set_meta("drift_tween", tween)


## Kurzes Aufblenden des neuen Streckenbilds beim Wechsel.
static func swap_flash(host: Node, image: CanvasItem, reduced_motion: bool) -> void:
	if image == null or not is_instance_valid(image) or reduced_motion or not host.is_inside_tree():
		return
	image.self_modulate.a = 0.25
	var tween := host.create_tween()
	tween.tween_property(image, "self_modulate:a", 1.0, 0.28).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
