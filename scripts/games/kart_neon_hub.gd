extends Control
## LUMO Kart Hauptmenü: Live-Kart, gewählte Strecke und klarer Rennstart.
## Jede Kachel führt in eine echte Szene/Route von kart_island.gd. Keine vorgetäuschten Werte:
## Stufe, Sternenpfad und Belohnungen werden aus echten Sternen und echten Freischalt-Schwellen
## berechnet; das Wochen-Abenteuer ist eine feste Offline-Rotation über vorhandene Strecken.
signal mode_selected(mode_id: String)
signal quick_start
signal open_settings
signal return_to_games
signal stage_region_changed(region: Rect2)
signal preview_rotate_requested(radians: float)

const THEME = preload("res://scripts/games/kart_ui_theme.gd")
const CATALOG = preload("res://scripts/games/kart_catalog.gd")
const WORDMARK = preload("res://scripts/games/kart_wordmark.gd")
const TILE = preload("res://scripts/games/kart_neon_tile.gd")
const POSTCARD = preload("res://scripts/games/kart_mode_postcard.gd")
const PLAYER_CARD = preload("res://scripts/games/kart_neon_player_card.gd")
const SEASON_BAR = preload("res://scripts/games/kart_neon_season_bar.gd")
const PATH = preload("res://scripts/games/kart_star_path.gd")
const ADAPTIVE_LAYOUT = preload("res://scripts/games/kart_neon_layout.gd")
const KIT = preload("res://scripts/games/kart_ui3d.gd")
const ICONS = preload("res://scripts/games/kart_neon_icons.gd")
## Bebilderte Fenster: Sternen-Cup mit Strecken, Belohnungen und Sternenpfad als Karten.
const OVERLAYS = preload("res://scripts/games/kart_neon_overlays.gd")
const POLISH = preload("res://scripts/games/kart_neon_polish.gd")
## Kit-Icon je Rennart des Katalogs (Overlay "Rennarten").
const RACE_KIND_ICONS := {"race": "icon_flag", "cup": "icon_trophy", "time_trial": "icon_stopwatch",
	"training": "icon_route", "arena": "icon_star_crystal", "parcours": "icon_chevrons"}
const MODE_GOALS := {
	"race": "Fünf Karts überholen", "cup": "Punkte sammeln", "time_trial": "Gegen deinen Geist",
	"training": "Lenken und driften", "arena": "Kristalle sammeln", "parcours": "Fahren und springen",
}
# One deliberately warm CTA. The course photo and secondary modes stay in cool ink.
class PrimaryRaceAction extends "res://scripts/games/kart_mode_postcard.gd":
	func _draw() -> void:
		if size.x < 2.0 or size.y < 2.0:
			return
		var k: float = ui_scale
		var r := Rect2(Vector2.ONE * k, size - Vector2.ONE * k * 2.0)
		var gold := Color("ffcc47")
		if is_pressed():
			gold = Color("eab246")
		elif is_hovered() or has_focus():
			gold = Color("ffe28f")
		var box := StyleBoxFlat.new()
		box.bg_color = gold
		box.set_corner_radius_all(roundi(14.0 * k))
		box.set_border_width_all(maxi(1, roundi(k)))
		box.border_color = Color("fff1ba")
		box.shadow_color = Color("080b18", 0.62)
		box.shadow_size = roundi(5 * k)
		draw_style_box(box, r)
		var dark := Color("251700")
		# The amber button stays dominant; a small course detail changes with the selection.
		var art_w := 0.0
		if art != null and size.x >= 260.0 * k:
			art_w = minf(96.0 * k, size.x * 0.30)
			var card := Rect2(size.x - art_w - 8.0 * k, 8.0 * k, art_w, size.y - 16.0 * k)
			var tex := art.get_size()
			var crop := card.size / maxf(card.size.x / tex.x, card.size.y / tex.y)
			draw_texture_rect_region(art, card, Rect2((tex - crop) * 0.5, crop), Color(1.0, 0.94, 0.80, 0.86))
		var type: Font = UI.HEADING
		var label := "Rennen starten" if size.x - art_w >= 175.0 * k else "Start"
		var px := roundi((21.0 if label.length() > 5 else 19.0) * k)
		var text_size := type.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px)
		var left := maxf(10.0 * k, (size.x - art_w - text_size.x - 19.0 * k) * 0.5)
		var cy := size.y * 0.5
		draw_colored_polygon(PackedVector2Array([
			Vector2(left, cy - 6.0 * k), Vector2(left + 10.0 * k, cy), Vector2(left, cy + 6.0 * k)
		]), dark)
		draw_string(type, Vector2(left + 19.0 * k, cy + type.get_ascent(px) - text_size.y * 0.5),
			label, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px, dark)
		if has_focus():
			draw_style_box(KIT.focus_ring(roundi(12.0 * k), maxi(2, roundi(2.0 * k))), r.grow(-3.0 * k))


const NEON := Color("21ccff")
const AMBER := Color("ffa91f")
const VIOLET := Color("8a5cff")
const TEAL := Color("1fb8d8")
const MAGENTA := Color("ff4fc8")
const PREVIEW_DIR := "res://assets/kart/neon_previews/"
const STAGE_ART_DIR := "res://assets/kart/track_stage/"
const TRACK_NAMES := {
	"volcano_night": "Vulkan", "jungle_emerald_3600": "Dschungel", "desert_drift": "Wüste",
	"sonnenhafen": "Sonnenhafen", "winter_sprint": "Winter-Sprint", "galaxy_ringway": "Galaxy Ringway",
	"crystal_canyon": "Kristall-Canyon", "zauberwald": "Zauberwald",
}

