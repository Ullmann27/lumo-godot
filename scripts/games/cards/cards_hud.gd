extends Control
## Oberfläche des Kartentischs: Kopfzeile, Namensschilder, Hinweis, Aktionsknopf
## und alle Tafeln (Auswahl, Einstellungen, Pause, Regeln, Wertung, Einführung).
## Kennt keine Regeln; der Tisch füllt sie mit Daten und hört auf `chosen`.

signal chosen(id: String, payload: Dictionary)

const KIT = preload("res://scripts/games/cards/cards_ui_kit.gd")
const ART = preload("res://scripts/games/cards/cards_deck_art.gd")
const PORTRAITS := "res://assets/cards_table/portraits/%s.webp"
const SHARED_DRIVER_PORTRAITS := "res://assets/kart/menu/drivers/%s.webp"
const DRIVER_PORTRAIT_IDS := ["lion", "owl", "rabbit", "squirrel", "turtle", "frog", "otter", "badger", "cat"]
const SUIT_ICONS := "res://assets/cards_table/ui/suit_%s.webp"
const ICONS := "res://assets/kart/ui3d/"
const TILE_COLORS := {"stich": Color("956139"), "leiter": Color("34736c"), "quartett": Color("735982"), "ziel": Color("486a97")}
const TILE_SHADER := preload("res://assets/cards_table/shaders/select_tile.gdshader")

static func portrait_path(id: String) -> String:
	var shared := SHARED_DRIVER_PORTRAITS % id
	if id in DRIVER_PORTRAIT_IDS and ResourceLoader.exists(shared):
		return shared
	return PORTRAITS % id

var density := 1.0
## "Weniger Bewegung": der Tisch setzt das aus den Host-Optionen.
var reduced_motion := false
var compact := false
var wide := false
## Flaches Querformat: eigenes Schild links, Hinweis und Knopf rechts neben der Hand.
var side := false
var safe: Control
var top_bar: HBoxContainer
var pause_button: Button
var title_label: Label
var round_label: Label
var star_label: Label
var trump_chip: PanelContainer
var trump_icon: TextureRect
var trump_label: Label
var hint_panel: PanelContainer
var hint_label: Label
var action_button: Button
var me_plate: Button
var plates: Array[Button] = []
var overlay: Control
var overlay_kind := ""
var bubble: PanelContainer
var _plate_data: Array = []
var _hint_text := ""
var _action_text := ""
var _trump := -1
var _title := ""
var _round := ""
var _stars := 0
var _bubble_state: Dictionary = {}
var _overlay_state: Dictionary = {}
var _pulse := 0.0
var _retired := 0
## Nur ein frisch geöffnetes Fenster bewegt sich; ein Neuaufbau (Drehen, Größe) nicht.
var _overlay_fresh := true


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(true)


func _process(delta: float) -> void:
	_pulse += delta
	var glow := 0.82 + 0.18 * sin(_pulse * 5.0)
	for index in range(plates.size()):
		if index < _plate_data.size() and bool(_plate_data[index].get("target", false)):
			plates[index].modulate = Color(glow, 1.0, 1.0)
		elif plates[index].modulate != Color.WHITE:
			plates[index].modulate = Color.WHITE


## Baut alles neu für diese Dichte und Fläche. `insets`: links, oben, rechts,
## unten in Bildpunkten des Fensters.
func rebuild(new_density: float, insets: Rect2) -> void:
	density = new_density
	for child: Node in get_children():
		_retire(child)
	plates.clear()
	safe = Control.new()
	safe.name = "Safe"
	safe.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	safe.offset_left = insets.position.x
	safe.offset_top = insets.position.y
	safe.offset_right = -insets.size.x
	safe.offset_bottom = -insets.size.y
	safe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(safe)
	var area := size - insets.position - insets.size
	compact = area.y / density < 520.0 and area.x > area.y
	wide = area.x / density >= 600.0
	side = compact
	_build_top()
	_build_play()
	overlay = Control.new()
	overlay.name = "Overlay"
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	safe.add_child(overlay)
	set_game(_title, _round)
	set_stars(_stars)
	set_trump(_trump)
	set_hint(_hint_text)
	set_action(_action_text)
	set_plates(_plate_data)
	if not _bubble_state.is_empty():
		show_bubble(_bubble_state.text, _bubble_state.buttons, _bubble_state.get("anchor", Vector2.ZERO))
	if not _overlay_state.is_empty():
		_reopen_overlay()


func dp(value: float) -> float:
	return value * density


## Nimmt ein Element aus dem Spiel, ohne es mitten in seiner eigenen
## Berührung aus dem Baum zu reißen: verstecken, umbenennen, später löschen.
func _retire(node: Node) -> void:
	if not is_instance_valid(node):
		return
	_retired += 1
	node.name = "Retired%d" % _retired
	if node is CanvasItem:
		node.hide()
	if node is Control:
		node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.queue_free()


func _build_top() -> void:
	top_bar = HBoxContainer.new()
	top_bar.name = "TopBar"
	top_bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top_bar.offset_left = dp(10)
	top_bar.offset_right = -dp(10)
	top_bar.offset_top = dp(8)
	top_bar.offset_bottom = dp(54 if compact else 64)
	top_bar.add_theme_constant_override("separation", int(dp(8)))
	top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	safe.add_child(top_bar)
	pause_button = KIT.button("II", "blue", density, 52.0 if compact else 56.0, 22.0)
	pause_button.name = "Pause"
	pause_button.pressed.connect(func() -> void: chosen.emit("pause", {}))
	top_bar.add_child(pause_button)
	var middle := KIT.panel("row_stat.webp", density, 8.0)
	middle.name = "Title"
	middle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	middle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.add_child(middle)
	if side:
		# Querformat: Titel links neben der Pause, die Mitte bleibt den Figuren.
		middle.size_flags_horizontal = Control.SIZE_FILL
		middle.custom_minimum_size.x = dp(168)
		var gap := Control.new()
		gap.name = "Gap"
		gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top_bar.add_child(gap)
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 0)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	middle.add_child(column)
	title_label = KIT.label("", 18, density, KIT.WHITE, true)
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.clip_text = true
	column.add_child(title_label)
	round_label = KIT.label("", 12, density, KIT.CYAN)
	round_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(round_label)
	var stars := KIT.panel("row_stat.webp", density, 8.0)
	stars.name = "Stars"
	stars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.add_child(stars)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", int(dp(4)))
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stars.add_child(row)
	row.add_child(KIT.picture(ICONS + "icon_star_gold.webp", 28, density))
	star_label = KIT.label("0", 18, density, KIT.GOLD, true)
	row.add_child(star_label)