const COMBAT = preload("res://scripts/games/kart_combat.gd")
var contest_tab: Button
var contest_group := "classic"
var field := "port"
var fox_line := true
var ball_module := 0
var parts: Array = COMBAT.PRESETS[0].duplicate()
var total_stars := 0
var current_mode := "race"
var reduced_motion := false
var _layout_scale := 1.0
var _layout_root: Control
var _veil: ColorRect
var _floor: Control
var _back: Button
var _logo: Control
var _player: Button
var _stars_chip: Button
var _highlight: Panel
var _highlight_title: Label
var _highlight_icon: Control
var _highlight_image: TextureRect
var _highlight_shade: Control
var _highlight_course: Label
var _hero_outline: Panel
var _hero_title: Label
var _highlight_flat: StyleBoxFlat
var _overlay_flat: StyleBoxFlat
var _skin_scale := -1.0
var _highlight_pick: Button
var _track_buttons: Dictionary = {}
## Arrows on the big course picture: previous and next course of the catalogue.
var _thumb_prev: Button
var _thumb_next: Button
var _featured_track := ""
## Strecke, die das nächste Rennen fährt. Das Highlight zeigt immer genau diese
## Strecke; der Besitzer setzt sie vor dem Einhängen aus der echten Auswahl.
var selected_track := ""
var garage_model := "DEIN KART"
var _mode_tiles: Dictionary = {}
var _feature_tiles: Dictionary = {}
var _progress: Button
var _progress_label: Label
var _dock: ScrollContainer
var _navigation: HBoxContainer
var _rotation_left: Button
var _rotation_right: Button
var _dimmer: ColorRect
var _overlay: PanelContainer
var _overlay_title: Label
var _overlay_list: VBoxContainer
## Rennarten bleiben dauerhaft im Menü, damit jede Rennart einen Tipp entfernt ist.
var _battle_start: Button
var _race_kinds: GridContainer
var _race_kinds_compact := false
var _race_kind_buttons: Dictionary = {}
var _kind_description: Label
var _live_start: Button
var _weekly_track := ""
var _stage_bounds := Rect2()
var _hub_ready := false
var _start_shine: ColorRect
var _entrance_shown := false
var _friends_available := false
var _friends_entry_bounds := Rect2()


func _ready() -> void:
	name = "LumoKartNeonHub"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = THEME.create()
	_adopt_owner_motion()
	_layout_root = Control.new()
	_layout_root.name = "NeonLayout"
	_layout_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_layout_root)
	_veil = ColorRect.new()
	_veil.name = "NeonGlassVeil"
	_veil.color = Color("020a24", 0.10)
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layout_root.add_child(_veil)
	# Blaues Bodenleuchten hinter den Kacheln (ein Vieleck mit Verlauf), wie die Halle im Zielbild.
	_floor = Control.new()
	_floor.name = "NeonFloorGlow"
	_floor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_floor.draw.connect(_draw_floor)
	_floor.resized.connect(_floor.queue_redraw)
	_layout_root.add_child(_floor)
	_build_hero_chrome()
	_build_header()
	_build_highlight()
	_build_modes()
	_build_features()
	_build_progress()
	_build_dock()
	_build_rotators()
	_build_overlay()
	_hub_ready = true
	_highlight_pick.clip_contents = true
	_start_shine = POLISH.attach_shine(_mode_tiles.get("race"), 14.0, reduced_motion)
	visibility_changed.connect(_play_entrance)
	resized.connect(_layout)
	get_viewport().size_changed.connect(_layout)
	_layout()
	call_deferred("_layout")


## Die Einstellung "weniger Bewegung" gehört dem Spiel (kart_island). Das Menü übernimmt
## sie vom nächsten Elternknoten, der sie führt, falls sie nicht schon gesetzt wurde.
func _adopt_owner_motion() -> void:
	var node := get_parent()
	while node != null and not reduced_motion:
		if "reduced_motion" in node:
			reduced_motion = bool(node.get("reduced_motion"))
			break
		node = node.get_parent()


func _draw_floor() -> void:
	var s := _floor.size
	var top := Color("0a2a9a", 0.0)
	var mid := Color("071223", 0.84)
	var low := Color("060d1d", 0.98)
	_floor.draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(s.x, 0), Vector2(s.x, s.y * 0.45), Vector2(0, s.y * 0.45)]),
		PackedColorArray([top, top, mid, mid]))
	_floor.draw_polygon(PackedVector2Array([Vector2(0, s.y * 0.45), Vector2(s.x, s.y * 0.45), s, Vector2(0, s.y)]),
		PackedColorArray([mid, mid, low, low]))


func _tile(node_name: String, title: String, caption: String, icon: String, accent: Color, style: String) -> Button:
	var tile = TILE.new()
	tile.name = node_name
	tile.title = title
	tile.caption = caption
	tile.icon_kind = icon
	tile.accent = accent
	tile.tile_style = style
	tile.reduced_motion = reduced_motion
	return tile


func _build_header() -> void:
	_back = _tile("ReturnToGames", "", "", "back", NEON, "chip")
	_back.tooltip_text = "Zurück zur Spielewelt"
	_back.pressed.connect(func(): return_to_games.emit())
	_layout_root.add_child(_back)
	_logo = WORDMARK.new()
	_layout_root.add_child(_logo)
	_player = PLAYER_CARD.new()
	_player.stars = total_stars
	var avatar_path := "res://assets/kart/landing/lumo_avatar.webp"
	if ResourceLoader.exists(avatar_path, "Texture2D"):
		_player.avatar = load(avatar_path)
	_player.pressed.connect(func(): mode_selected.emit("driver"))
	_layout_root.add_child(_player)
	_stars_chip = _tile("StarsChip", str(total_stars), "", "star_gold", Color("ffc23d"), "chip")
	_stars_chip.tooltip_text = "Deine echten Sterne"
	_stars_chip.pressed.connect(func(): _open_overlay("rewards"))
	_layout_root.add_child(_stars_chip)


func _build_hero_chrome() -> void:
	_hero_outline = Panel.new()
	_hero_outline.name = "LiveKartShowcase"
	_hero_outline.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var outline := StyleBoxFlat.new()
	outline.bg_color = Color("0d2238", 0.10)
	outline.border_color = Color("7fd5ef", 0.33)
	outline.set_border_width_all(1)
	outline.set_corner_radius_all(18)
	_hero_outline.add_theme_stylebox_override("panel", outline)
	_layout_root.add_child(_hero_outline)
	_hero_title = Label.new()
	_hero_title.text = garage_model
	_hero_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_hero_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hero_title.add_theme_font_override("font", THEME.HEADING)
	_hero_title.add_theme_color_override("font_color", Color("9ee8fb"))
	_hero_title.add_theme_color_override("font_outline_color", Color("071726"))
	_hero_title.add_theme_constant_override("outline_size", 4)
	_hero_outline.add_child(_hero_title)


func _build_highlight() -> void:
	_highlight = Panel.new()
	_highlight.name = "StreckenHighlight"
	_highlight.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var skin := StyleBoxFlat.new()
	skin.bg_color = Color("0c1e31", 0.96)
	skin.border_color = Color("75b3cd", 0.40)
	skin.set_border_width_all(1)
	skin.set_corner_radius_all(18)
	_highlight_flat = skin
	_highlight.add_theme_stylebox_override("panel", skin)
	_layout_root.add_child(_highlight)
	_highlight_icon = Control.new()
	_highlight_icon.name = "HighlightIcon"
	_highlight_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_highlight_icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_highlight_icon.draw.connect(func(): ICONS.draw3d(_highlight_icon, "flag", _highlight_icon.size * 0.5,
		minf(_highlight_icon.size.x, _highlight_icon.size.y), Color.WHITE))
	_highlight.add_child(_highlight_icon)
	_highlight_title = Label.new()
	_highlight_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_highlight_title.add_theme_font_override("font", THEME.HEADING)
	_highlight_title.add_theme_color_override("font_color", Color("a6e2f0"))
	_highlight_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_highlight_title.clip_text = true
	_highlight.add_child(_highlight_title)
	_highlight_pick = Button.new()
	# Keep the stable target; a photo opens course selection, never an unsolicited race.
	_highlight_pick.name = "PlayFeaturedTrack"
	_highlight_pick.pressed.connect(func(): _track_select(_featured_track))
	for state in ["normal", "hover", "pressed"]:
		_highlight_pick.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	_highlight_pick.add_theme_stylebox_override("focus", KIT.focus_ring(8, 2))
	_highlight.add_child(_highlight_pick)
	_highlight_image = TextureRect.new()
	_highlight_image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_highlight_image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_highlight_image.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_highlight_image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_highlight_image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_highlight_pick.add_child(_highlight_image)
	_highlight_shade = Control.new()
	_highlight_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_highlight_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_highlight_shade.resized.connect(_highlight_shade.queue_redraw)
	_highlight_shade.draw.connect(_draw_highlight_shade)
	_highlight_pick.focus_entered.connect(_highlight_shade.queue_redraw)
	_highlight_pick.focus_exited.connect(_highlight_shade.queue_redraw)
	_highlight_pick.add_child(_highlight_shade)
	_highlight_course = Label.new()
	_highlight_course.name = "SelectedCourseName"
	_highlight_course.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_highlight_course.clip_text = true
	_highlight_course.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_highlight_course.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_highlight_course.add_theme_font_override("font", THEME.HEADING)
	_highlight_course.add_theme_color_override("font_color", Color.WHITE)
	_highlight_pick.add_child(_highlight_course)
	# The selection strip can display nearby courses; arrows still visit every course.
	for entry in CATALOG.TRACKS:
		var id: String = str(entry.id)
		var thumb = _tile("Track_" + id, str(TRACK_NAMES.get(id, entry.get("name", id))), "", "", NEON, "thumb")
		var path := STAGE_ART_DIR + "cards/" + id + ".webp"
		if not ResourceLoader.exists(path, "Texture2D"):
			path = PREVIEW_DIR + id + ".webp"
		if ResourceLoader.exists(path, "Texture2D"):
			thumb.art = load(path)
		thumb.pressed.connect(func(): _choose_track(id))
		_track_buttons[id] = thumb
		_highlight.add_child(thumb)
	_thumb_prev = _page_button("TrackPagePrev", "‹", -1)
	_thumb_next = _page_button("TrackPageNext", "›", 1)
	_feature_track(selected_track if _available_track(selected_track) else str(CATALOG.TRACKS[0].id))


func _draw_highlight_shade() -> void:
	var s := _highlight_shade.size
	if s.x < 2.0 or s.y < 2.0:
		return
	_highlight_shade.draw_polygon(PackedVector2Array([
		Vector2(0, s.y * 0.38), Vector2(s.x, s.y * 0.38), s, Vector2(0, s.y)
	]), PackedColorArray([Color.TRANSPARENT, Color.TRANSPARENT, Color("040b17", 0.96), Color("040b17", 0.96)]))
	if _highlight_pick.has_focus():
		# Draw above the child photograph; the Button's built-in focus border is behind it.
		_highlight_shade.draw_style_box(KIT.focus_ring(roundi(8 * _layout_scale), maxi(2, roundi(2 * _layout_scale))),
			Rect2(Vector2.ZERO, s).grow(-3.0 * _layout_scale))


func _page_button(node_name: String, sign_text: String, direction: int) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = sign_text
	button.focus_mode = Control.FOCUS_ALL
	button.tooltip_text = "Nächste Strecke" if direction > 0 else "Vorige Strecke"
	button.accessibility_name = button.tooltip_text
	button.add_theme_font_override("font", THEME.HEADING)
	button.add_theme_color_override("font_color", Color.WHITE)
	for state in ["normal", "hover", "pressed", "disabled"]:
		var skin := StyleBoxFlat.new()
		skin.bg_color = Color("101e34", 0.94) if state != "pressed" else Color("283c59")
		skin.border_color = Color("83c1dc", 0.72)
		skin.set_border_width_all(1)
		skin.set_corner_radius_all(10)
		button.add_theme_stylebox_override(state, skin)
	button.pressed.connect(func(): step_track(direction))
	_highlight.add_child(button)
	return button


## The arrows on the big picture step through every course of the catalogue.
func step_track(direction: int) -> void:
	var ids: Array[String] = []
	for entry in CATALOG.TRACKS:
		ids.append(str(entry.id))
	var index := ids.find(_featured_track)
	_choose_track(ids[posmod(maxi(index, 0) + direction, ids.size())])


func _available_track(id: String) -> bool:
	for entry in CATALOG.TRACKS:
		if str(entry.id) == id:
			return true
	return false