func _build_play() -> void:
	trump_chip = KIT.panel("row_stat.webp", density, 6.0)
	trump_chip.name = "Trump"
	trump_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	safe.add_child(trump_chip)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", int(dp(6)))
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	trump_chip.add_child(row)
	trump_icon = KIT.picture("", 26, density)
	row.add_child(trump_icon)
	trump_label = KIT.label("", 13, density, KIT.WHITE, true)
	row.add_child(trump_label)
	trump_chip.hide()
	hint_panel = KIT.panel("row_stat.webp", density, 8.0)
	hint_panel.name = "Hint"
	hint_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	safe.add_child(hint_panel)
	hint_label = KIT.wrapped("", 15 if not compact else 13, density)
	hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hint_panel.add_child(hint_label)
	hint_panel.hide()
	action_button = KIT.button("", "gold", density, 132.0, 20.0)
	action_button.name = "Action"
	action_button.pressed.connect(func() -> void: chosen.emit("action", {}))
	safe.add_child(action_button)
	action_button.hide()
	me_plate = _make_plate(0)
	me_plate.name = "PlateMe"
	_fit_plate(me_plate, dp(150))
	me_plate.hide()


func _make_plate(player: int) -> Button:
	var plate := Button.new()
	plate.focus_mode = Control.FOCUS_NONE
	plate.custom_minimum_size = Vector2(118, 52) * density
	plate.clip_contents = false
	plate.set_meta("player", player)
	plate.pressed.connect(func() -> void: chosen.emit("seat", {"player": int(plate.get_meta("player"))}))
	var row := HBoxContainer.new()
	row.name = "Row"
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = dp(8)
	row.offset_right = -dp(8)
	row.add_theme_constant_override("separation", int(dp(6)))
	row.alignment = BoxContainer.ALIGNMENT_BEGIN
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.add_child(row)
	var face := KIT.picture("", 38, density)
	face.name = "Face"
	face.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(face)
	var column := VBoxContainer.new()
	column.name = "Text"
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", -int(dp(2)))
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(column)
	# Die Schilder wachsen mit ihrem Text: kein Name wird abgeschnitten.
	var name_label := KIT.label("", 14, density, KIT.WHITE, true)
	name_label.name = "Name"
	column.add_child(name_label)
	var info := KIT.label("", 12, density, KIT.CYAN)
	info.name = "Info"
	column.add_child(info)
	var extra := KIT.label("", 12, density, KIT.GOLD, true)
	extra.name = "Extra"
	extra.hide()
	column.add_child(extra)
	safe.add_child(plate)
	return plate


## Breite und Höhe nach Inhalt, mindestens die Grundgröße.
func _fit_plate(plate: Button, base_width: float) -> void:
	var row: HBoxContainer = plate.get_node("Row")
	var needed := row.get_combined_minimum_size()
	plate.custom_minimum_size = Vector2(maxf(base_width, needed.x + dp(18)), maxf(dp(52), needed.y + dp(8)))
	plate.size = plate.custom_minimum_size


func _style_plate(plate: Button, active: bool) -> void:
	var box := KIT.slice("plate_nav_active.webp" if active else "row_stat.webp", density, 6.0)
	for state: String in ["normal", "hover", "focus", "pressed", "disabled"]:
		plate.add_theme_stylebox_override(state, box)


# ----------------------------------------------------------------- Spielanzeige


func set_game(title: String, round_text: String) -> void:
	_title = title
	_round = round_text
	if is_instance_valid(title_label):
		title_label.text = title
		round_label.text = round_text
		round_label.visible = not round_text.is_empty()


func set_stars(count: int) -> void:
	_stars = count
	if is_instance_valid(star_label):
		star_label.text = str(count)


func set_trump(suit: int) -> void:
	_trump = suit
	if not is_instance_valid(trump_chip):
		return
	trump_chip.visible = suit >= 0
	if suit >= 0:
		var keys := ["stern", "mond", "blatt", "welle"]
		var names := ["Stern", "Mond", "Blatt", "Welle"]
		trump_icon.texture = KIT.texture(SUIT_ICONS % keys[suit])
		trump_label.text = "Trumpf: " + names[suit]
	_place_fixed()


func set_hint(text: String) -> void:
	_hint_text = text
	if not is_instance_valid(hint_panel):
		return
	hint_label.text = text
	hint_panel.visible = not text.is_empty() and overlay_kind.is_empty() and not is_instance_valid(bubble)
	_place_fixed()


func set_action(text: String) -> void:
	_action_text = text
	if not is_instance_valid(action_button):
		return
	action_button.text = text
	action_button.visible = not text.is_empty() and overlay_kind.is_empty()
	_place_fixed()


## Je Spieler: name, portrait, info, active, target, visible.
func set_plates(data: Array) -> void:
	_plate_data = data
	if not is_instance_valid(safe):
		return
	while plates.size() < maxi(0, data.size() - 1):
		var plate := _make_plate(plates.size() + 1)
		plate.name = "Plate%d" % (plates.size() + 1)
		safe.move_child(plate, 1)
		plates.append(plate)
	for index in range(plates.size()):
		plates[index].visible = index + 1 < data.size() and overlay_kind in ["", "bubble"]
	me_plate.visible = not data.is_empty() and overlay_kind.is_empty() and not is_instance_valid(bubble)
	for player in range(data.size()):
		var plate: Button = me_plate if player == 0 else plates[player - 1]
		var entry: Dictionary = data[player]
		plate.get_node("Row/Face").texture = KIT.texture(portrait_path(str(entry.get("portrait", "lumo"))))
		plate.get_node("Row/Text/Name").text = str(entry.get("name", ""))
		plate.get_node("Row/Text/Info").text = str(entry.get("info", ""))
		var extra: Label = plate.get_node("Row/Text/Extra")
		extra.text = str(entry.get("extra", ""))
		extra.visible = not extra.text.is_empty()
		_fit_plate(plate, dp(150) if player == 0 else dp(118))
		_style_plate(plate, bool(entry.get("active", false)))
		plate.disabled = not bool(entry.get("target", false))
		plate.mouse_filter = Control.MOUSE_FILTER_STOP if bool(entry.get("target", false)) else Control.MOUSE_FILTER_IGNORE
	_place_fixed()


## Setzt ein Namensschild an einen Bildpunkt (über dem Kopf der Figur).
func place_plate(player: int, at: Vector2) -> void:
	if player <= 0 or player - 1 >= plates.size():
		return
	var plate := plates[player - 1]
	var local := at - safe.global_position
	var extent := plate.size
	var target := Vector2(local.x - extent.x * 0.5, local.y - extent.y)
	target.x = clampf(target.x, dp(6), maxf(dp(6), safe.size.x - extent.x - dp(6)))
	var limit := _top_limit(target.x, extent.x)
	if limit > target.y + 0.5:
		# Über dem Kopf ist kein Platz: das Schild steht neben dem Kopf – außen,
		# oder auf der anderen Seite, wenn dort schon ein anderes Schild steht.
		var left := local.x < safe.size.x * 0.5
		var chosen := Vector2.ZERO
		for attempt: bool in [left, not left]:
			var beside := Vector2(local.x - extent.x - dp(34) if attempt else local.x + dp(34), local.y + dp(4))
			beside.x = clampf(beside.x, dp(6), maxf(dp(6), safe.size.x - extent.x - dp(6)))
			beside.y = clampf(beside.y, _top_limit(beside.x, extent.x), maxf(dp(6), safe.size.y - extent.y - dp(6)))
			if attempt == left:
				chosen = beside
			if not _hits_other_plate(plate, Rect2(beside, extent)):
				chosen = beside
				break
		plate.position = chosen
		return
	target.y = clampf(target.y, limit, maxf(dp(6), safe.size.y - extent.y - dp(6)))
	plate.position = target