func _feature_track(id: String) -> void:
	if not _available_track(id):
		return
	_featured_track = id
	selected_track = id
	if _mode_tiles.has("race"):
		var preview := STAGE_ART_DIR + "cards/" + id + ".webp"
		if ResourceLoader.exists(preview, "Texture2D"):
			_mode_tiles.race.art = load(preview)
			_mode_tiles.race.queue_redraw()
	_highlight_course.text = TRACK_NAMES.get(id, str(CATALOG.entry(CATALOG.TRACKS, id).get("name", id)))
	_highlight_title.text = "STRECKE  %02d / %02d" % [_track_buttons.keys().find(id) + 1, _track_buttons.size()]
	_highlight_pick.tooltip_text = "%s · Streckenwahl öffnen" % _highlight_course.text
	_highlight_pick.accessibility_name = _highlight_pick.tooltip_text
	if _mode_tiles.has("race"):
		_mode_tiles.race.tooltip_text = "Rennen starten · " + _highlight_course.text
		_mode_tiles.race.accessibility_name = _mode_tiles.race.tooltip_text
	# Das große Bild nutzt das scharfe Bühnenbild der Streckenwahl (1920×1080); geladen
	# wird nur die gerade gezeigte Strecke, die kleinen Bilder bleiben die Vorschauen.
	var stage_art := STAGE_ART_DIR + id + ".webp"
	if ResourceLoader.exists(stage_art, "Texture2D"):
		_highlight_image.texture = load(stage_art)
	else:
		_highlight_image.texture = _track_buttons[id].art if _track_buttons.has(id) else null
	if _hub_ready and _entrance_shown:
		POLISH.swap_flash(self, _highlight_image, reduced_motion)
	for key in _track_buttons:
		_track_buttons[key].set_active(key == id)
	_highlight_pick.queue_redraw()
	if _hub_ready:
		call_deferred("_layout")


## Ein angetipptes Streckenbild ist ab sofort die Strecke des nächsten Rennens
## (vorher wurde es nur hervorgehoben und "Rennen" startete weiter die alte Wahl).
func _choose_track(id: String) -> void:
	if not _available_track(id):
		return
	_feature_track(id)
	mode_selected.emit(id)


func _track_select(id: String) -> void:
	if _available_track(id):
		_feature_track(id)
		mode_selected.emit(id)
		mode_selected.emit("world")


## Der Besitzer meldet eine geänderte Rennart (Strecke gewählt: Cup → Einzelrennen).
func set_current_mode(mode: String) -> void:
	current_mode = mode
	if is_instance_valid(_race_kinds):
		_refresh_race_kinds()


func _build_modes() -> void:
	var tracks: Array = []
	for entry in CATALOG.TRACKS:
		tracks.append(str(entry.id))
	_weekly_track = PATH.weekly_track(tracks)
	var weekly_name: String = str(CATALOG.entry(CATALOG.TRACKS, _weekly_track).name)
	var previews := STAGE_ART_DIR + "cards/"
	for spec in [
		["race", "Rennen starten", "Fünf Karts überholen", "flag", AMBER, previews + selected_track + ".webp"],
		["cup", "Turnier", "Punkte für den Pokal", "trophy", VIOLET, previews + "galaxy_ringway.webp"],
		["parcours", "Abenteuer", "Fahren und springen", "road", Color("53e6b5"), "res://assets/kart/parcours_previews/wolkenwerkstatt.webp"],
		["event", "Wochenrennen", "Strecke der Woche", "calendar", Color("ff8c99"), previews + _weekly_track + ".webp"],
	]:
		var id: String = spec[0]
		var tile = PrimaryRaceAction.new() if id == "race" else POSTCARD.new()
		tile.name = "Mode_" + id
		if id == "race":
			tile.tooltip_text = "Rennen starten · " + _highlight_course.text
			tile.accessibility_name = tile.tooltip_text
		tile.title = spec[1]
		tile.short_caption = spec[2]
		tile.caption = weekly_name if id == "event" else str(spec[2])
		tile.icon_kind = spec[3]
		tile.accent = spec[4]
		tile.reduced_motion = reduced_motion
		tile.tile_style = "action"
		if ResourceLoader.exists(str(spec[5]), "Texture2D"):
			tile.art = load(str(spec[5]))
		tile.pressed.connect(func(): _press_mode(id))
		_mode_tiles[id] = tile
		if id == "race":
			_highlight.add_child(tile)
		else:
			_layout_root.add_child(tile)


func _press_mode(id: String) -> void:
	match id:
		"race":
			mode_selected.emit(_featured_track)
			_start("race")
		"cup":
			# Erst die Strecken des Cups zeigen; START im Fenster beginnt das Turnier.
			current_mode = "cup"
			mode_selected.emit("cup")
			_open_overlay("cup")
		"parcours":
			mode_selected.emit("parcours")
		"season":
			_open_overlay("season")
		"event":
			if not _weekly_track.is_empty():
				mode_selected.emit(_weekly_track)
			_start("race")


func _start(mode: String) -> void:
	current_mode = mode
	mode_selected.emit(mode)
	quick_start.emit()


func _build_features() -> void:
	for spec in [
		["tuning","Tuning","Leistung und Lack","wrench",Color("58e3ff")],
		["contests","Arena","Ball und Duelle","trophy",Color("ffba62")],
		["driver","Fahrer","Wer fährt mit?","star",Color("a694ff")],
	]:
		var id: String = spec[0]
		var tile = _tile("Feature_" + id, spec[1], spec[2], spec[3], spec[4], "feature")
		tile.pressed.connect(_route.bind(id))
		_feature_tiles[id] = tile
		_layout_root.add_child(tile)


func _build_progress() -> void:
	_progress = SEASON_BAR.new()
	_progress.stars = total_stars
	_progress.reduced_motion = reduced_motion
	_progress.pressed.connect(func(): _open_overlay("season"))
	_layout_root.add_child(_progress)
	# Zugänglicher Klartext des Fortschritts (auch für Tests und Screenreader).
	_progress_label = Label.new()
	_progress_label.name = "ActualStarsProgress"
	_progress_label.visible = false
	var progress := PATH.path_progress(total_stars)
	_progress_label.text = "%d gesammelte Sterne · %d / %d · %s" % [total_stars, progress.x, progress.y, _progress.summary()]
	_progress.add_child(_progress_label)