## Trifft dieses Rechteck ein anderes sichtbares Namensschild?
func _hits_other_plate(own: Button, rect: Rect2) -> bool:
	for other: Button in plates:
		if other != own and other.visible and Rect2(other.position, other.size).grow(dp(4)).intersects(rect):
			return true
	return false


## Oberste freie Höhe für ein Schild in diesem Streifen: unter Kopfzeile und Trumpf-Hinweis.
func _top_limit(x: float, width: float) -> float:
	var limit := dp(6)
	var blockers: Array[Control] = [trump_chip]
	if is_instance_valid(top_bar) and top_bar.visible:
		for child: Node in top_bar.get_children():
			if child is Control and child.visible and not child.name.begins_with("Gap"):
				blockers.append(child)
	for blocker: Control in blockers:
		if not is_instance_valid(blocker) or not blocker.is_visible_in_tree():
			continue
		var rect := Rect2(blocker.global_position - safe.global_position, blocker.size)
		if x < rect.end.x + dp(4) and x + width > rect.position.x - dp(4):
			limit = maxf(limit, rect.end.y + dp(6))
	return limit


## Schilder, die sich berühren, rücken seitlich auseinander.
func spread_plates() -> void:
	var shown: Array[Button] = []
	for plate: Button in plates:
		if plate.visible:
			shown.append(plate)
	shown.sort_custom(func(a: Button, b: Button) -> bool: return a.position.x < b.position.x)
	for _pass in range(3):
		for index in range(shown.size() - 1):
			var a := shown[index]
			var b := shown[index + 1]
			var ra := Rect2(a.position, a.size).grow(dp(3))
			var rb := Rect2(b.position, b.size).grow(dp(3))
			if not ra.intersects(rb):
				continue
			var overlap := ra.end.x - rb.position.x
			a.position.x = maxf(dp(6), a.position.x - overlap * 0.5)
			b.position.x = minf(safe.size.x - b.size.x - dp(6), a.position.x + a.size.x + dp(6))
			# Steht b schon an der Kante, rückt a den Rest nach links.
			var rest := a.position.x + a.size.x + dp(6) - b.position.x
			if rest > 0.0:
				a.position.x = maxf(dp(6), a.position.x - rest)
			a.position.y = maxf(a.position.y, _top_limit(a.position.x, a.size.x))
			b.position.y = maxf(b.position.y, _top_limit(b.position.x, b.size.x))
	# On narrow phones three full-width nameplates can exceed the available row.
	# Stack any remaining intersecting plate below its already placed neighbours.
	for index in range(1, shown.size()):
		var plate := shown[index]
		for _pass in range(index):
			for placed in shown.slice(0, index):
				var occupied := Rect2(placed.position, placed.size).grow(dp(2))
				if occupied.intersects(Rect2(plate.position, plate.size)):
					plate.position.y = minf(occupied.end.y + dp(2), safe.size.y - plate.size.y - dp(6))


## Untere Zone: Höhe der eigenen Hand in Bildpunkten (vom Tisch gesetzt).
var hand_height := 160.0


## Breite der Seitenspalten im flachen Querformat (Bildpunkte).
func side_width() -> float:
	return dp(172) if side else 0.0


func _place_fixed() -> void:
	if not is_instance_valid(safe):
		return
	var area := safe.size
	if area.x <= 0.0:
		area = size
	if is_instance_valid(trump_chip):
		trump_chip.size = trump_chip.get_combined_minimum_size()
		trump_chip.position = Vector2(area.x - trump_chip.size.x - dp(10), top_bar.offset_bottom + dp(8))
	if side:
		_place_side(area)
		return
	var above_hand := area.y - hand_height - dp(8)
	if is_instance_valid(me_plate):
		me_plate.size = me_plate.custom_minimum_size
		me_plate.position = Vector2(dp(8), above_hand - me_plate.size.y)
	if is_instance_valid(action_button):
		action_button.size = action_button.get_combined_minimum_size()
		action_button.position = Vector2(area.x - action_button.size.x - dp(10), above_hand - action_button.size.y)
	if is_instance_valid(hint_panel):
		var left := dp(8) + (me_plate.size.x + dp(8) if is_instance_valid(me_plate) else 0.0)
		var right := area.x - dp(10) - (action_button.size.x + dp(8) if action_button.visible else 0.0)
		var width := maxf(dp(120), right - left)
		hint_panel.custom_minimum_size = Vector2(width, dp(52))
		hint_panel.size = Vector2(width, 0)
		var height := maxf(dp(52), hint_panel.get_combined_minimum_size().y)
		hint_panel.size = Vector2(width, height)
		hint_panel.position = Vector2(left, above_hand - height)


## Querformat: Die Tischmitte bleibt frei. Links unten steht das eigene Schild,
## rechts unten Hinweis und Aktionsknopf, dazwischen die Hand.
func _place_side(area: Vector2) -> void:
	var column := side_width()
	var bottom := area.y - dp(8)
	if is_instance_valid(me_plate):
		me_plate.size = me_plate.custom_minimum_size
		me_plate.position = Vector2(dp(8), bottom - me_plate.size.y)
	var hint_top := bottom
	if is_instance_valid(hint_panel):
		hint_panel.custom_minimum_size = Vector2(column, dp(52))
		hint_panel.size = Vector2(column, 0)
		var height := maxf(dp(52), hint_panel.get_combined_minimum_size().y)
		hint_panel.size = Vector2(column, height)
		hint_panel.position = Vector2(area.x - column - dp(8), bottom - height)
		if hint_panel.visible:
			hint_top = hint_panel.position.y
	if is_instance_valid(action_button):
		action_button.size = Vector2(column, action_button.get_combined_minimum_size().y)
		action_button.position = Vector2(area.x - column - dp(8), hint_top - dp(8) - action_button.size.y)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_place_fixed.call_deferred()


# ------------------------------------------------------------------- Tafeln


func _open(kind: String, dim: float) -> VBoxContainer:
	close_overlay(false)
	overlay_kind = kind
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	var shade := ColorRect.new()
	shade.name = "Shade"
	shade.color = Color(0.01, 0.03, 0.12, dim)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.offset_left = -4000
	shade.offset_top = -4000
	shade.offset_right = 4000
	shade.offset_bottom = 4000
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.add_child(shade)
	var area := safe.size if safe.size.x > 0 else size
	var panel := KIT.panel("panel_glass_navy.webp", density, 16.0)
	panel.name = "Panel"
	var width := minf(area.x - dp(24), dp(430 if not (wide or compact) else 560))
	overlay.add_child(panel)
	var frame := VBoxContainer.new()
	frame.name = "Frame"
	frame.add_theme_constant_override("separation", int(dp(8)))
	panel.add_child(frame)
	var scroll := ScrollContainer.new()
	scroll.name = "Scroll"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	frame.add_child(scroll)
	var column := VBoxContainer.new()
	column.name = "Column"
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", int(dp(6 if compact else 10)))
	scroll.add_child(column)
	# Knöpfe stehen fest unter dem Rollbereich und bleiben immer erreichbar.
	var footer := GridContainer.new()
	footer.name = "Footer"
	footer.columns = 1
	footer.add_theme_constant_override("h_separation", int(dp(8)))
	footer.add_theme_constant_override("v_separation", int(dp(6 if compact else 8)))
	frame.add_child(footer)
	panel.set_meta("width", width)
	panel.set_meta("max_height", area.y - dp(20))
	hint_panel.hide()
	action_button.hide()
	for plate: Button in plates:
		plate.hide()
	me_plate.hide()
	_fit_panel.call_deferred()
	return column


func _footer(columns: int = 1) -> GridContainer:
	var footer: GridContainer = overlay.get_node("Panel/Frame/Footer")
	footer.columns = columns
	return footer


## Knopfzeile unter der Tafel: Hauptknopf groß, Nebenknöpfe nebeneinander.
## Auf breiten oder flachen Bildschirmen steht alles in einer Zeile.
func _actions(primary: Array, secondary: Array) -> void:
	var footer := _footer(1)
	var one_row := compact or wide
	var row: HBoxContainer = null
	if one_row or not secondary.is_empty():
		row = HBoxContainer.new()
		row.add_theme_constant_override("separation", int(dp(8)))
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if one_row:
		footer.add_child(row)
		for entry: Array in secondary:
			_button(row, str(entry[1]), "blue", str(entry[0]), entry[2] if entry.size() > 2 else {})
		_button(row, str(primary[1]), str(primary[3]) if primary.size() > 3 else "gold", str(primary[0]), primary[2] if primary.size() > 2 else {})
		return
	_button(footer, str(primary[1]), str(primary[3]) if primary.size() > 3 else "gold", str(primary[0]), primary[2] if primary.size() > 2 else {})
	if row != null:
		footer.add_child(row)
		for entry: Array in secondary:
			var node := _button(row, str(entry[1]), "blue", str(entry[0]), entry[2] if entry.size() > 2 else {})
			node.add_theme_font_size_override("font_size", int(roundf(16 * density)))
			node.custom_minimum_size.x = dp(72)
			node.clip_text = true


func _fit_panel() -> void:
	if not is_instance_valid(overlay) or not overlay.has_node("Panel"):
		return
	var panel: PanelContainer = overlay.get_node("Panel")
	var scroll: ScrollContainer = panel.get_node("Frame/Scroll")
	var column: VBoxContainer = scroll.get_node("Column")
	var footer: GridContainer = panel.get_node("Frame/Footer")
	var area := safe.size if safe.size.x > 0 else size
	var width: float = panel.get_meta("width")
	var inner := width - dp(32)
	scroll.custom_minimum_size = Vector2(inner, 0)
	column.custom_minimum_size = Vector2(inner, 0)
	var fixed := footer.get_combined_minimum_size().y + dp(32 + 8)
	var wanted := column.get_combined_minimum_size().y
	var room := maxf(dp(40), float(panel.get_meta("max_height")) - fixed)
	scroll.custom_minimum_size = Vector2(inner, minf(wanted, room))
	panel.size = Vector2(width, 0)
	panel.size = Vector2(width, panel.get_combined_minimum_size().y)
	panel.position = ((area - panel.size) * 0.5).round()
	# Umbrechende Texte kennen ihre Höhe erst nach dem ersten Layout: einmal nachmessen.
	if not panel.has_meta("measured"):
		panel.set_meta("measured", true)
		await get_tree().process_frame
		_fit_panel()


func close_overlay(restore: bool = true) -> void:
	if not is_instance_valid(overlay):
		return
	for child: Node in overlay.get_children():
		_retire(child)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay_kind = ""
	if restore:
		_overlay_state.clear()
		set_hint(_hint_text)
		set_action(_action_text)
		set_plates(_plate_data)


func _reopen_overlay() -> void:
	var state := _overlay_state.duplicate(true)
	_overlay_fresh = false
	_reopen_kind(state)
	_overlay_fresh = true


func _lively() -> bool:
	return _overlay_fresh and not reduced_motion


func _reopen_kind(state: Dictionary) -> void:
	match str(state.get("kind", "")):
		"select":
			show_select(state.data)
		"setup":
			show_setup(state.data)
		"pause":
			show_pause(state.data)
		"rules":
			show_rules(state.data)
		"round":
			show_round(state.data)
		"final":
			show_final(state.data)
		"confirm":
			show_confirm(state.data)


func _emit(id: String, payload: Dictionary = {}) -> Callable:
	return func() -> void: chosen.emit(id, payload)


func _heading(column: VBoxContainer, text: String, size: float = 26.0, color: Color = KIT.GOLD) -> Label:
	var node := KIT.label(text, size, density, color, true)
	node.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	node.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(node)
	return node


func _text(column: VBoxContainer, text: String, size: float = 15.0, color: Color = KIT.WHITE) -> Label:
	var node := KIT.wrapped(text, size, density, color)
	node.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(node)
	return node


func _button(column: Container, text: String, kind: String, id: String, payload: Dictionary = {}) -> Button:
	var node := KIT.button(text, kind, density, 96.0, 18.0)
	node.name = "Button_" + id
	node.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	node.pressed.connect(_emit(id, payload))
	column.add_child(node)
	return node