func _build_dock() -> void:
	_dock = ScrollContainer.new()
	_dock.name = "NeonNavigationScroll"
	_dock.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_dock.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_dock.mouse_filter = Control.MOUSE_FILTER_PASS
	_layout_root.add_child(_dock)
	_navigation = HBoxContainer.new()
	_navigation.name = "NeonNavigation"
	_dock.add_child(_navigation)
	for spec in [
		["Dock_home", "Home", "home", "home", AMBER, ""],
		["Dock_race", "Spielarten", "race", "flag", NEON, ""],
		["Open_garage", "Garage", "garage", "wrench", NEON, ""],
		["Open_world", "Strecken", "world", "road", NEON, ""],
		["Dock_cup", "Turniere", "cup", "trophy", NEON, ""],
		["Dock_season", "Saison", "season", "star", NEON, ""],
		["Dock_rewards", "Belohnungen", "rewards", "gift", NEON, "Preise"],
		["Dock_event", "Event", "event", "calendar", NEON, ""],
		["Landing_settings", "Einstellungen", "settings", "gear", NEON, "Optionen"],
	]:
		var target: String = spec[2]
		var tile = _tile(spec[0], spec[1], "", spec[3], spec[4], "nav")
		# Kurzform nur für schmale Handys, auf denen das volle Wort unter 11 sp fiele.
		tile.short_title = spec[5]
		tile.active = target == "home"
		tile.badge = target == "rewards" and PATH.unlocked_count(total_stars) > 0
		tile.pressed.connect(func(): _route(target))
		_navigation.add_child(tile)


func _route(target: String) -> void:
	match target:
		"home":
			_close_overlay()
		"race":
			# Die Leiste öffnet die Auswahl aller Rennarten; die große Kachel startet sofort.
			_open_overlay("race")
		"cup":
			_press_mode(target)
		"season", "event":
			_press_mode(target)
		"rewards":
			_open_overlay("rewards")
		"contests":
			_open_overlay("race")
			_choose_group("extras")
		"garage", "world", "driver", "tuning":
			mode_selected.emit(target)
		"settings":
			open_settings.emit()


func _build_rotators() -> void:
	_rotation_left = _tile("RotateKartLeft", "", "", "rotate_left", NEON, "chip")
	_rotation_right = _tile("RotateKartRight", "", "", "rotate_right", NEON, "chip")
	_rotation_left.tooltip_text = "Kart nach links drehen"
	_rotation_right.tooltip_text = "Kart nach rechts drehen"
	_rotation_left.accessibility_name = _rotation_left.tooltip_text
	_rotation_right.accessibility_name = _rotation_right.tooltip_text
	_rotation_left.pressed.connect(func(): preview_rotate_requested.emit(-PI / 8.0))
	_rotation_right.pressed.connect(func(): preview_rotate_requested.emit(PI / 8.0))
	_layout_root.add_child(_rotation_left)
	_layout_root.add_child(_rotation_right)


func _build_overlay() -> void:
	_dimmer = ColorRect.new()
	_dimmer.name = "OverlayBackdrop"
	_dimmer.color = Color(0.014, 0.028, 0.07, 0.68)
	_dimmer.mouse_filter = Control.MOUSE_FILTER_STOP
	_dimmer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dimmer.hide()
	add_child(_dimmer)
	_dimmer.gui_input.connect(func(e: InputEvent):
		if (e is InputEventScreenTouch or e is InputEventMouseButton) and not e.pressed:
			_dimmer.accept_event()
			_close_overlay()
	)
	_overlay = PanelContainer.new()
	_overlay.name = "SternenpfadOverlay"
	var skin := StyleBoxFlat.new()
	skin.bg_color = Color("08133a", 0.97)
	skin.border_color = VIOLET.lightened(0.2)
	skin.set_border_width_all(2)
	skin.set_corner_radius_all(20)
	skin.set_content_margin_all(16)
	skin.shadow_color = Color(0, 0, 0, 0.5)
	skin.shadow_size = 18
	_overlay_flat = skin
	_overlay.add_theme_stylebox_override("panel", skin)
	_overlay.visible = false
	add_child(_overlay)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	_overlay.add_child(column)
	var head := HBoxContainer.new()
	column.add_child(head)
	_overlay_title = Label.new()
	_overlay_title.add_theme_font_override("font", THEME.HEADING)
	_overlay_title.add_theme_font_size_override("font_size", 24)
	_overlay_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_overlay_title)
	contest_tab = Button.new()
	contest_tab.name = "MoreContests"
	contest_tab.custom_minimum_size = Vector2(90,52)
	THEME.premium_button(contest_tab,NEON,false)
	contest_tab.pressed.connect(func(): _choose_group("extras" if contest_group=="classic" else "classic"))
	head.add_child(contest_tab)
	var close := Button.new()
	close.name = "CloseOverlay"
	close.text = "Schließen"
	close.custom_minimum_size = Vector2(120, 56)
	THEME.premium_button(close, AMBER, true)
	close.pressed.connect(_close_overlay)
	head.add_child(close)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	_overlay_list = VBoxContainer.new()
	_overlay_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_overlay_list.add_theme_constant_override("separation", 6)
	scroll.add_child(_overlay_list)
	_build_race_kinds(column)


## Alle fünf Rennarten des Katalogs. Das Neon-Menü startete sonst nur Rennen und
## Turnier; Zeitfahren, Training und Arena waren nur noch über die Garage erreichbar.
func _build_race_kinds(column: VBoxContainer) -> void:
	_race_kinds = GridContainer.new()
	_race_kinds.name = "RaceKinds"
	_race_kinds.columns = 1
	_race_kinds.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_race_kinds.add_theme_constant_override("h_separation", 8)
	_race_kinds.add_theme_constant_override("v_separation", 8)
	_race_kinds.visible = false
	_overlay_list.add_child(_race_kinds)
	for entry in CATALOG.MODES:
		var id: String = str(entry.id)
		var kind := Button.new()
		# Rennen und Turnier haben schon große Kacheln mit den Namen Mode_race/Mode_cup.
		kind.name = ("RaceKind_" if id in ["race", "cup"] else "Mode_") + id
		kind.custom_minimum_size = Vector2(0, 60)
		kind.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		kind.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		kind.alignment = HORIZONTAL_ALIGNMENT_LEFT
		kind.set_meta("race_kind_name", str(entry.name))
		kind.set_meta("race_kind_description", str(entry.description))
		THEME.premium_button(kind, NEON, false)
		kind.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		kind.icon = KIT.texture(str(RACE_KIND_ICONS.get(id, "")))
		kind.expand_icon = true
		kind.pressed.connect(func(): _select_race_kind(id))
		_race_kinds.add_child(kind)
		_race_kind_buttons[id] = kind
	_battle_start = Button.new()
	_battle_start.name = "ArenaTrefferjagd"
	_battle_start.text = "Trefferjagd · 60 s mit Raketen und Meteoren"
	_battle_start.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_battle_start.custom_minimum_size = Vector2(0, 54)
	THEME.premium_button(_battle_start, VIOLET, false)
	_battle_start.pressed.connect(func(): _start("arena_battle"))
	column.add_child(_battle_start)
	_battle_start.hide()
	_live_start = Button.new()
	_live_start.name = "LiveQuickStart"
	_live_start.text = "START"
	_live_start.custom_minimum_size = Vector2(0, 64)
	THEME.premium_button(_live_start, AMBER, true)
	_live_start.pressed.connect(func(): quick_start.emit())
	_live_start.visible = false
	column.add_child(_live_start)
	_refresh_race_kinds()


func _select_race_kind(id: String) -> void:
	current_mode = id
	mode_selected.emit(id)
	_refresh_race_kinds()


func _refresh_race_kinds() -> void:
	if is_instance_valid(_battle_start):
		_battle_start.visible = current_mode == "arena" and _race_kinds.visible
	if is_instance_valid(_kind_description):
		var selected := CATALOG.entry(CATALOG.MODES, current_mode)
		_kind_description.text = str(selected.description)
		if current_mode == "arena":
			_kind_description.text = "Sammle Kristalle oder spiele auf Treffer: Hinter den Pfeilern laden, zum Zielring lenken und Item drücken."
		_live_start.text = "Kristalljagd · 90 s" if current_mode == "arena" else str(selected.name) + " starten"
	for id in _race_kind_buttons:
		var kind: Button = _race_kind_buttons[id]
		var chosen: bool = id == current_mode
		kind.text = ("✓ " if chosen else "") + str(kind.get_meta("race_kind_name"))
		kind.text += "\n" + str(MODE_GOALS.get(id, kind.get_meta("race_kind_description")))
		kind.tooltip_text = str(kind.get_meta("race_kind_description"))
		kind.alignment = HORIZONTAL_ALIGNMENT_CENTER if _race_kinds_compact else HORIZONTAL_ALIGNMENT_LEFT
		kind.modulate = Color.WHITE if chosen else Color(1, 1, 1, 0.82)
	_skin_race_kinds()


## Kit-Optik für Panels und Knöpfe des Menüs im dp-Maßstab `k`. Die StyleBoxen kommen aus
## dem Zwischenspeicher des Kits; fehlt das Kit, bleiben die flachen Ersatz-Stile.
func apply_kit_skins(k: float) -> void:
	if is_equal_approx(k, _skin_scale):
		return
	_skin_scale = k
	var glass := KIT.themed("panel_glass_navy", k, Vector4(16, 14, 16, 16), Color.WHITE, Color("050d33", 0.93))
	if glass != null:
		_overlay.add_theme_stylebox_override("panel", glass)
	else:
		_overlay_flat.set_content_margin_all(16 * k)
		_overlay_flat.set_corner_radius_all(roundi(20 * k))
	_highlight_flat.set_corner_radius_all(roundi(18 * k))
	_highlight_flat.set_border_width_all(maxi(1, roundi(k)))
	_highlight_pick.add_theme_stylebox_override("focus", KIT.focus_ring(roundi(8 * k), maxi(2, roundi(2 * k))))
	for arrow in [_thumb_prev, _thumb_next]:
		arrow.add_theme_stylebox_override("focus", KIT.focus_ring(roundi(10 * k), maxi(2, roundi(2 * k))))
	var close: Button = _overlay.find_child("CloseOverlay", true, false)
	_skin_button(close, "button_secondary_blue", k, Color.WHITE)
	_skin_button(_live_start, "button_primary_gold", k, Color("3a1c00"))
	_skin_race_kinds()


func _skin_button(button: Button, plate: String, k: float, face: Color) -> void:
	var margins := Vector4(14, 8, 14, 12)
	var normal := KIT.themed(plate, k, margins)
	if normal == null:
		return
	var pressed := KIT.themed(plate + "_pressed", k, Vector4(14, 11, 14, 9))
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", KIT.themed(plate, k, margins, Color(1.1, 1.1, 1.1)))
	button.add_theme_stylebox_override("pressed", pressed if pressed != null else KIT.themed(plate, k, margins, Color(0.75, 0.77, 0.86)))
	button.add_theme_stylebox_override("focus", KIT.focus_ring(roundi(12 * k), roundi(2.5 * k)))
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(state, face)


func _skin_race_kinds() -> void:
	if _skin_scale <= 0.0:
		return
	var k := _skin_scale
	var margins := Vector4(10, 5, 10, 6)
	if KIT.themed("row_stat", k, margins) == null:
		return
	for id in _race_kind_buttons:
		var kind: Button = _race_kind_buttons[id]
		var plate := "button_secondary_blue" if id == current_mode else "row_stat"
		kind.add_theme_stylebox_override("normal", KIT.themed(plate, k, margins))
		kind.add_theme_stylebox_override("hover", KIT.themed(plate, k, margins, Color(1.12, 1.12, 1.12)))
		kind.add_theme_stylebox_override("pressed", KIT.themed(plate, k, margins, Color(0.75, 0.77, 0.86)))
		kind.add_theme_stylebox_override("focus", KIT.focus_ring(roundi(10 * k), roundi(2.5 * k)))
		kind.add_theme_constant_override("icon_max_width", roundi((30 if _race_kinds_compact else 34) * k))
		kind.add_theme_constant_override("h_separation", roundi(8 * k))