## Auswahl der drei Spiele. data: games [{id,title,text,resume,cards}], stars.
func show_select(data: Dictionary) -> void:
	_overlay_state = {"kind": "select", "data": data}
	close_overlay(false)
	overlay_kind = "select"
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	var shade := ColorRect.new()
	shade.color = Color(0.01, 0.03, 0.13, 0.42)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.offset_left = -4000
	shade.offset_top = -4000
	shade.offset_right = 4000
	shade.offset_bottom = 4000
	overlay.add_child(shade)
	hint_panel.hide()
	action_button.hide()
	me_plate.hide()
	for plate: Button in plates:
		plate.hide()
	top_bar.hide()
	trump_chip.hide()
	var area := safe.size if safe.size.x > 0 else size
	var column := VBoxContainer.new()
	column.name = "Select"
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	column.offset_left = dp(14)
	column.offset_right = -dp(14)
	column.offset_top = dp(10)
	column.offset_bottom = -dp(10)
	column.add_theme_constant_override("separation", int(dp(8 if compact else 12)))
	overlay.add_child(column)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", int(dp(8)))
	column.add_child(head)
	var back := KIT.button("Zurück", "blue", density, 104.0, 17.0)
	back.name = "Button_leave"
	back.pressed.connect(_emit("leave"))
	head.add_child(back)
	var titles := VBoxContainer.new()
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titles.alignment = BoxContainer.ALIGNMENT_CENTER
	titles.add_theme_constant_override("separation", -int(dp(3)))
	head.add_child(titles)
	# Auf schmalen Handys (360 dp) verkleinern sich Titel und Unterzeile, statt die
	# Sternenanzeige und die Kacheln aus dem Bild zu schieben.
	var game_count: int = data.get("games", []).size()
	var counts := {2: "Zwei", 3: "Drei", 4: "Vier", 5: "Fünf", 6: "Sechs", 7: "Sieben", 8: "Acht"}
	for entry: Array in [["Lumo Karten", 26.0 if not compact else 22.0, KIT.GOLD, true],
			["%s Spiele am Sternentisch" % counts.get(game_count, str(game_count)), 13.0, KIT.CYAN, false]]:
		var line := FitLabel.new()
		line.text = entry[0]
		line.base_size = roundf(float(entry[1]) * density)
		line.add_theme_font_override("font", KIT.THEME.HEADING if entry[3] else KIT.THEME.BODY)
		line.add_theme_font_size_override("font_size", int(line.base_size))
		line.add_theme_color_override("font_color", entry[2])
		line.add_theme_color_override("font_shadow_color", Color(0.0, 0.03, 0.12, 0.75))
		line.add_theme_constant_override("shadow_offset_y", maxi(1, int(density)))
		line.add_theme_constant_override("shadow_outline_size", maxi(1, int(2 * density)))
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		titles.add_child(line)
	var stars := KIT.panel("row_stat.webp", density, 8.0)
	head.add_child(stars)
	var star_row := HBoxContainer.new()
	star_row.add_theme_constant_override("separation", int(dp(4)))
	stars.add_child(star_row)
	star_row.add_child(KIT.picture(ICONS + "icon_star_gold.webp", 26, density))
	star_row.add_child(KIT.label(str(int(data.get("stars", 0))), 17, density, KIT.GOLD, true))
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	gap.size_flags_stretch_ratio = 0.12 if compact else 0.6
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(gap)
	var tiles := GridContainer.new()
	tiles.name = "Tiles"
	tiles.columns = 2 if area.x / density >= 570.0 else 1
	tiles.add_theme_constant_override("h_separation", int(dp(8)))
	tiles.add_theme_constant_override("v_separation", int(dp(8)))
	tiles.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tiles.size_flags_stretch_ratio = 2.3
	column.add_child(tiles)
	var order := 0
	for game: Dictionary in data.get("games", []):
		var tile := _tile(game, tiles.columns == 2 and area.y / density > 540.0, order)
		tiles.add_child(tile)
		if _lively():
			# Nur die Deckkraft bewegt sich; Lage und Größe gehören dem Raster.
			tile.modulate.a = 0.0
			var fade := tile.create_tween()
			fade.tween_interval(0.05 + 0.07 * order)
			fade.tween_property(tile, "modulate:a", 1.0, 0.24).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		order += 1


func _tile(game: Dictionary, sideways: bool, order: int = 0) -> Button:
	var tile := Button.new()
	tile.name = "Tile_" + str(game.id)
	tile.focus_mode = Control.FOCUS_ALL
	tile.clip_contents = true
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tile.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tile.custom_minimum_size = Vector2(120, 76 if compact else 85) * density
	var accent: Color = TILE_COLORS[game.id]
	var face := accent.darkened(0.54)
	var box := KIT.surface(face, accent.lightened(.2), density, 8.0)
	box.border_width_left = roundi(dp(4))
	tile.add_theme_stylebox_override("normal", box)
	tile.add_theme_stylebox_override("hover", KIT.surface(face.lightened(.08), accent, density, 8.0))
	tile.add_theme_stylebox_override("focus", KIT.surface(face, KIT.GOLD, density, 8.0))
	tile.add_theme_stylebox_override("pressed", KIT.surface(face.darkened(.12), accent, density, 8.0))
	tile.pressed.connect(_emit("game", {"game": str(game.id)}))
	var backdrop := ColorRect.new()
	backdrop.name = "Backdrop"
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var rim := float(maxi(1, roundi(density)))
	backdrop.offset_left = roundi(dp(4))
	backdrop.offset_top = rim
	backdrop.offset_right = -rim
	backdrop.offset_bottom = -rim
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var look := ShaderMaterial.new()
	look.shader = TILE_SHADER
	look.set_shader_parameter("accent", accent)
	look.set_shader_parameter("corner_px", dp(12))
	look.set_shader_parameter("phase", float(order) * 0.23)
	look.set_shader_parameter("motion", 0.0 if reduced_motion else 1.0)
	backdrop.material = look
	tile.add_child(backdrop)
	tile.mouse_entered.connect(func(): look.set_shader_parameter("lift", 1.0))
	tile.mouse_exited.connect(func(): look.set_shader_parameter("lift", 0.0))
	tile.button_down.connect(func(): look.set_shader_parameter("lift", -0.6))
	tile.button_up.connect(func(): look.set_shader_parameter("lift", 0.0))
	# Nebeneinander stehende Kacheln: Fächer oben, Text darunter.
	# Untereinander (Hochformat): Fächer links, Text rechts.
	var body: BoxContainer = VBoxContainer.new() if sideways else HBoxContainer.new()
	body.name = "Body"
	body.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	body.offset_left = dp(14)
	body.offset_right = -dp(14)
	body.offset_top = dp(10)
	body.offset_bottom = -dp(12)
	body.add_theme_constant_override("separation", int(dp(6 if sideways else 12)))
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.add_child(body)
	var fan := CardFan.new()
	fan.name = "Fan"
	fan.cards = game.get("cards", [])
	fan.lively = not reduced_motion
	fan.beat = float(order) * 0.9
	fan.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if sideways:
		fan.custom_minimum_size = Vector2(0, 56) * density
		fan.size_flags_vertical = Control.SIZE_EXPAND_FILL
		fan.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	else:
		fan.custom_minimum_size = Vector2(78 if compact else 96, 48 if compact else 60) * density
		fan.size_flags_vertical = Control.SIZE_EXPAND_FILL
		fan.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fan.size_flags_stretch_ratio = 0.72
	body.add_child(fan)
	# Der Lichtschein der Kachel sitzt hinter dem Fächer und folgt jeder Größenänderung.
	var place_glow := func() -> void:
		if not is_instance_valid(backdrop) or not is_instance_valid(fan):
			return
		look.set_shader_parameter("size_px", backdrop.size)
		look.set_shader_parameter("glow_px", fan.global_position + fan.size * 0.5 - backdrop.global_position)
	backdrop.resized.connect(place_glow)
	fan.resized.connect(place_glow)
	var text := VBoxContainer.new()
	text.name = "Text"
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.alignment = BoxContainer.ALIGNMENT_CENTER
	text.add_theme_constant_override("separation", int(dp(2)))
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(text)
	# Der Titel steht immer in einer Zeile; wird es eng, wird die Schrift kleiner.
	var name_label := FitLabel.new()
	name_label.name = "Title"
	name_label.text = str(game.title)
	name_label.base_size = roundf((22.0 if not compact else 19.0) * density)
	name_label.add_theme_font_override("font", KIT.THEME.HEADING)
	name_label.add_theme_font_size_override("font_size", int(name_label.base_size))
	name_label.add_theme_color_override("font_color", KIT.WHITE)
	name_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.03, 0.12, 0.75))
	name_label.add_theme_constant_override("shadow_offset_y", int(dp(2)))
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if sideways else HORIZONTAL_ALIGNMENT_LEFT
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text.add_child(name_label)
	if not compact:
		var about := KIT.wrapped(str(game.text), 13.5, density, Color("eaf4ff"))
		about.name = "About"
		about.horizontal_alignment = name_label.horizontal_alignment
		text.add_child(about)
	var resume: String = str(game.get("resume", ""))
	var status := KIT.label(resume if not resume.is_empty() else str(game.get("skill", "")), 13.0, density,
		KIT.GOLD if not resume.is_empty() else Color("dff8ff"), true)
	status.name = "Status"
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.horizontal_alignment = name_label.horizontal_alignment
	text.add_child(status)
	tile.resized.connect(_fit_tile.bind(tile))
	return tile