## Querformat: drei Spalten nur mit Namen, damit alle Rennarten und START
## ohne Scrollen sichtbar sind. Hochformat: eine Spalte mit Beschreibung, ab sechs
## Rennarten (mit dem Abenteuer-Parcours) zwei Spalten.
func set_race_kind_layout(landscape: bool, short: bool) -> void:
	var many: bool = _race_kind_buttons.size() > 5
	_race_kinds.columns = 3 if landscape else (2 if many else 1)
	# Hochformat mit sechs Rennarten: zwei Spalten nur mit Namen (Beschreibung als Tooltip).
	_race_kinds_compact = (landscape and short) or (not landscape and many)
	_refresh_race_kinds()


func _open_overlay(kind: String) -> void:
	_kind_description = null
	contest_tab.visible = kind=="race"
	for child in _overlay_list.get_children():
		if child == _race_kinds:
			continue
		_overlay_list.remove_child(child)
		child.queue_free()
	_race_kinds.visible = kind == "race"
	_battle_start.visible = kind == "race" and current_mode == "arena"
	_live_start.visible = kind in ["race", "cup"]
	_live_start.text = "Sternen-Cup starten" if kind == "cup" else "START"
	if kind == "cup":
		_overlay_title.text = "Sternen-Cup"
		_overlay_line("%d Rennen in dieser Reihenfolge. Jeder Platz bringt Punkte für den Pokal." % CATALOG.TRACKS.size(), Color("d9e6ff"))
		OVERLAYS.build_cup(_overlay_list)
		_show_overlay("Dock_cup")
		return
	if kind == "race":
		_overlay_title.text = "Rennarten"
		_kind_description = Label.new()
		_kind_description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_kind_description.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_kind_description.add_theme_font_override("font", THEME.BODY)
		_overlay_list.add_child(_kind_description)
		_overlay_list.move_child(_race_kinds, -1)
		_contests()
		_choose_group("classic")
		_refresh_race_kinds()
		_show_overlay("Dock_race")
		return
	var unlocked := PATH.unlocked_count(total_stars)
	var all := PATH.milestones()
	if kind == "season":
		_overlay_title.text = "Sternenpfad"
		_overlay_line("Du hast %d echte Sterne. Sterne verdienst du in Rennen und beim Lernen in der App." % total_stars, Color("d9e6ff"))
	else:
		_overlay_title.text = "Belohnungen"
		_overlay_line("%d von %d Belohnungen freigeschaltet. Nichts davon kann man kaufen." % [unlocked, all.size()], Color("d9e6ff"))
	var next_station: Control = null
	if kind == "season":
		next_station = OVERLAYS.build_season(_overlay_list, total_stars)
	else:
		OVERLAYS.build_rewards(_overlay_list, total_stars)
	_show_overlay("Dock_season" if kind == "season" else "Dock_rewards")
	if next_station != null:
		_scroll_overlay_to.call_deferred(next_station)


## Der Sternenpfad öffnet bei der nächsten offenen Station statt immer ganz oben.
func _scroll_overlay_to(target: Control) -> void:
	await get_tree().process_frame
	if is_instance_valid(target) and _overlay.visible:
		(_overlay_list.get_parent() as ScrollContainer).ensure_control_visible(target)


func _show_overlay(dock_name: String) -> void:
	_dimmer.show()
	_overlay.visible = true
	_overlay.move_to_front()
	_layout()
	for tile in _navigation.get_children():
		tile.set_active(tile.name == dock_name)


## Zeile im Overlay; mit `icon` (Kit-Icon) steht links ein gerendertes Zeichen.
func _overlay_line(text: String, color: Color, icon: String = "") -> void:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_color_override("font_color", color)
	label.add_theme_font_size_override("font_size", 18)
	var picture := KIT.texture(icon) if not icon.is_empty() else null
	if picture == null:
		_overlay_list.add_child(label)
		return
	var row := HBoxContainer.new()
	row.set_meta("overlay_row", true)
	var image := TextureRect.new()
	image.texture = picture
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	image.custom_minimum_size = Vector2(26, 26)
	row.add_child(image)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	_overlay_list.add_child(row)


## Schrift und Icons der Overlay-Zeilen im dp-Maßstab.
func scale_overlay_lines(k: float, font_dp: float) -> void:
	OVERLAYS.scale(_overlay_list, k, _overlay.size.x / k - 40.0)
	for child in _overlay_list.get_children():
		if child == _race_kinds or child.has_meta("overlay_grid") or child.has_meta("overlay_path"):
			continue
		if child.has_meta("overlay_row"):
			child.add_theme_constant_override("separation", roundi(8 * k))
			child.get_child(0).custom_minimum_size = Vector2(26, 26) * k
			child.get_child(1).add_theme_font_size_override("font_size", roundi(font_dp * k))
		else:
			child.add_theme_font_size_override("font_size", roundi(font_dp * k))


func _close_overlay() -> void:
	if is_instance_valid(_overlay):
		_overlay.visible = false
		_dimmer.hide()
	for tile in _navigation.get_children():
		tile.set_active(tile.name == "Dock_home")


func handle_back() -> bool:
	if is_instance_valid(_overlay) and _overlay.visible:
		_close_overlay()
		return true
	return false


func _layout() -> void:
	if not _hub_ready or not is_inside_tree():
		return
	ADAPTIVE_LAYOUT.arrange(self)
	_publish_stage_region()
	POLISH.fit_shine(_start_shine, _layout_scale)
	_highlight_image.pivot_offset = _highlight_image.size * 0.5
	if not _entrance_shown:
		_play_entrance()