## Wird eine Kachel zu niedrig, entfällt zuerst die lange Beschreibung –
## Titel, Fächer und Unterzeile bleiben immer ganz in der Kachel.
func _fit_tile(tile: Button) -> void:
	if not is_instance_valid(tile) or not tile.get_parent() is Container:
		return
	# Alle Kacheln zeigen die Beschreibung – oder keine: ein ruhiges, gleiches Bild.
	var tiles: Array[Button] = []
	for child: Node in tile.get_parent().get_children():
		if child is Button and child.has_node("Body/Text/About"):
			tiles.append(child)
	var all_fit := true
	for each: Button in tiles:
		all_fit = all_fit and _about_fits(each)
	for each: Button in tiles:
		each.get_node("Body/Text/About").visible = all_fit


func _about_fits(tile: Button) -> bool:
	var body: BoxContainer = tile.get_node("Body")
	var about: Label = tile.get_node("Body/Text/About")
	var fan: Control = tile.get_node("Body/Fan")
	var inner := tile.size - Vector2(dp(28), dp(22))
	# Breite der Textspalte aus der Kachel selbst – unabhängig vom letzten Layout.
	var width := inner.x
	if body is HBoxContainer:
		width = (inner.x - dp(12)) / (1.0 + fan.size_flags_stretch_ratio)
	var font := about.get_theme_font("font")
	var font_size := about.get_theme_font_size("font_size")
	var about_height := font.get_multiline_string_size(about.text, HORIZONTAL_ALIGNMENT_LEFT, maxf(1.0, width), font_size).y
	var title_label: Control = tile.get_node("Body/Text/Title")
	var status_label: Control = tile.get_node("Body/Text/Status")
	var needed: float = about_height + title_label.get_combined_minimum_size().y
	needed += status_label.get_combined_minimum_size().y + dp(6)
	if body is VBoxContainer:
		needed += fan.custom_minimum_size.y + dp(6)
	return needed <= inner.y


## Einstellungen vor der Partie. data: game, title, text, players, difficulty,
## rounds, resume (Text oder "").
func show_setup(data: Dictionary) -> void:
	_overlay_state = {"kind": "setup", "data": data}
	var column := _open("setup", 0.5)
	top_bar.hide()
	_heading(column, str(data.title), 24.0 if not compact else 20.0)
	if not compact:
		_text(column, str(data.text), 14.0, Color("d5e6ff"))
	if not str(data.get("resume", "")).is_empty():
		_button(column, str(data.resume), "gold", "resume", {"game": data.game})
	for row: Array in [
		["Mitspieler", "players", [[2, "1"], [3, "2"], [4, "3"]]],
		["Stärke", "difficulty", [[0, "Leicht"], [1, "Mittel"], [2, "Schwer"]]],
		["Runden", "rounds", [[1, "1"], [3, "3"], [5, "5"]]],
	]:
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", int(dp(6)))
		column.add_child(line)
		var caption := KIT.label(str(row[0]), 15, density, KIT.CYAN, true)
		caption.custom_minimum_size.x = dp(96)
		line.add_child(caption)
		for option: Array in row[2]:
			var selected := int(data.get(row[1], -1)) == int(option[0])
			var pick := KIT.choice(str(option[1]), selected, density, 56.0)
			pick.name = "Pick_%s_%d" % [row[1], option[0]]
			pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			pick.pressed.connect(_emit("pref", {"key": row[1], "value": int(option[0])}))
			line.add_child(pick)
	var has_resume := not str(data.get("resume", "")).is_empty()
	_actions(["start", "Neue Partie" if has_resume else "Los geht's!", {"game": data.game}, "blue" if has_resume else "gold"],
		[["back", "Zurück"], ["intro", "So geht's", {"game": data.game}]])


func show_pause(data: Dictionary) -> void:
	_overlay_state = {"kind": "pause", "data": data}
	var column := _open("pause", 0.6)
	_heading(column, "Pause")
	_text(column, str(data.get("text", "Deine Partie wartet auf dich.")), 14.0, Color("d5e6ff"))
	var foot := _footer(2 if compact else 1)
	_button(foot, "Weiterspielen", "gold", "continue")
	_button(foot, "Regeln", "blue", "rules")
	_button(foot, "Neu starten", "blue", "restart")
	_button(foot, "Beenden", "blue", "quit")


## data: title, lines (Array[String]), back (id des Rück-Knopfs).
func show_rules(data: Dictionary) -> void:
	_overlay_state = {"kind": "rules", "data": data}
	var column := _open("rules", 0.6)
	_heading(column, "So geht " + str(data.title), 22.0)
	var number := 1
	for line: String in data.get("lines", []):
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", int(dp(8)))
		column.add_child(row)
		var badge := KIT.label(str(number), 17, density, KIT.GOLD, true)
		badge.custom_minimum_size.x = dp(22)
		badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		row.add_child(badge)
		row.add_child(KIT.wrapped(line, 14.5, density))
		number += 1
	_button(_footer(1), "Verstanden", "gold", str(data.get("back", "rules_done")))


## data: text, yes (id), no (id), yes_text, no_text.
func show_confirm(data: Dictionary) -> void:
	_overlay_state = {"kind": "confirm", "data": data}
	var column := _open("confirm", 0.6)
	_heading(column, str(data.get("title", "Sicher?")), 22.0)
	_text(column, str(data.text))
	var foot := _footer(2 if compact else 1)
	_button(foot, str(data.get("yes_text", "Ja")), "gold", str(data.yes))
	_button(foot, str(data.get("no_text", "Nein")), "blue", str(data.no))