## Beim Öffnen des Menüs blenden die Flächen nacheinander ein, das Streckenbild
## beginnt seine langsame Bildfahrt. Nur Deckkraft und Bildausschnitt ändern sich.
func _play_entrance() -> void:
	if not _hub_ready or not is_inside_tree():
		return
	if not is_visible_in_tree():
		_entrance_shown = false
		return
	if _entrance_shown:
		return
	_entrance_shown = true
	var surfaces: Array = [_highlight]
	for id in ["cup", "parcours", "event"]:
		surfaces.append(_mode_tiles.get(id))
	for tile in _feature_tiles.values():
		surfaces.append(tile)
	surfaces.append(_progress)
	surfaces.append(_dock)
	POLISH.entrance(self, surfaces, reduced_motion)
	POLISH.drift_image(self, _highlight_image, reduced_motion)


func set_friends_available(available: bool) -> void:
	if _friends_available == available:
		return
	_friends_available = available
	_layout()


## The LAN controller owns the button; this menu owns its reserved layout space.
func friends_entry_rect() -> Rect2:
	if not _friends_available or not visible or (_overlay != null and _overlay.visible):
		return Rect2()
	return get_global_transform() * _friends_entry_bounds


func _publish_stage_region() -> void:
	if size.x <= 0.0 or size.y <= 0.0 or not _stage_bounds.has_area():
		return
	stage_region_changed.emit(Rect2(_stage_bounds.position / size, _stage_bounds.size / size))


func _option(id: String, caption: String, action: Callable) -> Button:
	var button := Button.new()
	button.name = id
	button.text = caption
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.custom_minimum_size = Vector2(0, 56)
	THEME.premium_button(button, VIOLET, false)
	button.pressed.connect(action)
	_overlay_list.add_child(button)
	return button


func _choose_group(group: String) -> void:
	contest_group = group
	_overlay_title.text = {"classic":"Rennarten","extras":"Mehr","duel":"Duell","sports":"Ball"}[group]
	contest_tab.text = "Mehr" if group=="classic" else "Zurück"
	_live_start.visible = group=="classic"
	for child in _overlay_list.get_children():
		child.visible = child.get_meta("contest_group","classic")==group
	_overlay_list.get_parent().scroll_vertical = 0
	_refresh_race_kinds()


func _contests() -> void:
	var first := _overlay_list.get_child_count()
	_option("AzurGP","Port Azur GP   /   Comet R · 10 Rivalen",_start.bind("azur_gp"))
	_option("ApexGP","Apex-Lagune GP   /   Flug mit Comet R",_start.bind("apex_gp"))
	_option("CustomGP","Grand Prix   /   Aktuelles Kart und Strecke",_start.bind("custom_gp"))
	_option("SoccerModes","Kristallwerft · Sternenball 2 gegen 2",_choose_group.bind("sports"))
	_option("WorkshopModes","Werkstatt-Duell · Kart ausrüsten",_choose_group.bind("duel"))
	_option("Explore","Erkunden · Aussichtsrampen ohne Wertung",_start.bind("explore"))
	_option("Hearts","Kampfrennen · Mit drei Herzen ins Ziel",_start.bind("combat_race"))
	var fox := CheckButton.new()
	fox.text = "Apex-Lagune · Fuchsspur"
	fox.custom_minimum_size.y = 54
	fox.button_pressed = fox_line
	fox.toggled.connect(func(on): fox_line = on)
	_overlay_list.add_child(fox)
	var sports := _overlay_list.get_child_count()
	_option("MoreSports","‹ Andere Spielarten",_choose_group.bind("extras"))
	_overlay_line("Kristallwerft · 2 gegen 2. Drei Tore oder 120 s. Stoß wirkt nur am Ball.", Color("a6efff"))
	for id in ["soccer","assist","blitz"]:
		_option(id, {"soccer":"Sternenball","assist":"Sternenpass · Vorlage verstärkt den Abschluss","blitz":"Torblitz · Ziele auf die helle Hälfte"}[id], _start.bind(id))
	var ability := _option("Ability","",Callable(self,"_switch_ability"))
	ability.text = "Ballmodul · " + ["Kraftstoß","Lupfer","Zielhilfe"][ball_module]
	_option("ball_module","Sternenball mit Modul",_start.bind("ball_module"))
	var duel := _overlay_list.get_child_count()
	_option("MoreDuel","‹ Andere Spielarten",_choose_group.bind("extras"))
	_overlay_line("Werkstatt · Nur Abschüsse zählen. Schießen beendet deinen Rückkehrschutz.", Color("a6efff"))
	var labels := {"arc":"Bogenwerfer", "spark":"Funkenwerfer", "wing":"Schutzflügel",
		"pulse":"Impulsring", "jet":"Sprintdüse", "drone":"Reparaturdrohne"}
	var buttons := []
	var update := func():
		for i in 3:
			buttons[i].text = ["Front", "Seite", "Heck"][i] + " · " + labels[parts[i]] + "   ⚡ %d/4" % COMBAT.cost(parts)
	for i in 3:
		_option("Kit%d" % i, ["Jäger", "Wächter", "Tüftler"][i], func():
			parts = COMBAT.PRESETS[i].duplicate()
			update.call())
	for i in 3:
		buttons.append(_option("Slot%d" % i, "", func():
			var next := parts.duplicate()
			next[i] = COMBAT.SLOTS[i][1 - COMBAT.SLOTS[i].find(parts[i])]
			if COMBAT.cost(next) <= 0:
				buttons[i].text = "Zu viel Energie · erst anderes Modul wechseln"
				return
			parts = next
			update.call()))
	update.call()
	_option("Workshop", "Gezeitenhafen · 120 s", _start_duel.bind("port"))
	_option("Shaft", "Schacht 7 · 120 s", _start_duel.bind("shaft"))
	for i in range(first,_overlay_list.get_child_count()):
		_overlay_list.get_child(i).set_meta("contest_group","duel" if i>=duel else "sports" if i>=sports else "extras")


func _start_duel(id: String) -> void:
	field = id
	_start("workshop")


func _switch_ability() -> void:
	ball_module = (ball_module+1)%3
	_overlay_list.get_node("Ability").text = "Ballmodul · " + ["Kraftstoß","Lupfer","Zielhilfe"][ball_module]