func _score_rows(column: VBoxContainer, rows: Array) -> void:
	var order := 0
	for row: Dictionary in rows:
		var line := KIT.panel("plate_nav_active.webp" if bool(row.get("winner", false)) else "row_stat.webp", density, 8.0 if not compact else 4.0)
		column.add_child(line)
		var wait := 0.16 + 0.13 * order
		order += 1
		if _lively():
			# Zeile für Zeile erscheint die Wertung; die Lage gehört dem Fenster.
			line.modulate.a = 0.0
			var fade := line.create_tween()
			fade.tween_interval(wait)
			fade.tween_property(line, "modulate:a", 1.0, 0.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		var items := HBoxContainer.new()
		items.add_theme_constant_override("separation", int(dp(8)))
		line.add_child(items)
		items.add_child(KIT.picture(portrait_path(str(row.portrait)), 40 if not compact else 30, density))
		var names := VBoxContainer.new()
		names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		names.add_theme_constant_override("separation", -int(dp(2)))
		items.add_child(names)
		names.add_child(KIT.label(str(row.name), 16, density, KIT.WHITE, true))
		names.add_child(KIT.label(str(row.detail), 12.5, density, KIT.CYAN))
		if bool(row.get("winner", false)):
			var crown := KIT.picture(ICONS + "icon_crown.webp", 30, density)
			items.add_child(crown)
			if _lively():
				_pop(crown, wait + 0.28)
		var points := KIT.label(str(row.points), 20, density, KIT.GOLD, true)
		points.custom_minimum_size.x = dp(54)
		points.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		items.add_child(points)
		if _lively():
			_count_up(points, str(row.points), wait + 0.12)


## Setzt ein Bild mit einem kleinen Hüpfer ein (nur Größe, keine Lage). Container
## setzen die Größe ihrer Kinder beim Sortieren zurück; deshalb wartet das Bild
## unsichtbar und der Hüpfer beginnt ausdrücklich bei null.
func _pop(node: Control, wait: float) -> void:
	node.modulate.a = 0.0
	node.resized.connect(func(): node.pivot_offset = node.size * 0.5)
	node.pivot_offset = node.custom_minimum_size * 0.5
	var hop := node.create_tween()
	hop.tween_interval(wait)
	hop.tween_callback(func() -> void: node.modulate.a = 1.0)
	hop.tween_property(node, "scale", Vector2.ONE, 0.34).from(Vector2.ZERO).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Lässt eine Punktzahl hochzählen. Der Endtext steht am Schluss unverändert da;
## Texte ohne Zahl bleiben, wie sie sind.
func _count_up(label: Label, final: String, wait: float) -> void:
	var sign := "+" if final.begins_with("+") else ""
	var digits := final.trim_prefix("+")
	if not digits.is_valid_int() or int(digits) <= 0:
		return
	var target := int(digits)
	label.text = sign + "0"
	var run := label.create_tween()
	run.tween_interval(wait)
	run.tween_method(func(value: float) -> void: label.text = sign + str(int(round(value))), 0.0, float(target),
		clampf(0.25 + 0.03 * target, 0.3, 0.9)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	run.tween_callback(func() -> void: label.text = final)


## Rundenwertung. data: title, text, rows, next_text.
func show_round(data: Dictionary) -> void:
	_overlay_state = {"kind": "round", "data": data}
	var column := _open("round", 0.5)
	_heading(column, str(data.title), 24.0)
	_text(column, str(data.text), 14.0, Color("d5e6ff"))
	_score_rows(column, data.rows)
	_button(_footer(1), str(data.get("next_text", "Nächste Runde")), "gold", "next_round")


## Endstand. data: title, text, place, rows, stars, saved.
func show_final(data: Dictionary) -> void:
	_overlay_state = {"kind": "final", "data": data}
	var column := _open("final", 0.55)
	var place := clampi(int(data.get("place", 1)), 1, 4)
	var badge_file := "badge_place_%d.webp" % place if place <= 3 else "badge_place_other.webp"
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", int(dp(10)))
	head.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(head)
	var badge := KIT.picture(ICONS + badge_file, 84 if not compact else 56, density)
	head.add_child(badge)
	if _lively():
		_pop(badge, 0.05)
		var rain := StarRain.new()
		rain.name = "StarRain"
		rain.amount = [46, 26, 16, 8][place - 1]
		rain.unit = density
		rain.star = KIT.texture(ICONS + "icon_star_gold.webp")
		rain.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		rain.mouse_filter = Control.MOUSE_FILTER_IGNORE
		overlay.add_child(rain)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	head.add_child(words)
	_heading(words, str(data.title), 24.0 if not compact else 20.0).horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	if not compact:
		_text(words, str(data.text), 14.0, Color("d5e6ff")).horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_score_rows(column, data.rows)
	var reward := HBoxContainer.new()
	reward.alignment = BoxContainer.ALIGNMENT_CENTER
	reward.add_theme_constant_override("separation", int(dp(6)))
	column.add_child(reward)
	reward.add_child(KIT.picture(ICONS + "icon_star_gold.webp", 34, density))
	reward.add_child(KIT.label(str(data.get("reward", "")), 18, density, KIT.GOLD, true))
	if not str(data.get("warning", "")).is_empty():
		_text(column, str(data.warning), 13.0, Color("ffb39a"))
	_actions(["again", "Nochmal spielen"], [["leave", "Spielewelt"], ["menu", "Anderes Spiel"]])


func show_top(value: bool) -> void:
	if is_instance_valid(top_bar):
		top_bar.visible = value


# ---------------------------------------------------------------- Einführung


## Lumos Sprechblase. buttons: [[id, Text, "gold"|"blue"], ...]
func show_bubble(text: String, buttons: Array, anchor: Vector2 = Vector2.ZERO) -> void:
	hide_bubble()
	_bubble_state = {"text": text, "buttons": buttons, "anchor": anchor}
	bubble = KIT.panel("plate_feature_navy.webp", density, 14.0)
	bubble.name = "Bubble"
	safe.add_child(bubble)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", int(dp(8)))
	bubble.add_child(column)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", int(dp(8)))
	column.add_child(head)
	head.add_child(KIT.picture(PORTRAITS % "lumo", 46, density))
	var words := KIT.wrapped(text, 15.5 if not compact else 14.0, density)
	head.add_child(words)
	if not buttons.is_empty():
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", int(dp(8)))
		column.add_child(row)
		for entry: Array in buttons:
			var node := KIT.button(str(entry[1]), str(entry[2]), density, 96.0, 17.0)
			node.name = "Button_" + str(entry[0])
			node.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			node.pressed.connect(_emit(str(entry[0])))
			row.add_child(node)
	var area := safe.size if safe.size.x > 0 else size
	var width := minf(area.x - dp(20), dp(400))
	bubble.custom_minimum_size = Vector2(width, 0)
	bubble.size = Vector2(width, 0)
	hint_panel.hide()
	me_plate.hide()
	_place_bubble.call_deferred()


func _place_bubble() -> void:
	if not is_instance_valid(bubble):
		return
	# Über der eigenen Hand: Tisch, Mitspieler und ihre Schilder bleiben frei.
	var area := safe.size if safe.size.x > 0 else size
	if side and is_instance_valid(top_bar) and top_bar.visible:
		# Flaches Querformat: oben zwischen Titel und Sternen – die Tischmitte und
		# die eigene Hand bleiben frei.
		var title: Control = top_bar.get_node("Title")
		var stars: Control = top_bar.get_node("Stars")
		var left_edge := title.position.x + title.size.x + top_bar.position.x + dp(8)
		var right_edge := stars.position.x + top_bar.position.x - dp(8)
		var room := right_edge - left_edge
		if room >= dp(300):
			bubble.custom_minimum_size.x = minf(room, dp(440))
			bubble.size = Vector2(bubble.custom_minimum_size.x, 0)
			bubble.size = Vector2(bubble.custom_minimum_size.x, bubble.get_combined_minimum_size().y)
			bubble.position = Vector2(left_edge + (room - bubble.size.x) * 0.5, dp(6))
			return
	bubble.size = Vector2(bubble.custom_minimum_size.x, bubble.get_combined_minimum_size().y)
	var bottom := area.y - hand_height - dp(8)
	var left := (area.x - bubble.size.x) * 0.5
	if compact:
		left = area.x - bubble.size.x - dp(10)
	bubble.position = Vector2(left, maxf(dp(70), bottom - bubble.size.y))


func hide_bubble() -> void:
	_bubble_state.clear()
	_retire(bubble)
	bubble = null
	set_hint(_hint_text)
	set_plates(_plate_data)


## Sichtbare Knöpfe (für Bedien- und Safe-Area-Prüfungen).
func visible_buttons() -> Array[Button]:
	var found: Array[Button] = []
	for node: Node in find_children("*", "Button", true, false):
		if node.is_visible_in_tree():
			found.append(node)
	return found


func find_button(id: String) -> Button:
	for node: Button in visible_buttons():
		if node.name == "Button_" + id or node.name == id:
			return node
	return null


## Kleiner Kartenfächer als Bild auf den Spielkacheln. Die Karten werden so
## groß gezeichnet, dass der ganze Fächer samt gedrehter Randkarten in die
## eigene Fläche passt – nichts ragt über die Kachel hinaus.
class CardFan:
	extends Control
	const SPREAD := 0.42
	const TURN := 0.24
	var cards: Array = []
	## Fächer "atmet": öffnet und schließt sich ganz leicht. Aus bei "Weniger Bewegung".
	var lively := false
	var beat := 0.0
	var _time := 0.0

	func _ready() -> void:
		set_process(lively)

	func _process(delta: float) -> void:
		_time += delta
		queue_redraw()

	func _notification(what: int) -> void:
		if what == NOTIFICATION_RESIZED:
			queue_redraw()

	func _draw() -> void:
		if cards.is_empty():
			return
		var count := cards.size()
		var outer := TURN * float(count - 1) * 0.5
		# Halbe Breite und Höhe des Fächers in Kartenhöhen (für die größte Öffnung gerechnet).
		var half_width := 0.711 * (SPREAD * float(count - 1) * 0.5 + 0.5 * cos(outer)) + sin(outer)
		var below := 0.711 * 0.5 * sin(outer)
		var card_height := minf(size.y / (1.0 + below) * 0.96, size.x / (2.0 * half_width) * 0.96)
		var card_width := card_height * 0.711
		var centre := Vector2(size.x * 0.5, size.y * 0.5 + card_height * (1.0 - below) * 0.5)
		# Atmen schließt den Fächer höchstens um 9 % – er wird nie breiter als berechnet.
		var open := 1.0
		if lively:
			open = 0.955 + 0.045 * sin(_time * 1.35 + beat)
		var shade := maxf(1.0, card_height * 0.035)
		for index in range(count):
			var offset := float(index) - float(count - 1) * 0.5
			var nod := sin(_time * 1.35 + beat + float(index) * 0.7) * card_height * 0.012 if lively else 0.0
			draw_set_transform(centre + Vector2(offset * card_width * SPREAD * open, nod), offset * TURN * open, Vector2.ONE)
			var rect := Rect2(-card_width * 0.5, -card_height, card_width, card_height)
			draw_rect(Rect2(rect.position + Vector2(shade * 0.6, shade * 1.4), rect.size), Color(0, 0, 0, 0.16))
			draw_rect(Rect2(rect.position + Vector2(shade * 0.3, shade * 0.7), rect.size), Color(0, 0, 0, 0.22))
			draw_texture_rect(ART.face_texture(int(cards[index])), rect, false)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Sternenregen über dem Endstand: fällt einmal durch das Bild und räumt sich selbst weg.
## Fängt keine Berührung ab und wird bei "Weniger Bewegung" gar nicht erst angelegt.
class StarRain:
	extends Control
	const LIFE := 3.4
	var amount := 30
	var unit := 1.0
	var star: Texture2D
	var _time := 0.0
	var _drops: Array = []

	func _ready() -> void:
		var random := RandomNumberGenerator.new()
		random.seed = 20261210
		for index in range(amount):
			_drops.append({
				"x": random.randf(), "delay": random.randf() * 1.3, "speed": random.randf_range(0.34, 0.6),
				"size": random.randf_range(12.0, 26.0), "sway": random.randf_range(8.0, 26.0),
				"turn": random.randf_range(-2.4, 2.4), "phase": random.randf() * TAU,
				"tint": [Color(1, 0.86, 0.3), Color(1, 1, 1), Color(0.55, 0.9, 1.0), Color(1, 0.62, 0.78)][index % 4],
			})

	func _process(delta: float) -> void:
		_time += delta
		if _time > LIFE:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		if star == null:
			return
		var fade := clampf((LIFE - _time) / 0.7, 0.0, 1.0)
		for drop: Dictionary in _drops:
			var age: float = _time - float(drop.delay)
			if age <= 0.0:
				continue
			var extent: float = float(drop.size) * unit
			var at := Vector2(float(drop.x) * size.x + sin(age * 2.2 + float(drop.phase)) * float(drop.sway) * unit,
				-extent + age * float(drop.speed) * (size.y + extent * 2.0))
			if at.y > size.y + extent:
				continue
			draw_set_transform(at, age * float(drop.turn), Vector2.ONE)
			var tint: Color = drop.tint
			tint.a = fade * 0.95
			draw_texture_rect(star, Rect2(Vector2(-extent, -extent) * 0.5, Vector2(extent, extent)), false, tint)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Einzeilige Beschriftung, die ihre Schrift verkleinert statt umzubrechen.
class FitLabel:
	extends Label
	var base_size := 20.0

	func _ready() -> void:
		clip_text = true
		autowrap_mode = TextServer.AUTOWRAP_OFF
		custom_minimum_size.y = base_size * 1.25

	func _notification(what: int) -> void:
		if what == NOTIFICATION_RESIZED:
			fit()

	func fit() -> void:
		var font := get_theme_font("font")
		if font == null or size.x <= 1.0:
			return
		var wanted := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, int(base_size)).x + 4.0
		var font_size := base_size
		if wanted > size.x:
			font_size = maxf(8.0, floorf(base_size * size.x / wanted))
		add_theme_font_size_override("font_size", int(font_size))

	## Passt der Titel in der aktuellen Schriftgröße ganz hinein?
	func fits() -> bool:
		var font := get_theme_font("font")
		var font_size := get_theme_font_size("font_size")
		return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x <= size.x + 0.5
