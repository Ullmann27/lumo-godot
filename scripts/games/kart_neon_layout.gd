extends RefCounted
## Layout des Neon-Hauptmenüs in dp. Hochformat (Handy), fast quadratisch (Fold7 innen),
## Querformat hoch (Tablet/Fold quer) und flaches Querformat (Handy quer).
## Touch-Ziele: Start >= 64 dp hoch, Navigation und Chips >= 48 dp.
const MIN_TOUCH := 48.0


static func _place(control: Control, rect: Rect2, k: float) -> void:
	control.position = (rect.position * k).round()
	var pixels := (rect.size * k).round()
	if control is BaseButton:
		# A 48dp button can round down below its touch contract at fractional
		# viewport scales. Reserve the next whole canvas pixel for hit targets.
		pixels = pixels.max(Vector2.ONE * ceilf(MIN_TOUCH * k))
	control.size = pixels
	if "ui_scale" in control:
		control.ui_scale = k
	control.queue_redraw()


static func arrange(hub: Control) -> void:
	var viewport_size := hub.get_viewport_rect().size
	var runtime: Node = hub.get_tree().root.get_node_or_null("MobileRuntime")
	var density := 1.0
	if runtime != null and runtime.has_method("get_ui_density"):
		density = maxf(float(runtime.call("get_ui_density")), 0.25)
	var window_dp := Vector2(hub.get_window().size) / density
	if window_dp.x <= 0.0 or window_dp.y <= 0.0 or hub.size.x <= 0.0 or hub.size.y <= 0.0:
		return
	var k := maxf(viewport_size.x / window_dp.x, viewport_size.y / window_dp.y)
	k = maxf(k, 0.25)
	hub._layout_scale = k
	hub._layout_root.size = hub.size
	hub.apply_kit_skins(k)
	hub._veil.position = Vector2.ZERO
	hub._veil.size = hub.size
	hub._floor.position = Vector2(0, hub.size.y * 0.42).round()
	hub._floor.size = Vector2(hub.size.x, hub.size.y - hub._floor.position.y)
	var area := hub.size / k
	var landscape := area.x >= area.y * 1.15
	var short := landscape and area.y < 560.0
	var m := 10.0
	var g := 8.0
	var header_h := 52.0 if short else 62.0
	var friends_second_row: bool = hub._friends_available and area.x < 680.0
	var nav_h := 60.0 if short else 66.0
	_header(hub, Rect2(m, m, area.x - 2 * m, header_h), k)
	var nav_rect := Rect2(m, area.y - m - nav_h, area.x - 2 * m, nav_h)
	_nav(hub, nav_rect, k, short)
	var top := m + header_h + g
	if friends_second_row:
		top += MIN_TOUCH + g
	var bottom := nav_rect.position.y - g
	if landscape:
		_landscape(hub, Rect2(m, top, area.x - 2 * m, bottom - top), k, g, short)
	else:
		_portrait(hub, Rect2(m, top, area.x - 2 * m, bottom - top), k, g)
	if hub._overlay.visible:
		# Groß genug für bebilderte Karten (Cup-Strecken, Belohnungen, Sternenpfad).
		var w := minf(area.x - 2 * m, 760.0)
		var max_h := 900.0
		if hub._race_kinds.visible:
			# Narrow portrait columns wrap the names and goals onto additional lines.
			max_h = 358.0 if landscape else (646.0 if w < 525.0 else 458.0)
		var h := minf(area.y - 2 * m, max_h)
		hub._overlay.position = (Vector2((area.x - w) * 0.5, (area.y - h) * 0.5) * k).round()
		hub._overlay.size = (Vector2(w, h) * k).round()
		hub._overlay.scale = Vector2.ONE
		hub.set_race_kind_layout(area.x > area.y, area.y < 480.0)
		_scale_overlay(hub, k)


static func _scale_overlay(hub: Control, k: float) -> void:
	hub._overlay_title.add_theme_font_size_override("font_size", roundi(24 * k))
	hub.scale_overlay_lines(k, 15.0 if hub._race_kinds.visible else 17.0)
	var low_picker: bool = hub._race_kinds.visible and hub._overlay.size.y / k < 355.0
	if is_instance_valid(hub._kind_description):
		hub._kind_description.visible = not low_picker
	for kind in hub._race_kinds.get_children():
		kind.custom_minimum_size = Vector2(0, 58 if low_picker else 72) * k
		kind.add_theme_font_size_override("font_size", roundi((14.0 if low_picker else 16.0) * k))
	hub._live_start.custom_minimum_size = Vector2(0, 50 if low_picker else 64) * k
	hub._live_start.add_theme_font_size_override("font_size", roundi(22 * k))
	var close: Button = hub._overlay.find_child("CloseOverlay", true, false)
	close.custom_minimum_size = Vector2(120, 48 if low_picker else 56) * k
	close.add_theme_font_size_override("font_size", roundi(18 * k))


static func _header(hub: Control, r: Rect2, k: float) -> void:
	var narrow := r.size.x < 420.0
	var chip := MIN_TOUCH
	_place(hub._back, Rect2(r.position.x, r.position.y + (r.size.y - chip) * 0.5, chip, chip), k)
	var logo_w := clampf(r.size.x - 228.0, 72.0, 96.0) if narrow else clampf(r.size.x * 0.29, 126.0, 242.0)
	_place(hub._logo, Rect2(r.position.x + chip + 2, r.position.y - 2, logo_w, r.size.y + 4), k)
	var stars_w := 64.0 if narrow else 96.0
	_place(hub._stars_chip, Rect2(r.end.x - stars_w, r.position.y + (r.size.y - chip) * 0.5, stars_w, chip), k)
	var px := r.position.x + chip + logo_w + 6
	var player_end := r.end.x - stars_w - 6
	hub._friends_entry_bounds = Rect2()
	if hub._friends_available:
		if r.size.x >= 660.0:
			var friends_w := 168.0
			player_end -= friends_w + 8.0
			hub._friends_entry_bounds = Rect2(Vector2(player_end + 8.0, r.position.y + (r.size.y - MIN_TOUCH) * 0.5) * k,
				Vector2(friends_w, MIN_TOUCH) * k)
		else:
			var friends_w := minf(r.size.x, 300.0)
			hub._friends_entry_bounds = Rect2(Vector2(r.position.x + (r.size.x - friends_w) * 0.5, r.end.y + 8.0) * k,
				Vector2(friends_w, MIN_TOUCH) * k)
	var card_w := minf(player_end - px, 340.0)
	var card_h := minf(r.size.y, 48.0 if narrow else 56.0)
	_place(hub._player, Rect2(px, r.position.y + (r.size.y - card_h) * 0.5, maxf(card_w, MIN_TOUCH), card_h), k)


## Auf schmalen Handys bleiben nur Ziele in der Leiste, die nicht schon als große Kachel da sind.
const NARROW_NAV := ["Dock_race", "Open_garage", "Open_world", "Dock_season", "Dock_rewards", "Landing_settings"]


static func _nav(hub: Control, r: Rect2, k: float, short: bool) -> void:
	_place(hub._dock, r, k)
	var visible: Array = []
	for tile in hub._navigation.get_children():
		var keep: bool = str(tile.name) in NARROW_NAV
		tile.visible = keep
		if keep:
			visible.append(tile)
	var count := visible.size()
	var sep := clampf((r.size.x - 56.0 * count) / maxf(count - 1, 1), 0.0, 4.0)
	var item_w := maxf(56.0, (r.size.x - sep * (count - 1)) / count)
	hub._navigation.add_theme_constant_override("separation", floori(sep * k))
	for tile in visible:
		tile.custom_minimum_size = (Vector2(item_w, r.size.y) * k).floor()
		tile.ui_scale = k
		tile.compact = short
		tile.queue_redraw()
	hub._navigation.custom_minimum_size = Vector2(0, r.size.y * k)


static func _hero_and_rotators(hub: Control, r: Rect2, k: float) -> void:
	hub._stage_bounds = Rect2(r.position * k, r.size * k)
	_place(hub._hero_outline, r, k)
	_place(hub._hero_title, Rect2(12, 4, r.size.x - 24, 23), k)
	hub._hero_title.add_theme_font_size_override("font_size", roundi(12 * k))
	var b := MIN_TOUCH
	_place(hub._rotation_left, Rect2(r.position.x + 5, r.end.y - b - 5, b, b), k)
	_place(hub._rotation_right, Rect2(r.end.x - b - 5, r.end.y - b - 5, b, b), k)


static func _highlight(hub: Control, r: Rect2, k: float, strip: bool) -> void:
	_place(hub._highlight, r, k)
	var inner := Rect2(6.0, 6.0, r.size.x - 12.0, r.size.y - 12.0)
	var title_h := 22.0 if not strip and inner.size.y >= 146.0 else 0.0
	var action_h := 64.0
	hub._highlight_title.visible = title_h > 0.0
	hub._highlight_icon.visible = title_h > 0.0
	if title_h > 0.0:
		_place(hub._highlight_icon, Rect2(inner.position.x + 3, inner.position.y + 2, 18, 18), k)
		_place(hub._highlight_title, Rect2(inner.position.x + 25, inner.position.y, inner.size.x - 27, title_h), k)
		hub._highlight_title.add_theme_font_size_override("font_size", roundi(12 * k))
	var thumb_h := clampf(inner.size.y * 0.18, 48.0, 64.0) if not strip and inner.size.y >= 235.0 else 0.0
	var thumb_gap := 5.0 if thumb_h > 0 else 0.0
	var pick: Rect2
	var go: Rect2
	if strip:
		var action_w := clampf(inner.size.x * 0.31, 72.0, 168.0)
		pick = Rect2(inner.position, Vector2(inner.size.x - action_w - 6, inner.size.y))
		go = Rect2(pick.end.x + 6, inner.position.y, action_w, inner.size.y)
	else:
		go = Rect2(inner.position.x, inner.end.y - action_h, inner.size.x, action_h)
		pick = Rect2(inner.position.x, inner.position.y + title_h, inner.size.x,
			go.position.y - inner.position.y - title_h - thumb_h - thumb_gap - 6.0)
	_place(hub._highlight_pick, pick, k)
	_place(hub._mode_tiles.race, go, k)
	var short := pick.size.y < 115.0
	var inset := MIN_TOUCH + 8.0 if short else 10.0
	hub._highlight_course.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if short else HORIZONTAL_ALIGNMENT_LEFT
	hub._highlight_course.add_theme_font_size_override("font_size", roundi((16.0 if short else 23.0) * k))
	_place(hub._highlight_course, Rect2(inset, pick.size.y - (27.0 if short else 34.0),
		maxf(1.0, pick.size.x - 2.0 * inset), 26.0 if short else 32.0), k)
	_track_arrows(hub, pick, k)
	var ids: Array = hub._track_buttons.keys()
	for id in ids:
		hub._track_buttons[id].visible = false
	if thumb_h > 0:
		var start: int = maxi(ids.find(hub._featured_track), 0)
		var others: Array = []
		for step in range(1, ids.size()):
			others.append(hub._track_buttons[ids[(start + step) % ids.size()]])
		_thumb_row(others, Rect2(inner.position.x, pick.end.y + thumb_gap, inner.size.x, thumb_h), 6.0, k)


static func _thumb_row(others: Array, area: Rect2, gap: float, k: float) -> void:
	var total := others.size()
	if total == 0:
		return
	var fit := clampi(int(floor((area.size.x + gap) / (66.0 + gap))), 1, total)
	var shown: Array = others.slice(0, fit)
	var tw := (area.size.x - gap * (shown.size() - 1)) / maxf(shown.size(), 1)
	_thumb_labels(shown, tw - 14.0, k)
	for i in range(shown.size()):
		shown[i].visible = true
		_place(shown[i], Rect2(area.position.x + i * (tw + gap), area.position.y, tw, area.size.y), k)


static func _track_arrows(hub: Control, big: Rect2, k: float) -> void:
	var b := MIN_TOUCH
	var y := big.position.y + maxf(0.0, (big.size.y - b) * 0.5)
	_place(hub._thumb_prev, Rect2(big.position.x + 4.0, y, b, b), k)
	_place(hub._thumb_next, Rect2(big.end.x - b - 4.0, y, b, b), k)
	for arrow: Button in [hub._thumb_prev, hub._thumb_next]:
		arrow.visible = hub._track_buttons.size() > 1
		arrow.add_theme_font_size_override("font_size", roundi(b * 0.62 * k))


## Streckennamen stehen nur auf den kleinen Bildern, wenn jeder Name in lesbarer Größe
## (11 dp) passt; sonst bleibt die ganze Reihe ohne Schrift (das große Bild nennt die Strecke).
static func _thumb_labels(thumbs: Array, width_dp: float, k: float) -> void:
	var font: Font = load("res://assets/fonts/Nunito-Black.ttf")
	var fits := true
	for thumb in thumbs:
		if font.get_string_size(str(thumb.title), HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(11.0 * k)).x > width_dp * k:
			fits = false
	for thumb in thumbs:
		thumb.label_hidden = not fits


static func _mode_row(hub: Control, r: Rect2, k: float, compact: bool) -> void:
	var ids := ["cup", "parcours", "event"]
	var w := (r.size.x - 12.0) / 3.0
	for i in range(ids.size()):
		var tile = hub._mode_tiles[ids[i]]
		tile.compact = compact
		_place(tile, Rect2(r.position.x + i * (w + 6.0), r.position.y, w, r.size.y), k)


static func _feature_row(hub: Control, r: Rect2, k: float, compact: bool) -> void:
	var ids := ["tuning", "contests", "driver"]
	var w := (r.size.x - 16.0) / 3.0
	for i in range(3):
		var tile = hub._feature_tiles[ids[i]]
		tile.visible = true
		tile.compact = compact
		_place(tile, Rect2(r.position.x + i * (w + 8), r.position.y, w, r.size.y), k)


static func _portrait(hub: Control, r: Rect2, k: float, g: float) -> void:
	var two_columns := r.size.x >= 520.0
	# Do not squeeze a 3D stage and a legible course into half a phone.
	var modes_h := clampf(r.size.y * 0.13, 64.0, 102.0)
	var season_h := clampf(r.size.y * 0.11, 52.0, 72.0)
	var show_features := (two_columns and r.size.y >= 390.0) or (not two_columns and r.size.y >= 560.0)
	var feature_h := clampf(r.size.y * 0.11, 54.0, 78.0) if show_features else 0.0
	var top_h := r.size.y - modes_h - season_h - 2 * g - (feature_h + g if show_features else 0.0)
	if two_columns:
		var hero_w := (r.size.x - g) * 0.47
		_hero_and_rotators(hub, Rect2(r.position, Vector2(hero_w, top_h)), k)
		_highlight(hub, Rect2(r.position.x + hero_w + g, r.position.y, r.size.x - hero_w - g, top_h), k, false)
	else:
		var tight_h := 122.0
		var stage_h := maxf(52.0, minf(top_h - g - tight_h, top_h * 0.44))
		_hero_and_rotators(hub, Rect2(r.position, Vector2(r.size.x, stage_h)), k)
		_highlight(hub, Rect2(r.position.x, r.position.y + stage_h + g, r.size.x, top_h - stage_h - g), k, false)
	var y := r.position.y + top_h + g
	_mode_row(hub, Rect2(r.position.x, y, r.size.x, modes_h), k, not two_columns)
	y += modes_h + g
	for tile in hub._feature_tiles.values():
		tile.visible = show_features
	if show_features:
		_feature_row(hub, Rect2(r.position.x, y, r.size.x, feature_h), k, feature_h < 76.0)
		y += feature_h + g
	_place(hub._progress, Rect2(r.position.x, y, r.size.x, season_h), k)


static func _landscape(hub: Control, r: Rect2, k: float, g: float, short: bool) -> void:
	var left_w := r.size.x * (0.38 if short else 0.45)
	var right := Rect2(r.position.x + left_w + g, r.position.y, r.size.x - left_w - g, r.size.y)
	if short:
		var season_h := 52.0
		_hero_and_rotators(hub, Rect2(r.position, Vector2(left_w, r.size.y - season_h - g)), k)
		_place(hub._progress, Rect2(r.position.x, r.end.y - season_h, left_w, season_h), k)
		var strip_h := clampf(right.size.y * 0.46, 76.0, 118.0)
		var feature_h := clampf(right.size.y * 0.22, 54.0, 72.0)
		var modes_h := right.size.y - strip_h - feature_h - 2.0 * g
		var features := modes_h >= 64.0
		if not features:
			modes_h += feature_h + g
		_highlight(hub, Rect2(right.position, Vector2(right.size.x, strip_h)), k, true)
		_mode_row(hub, Rect2(right.position.x, right.position.y + strip_h + g, right.size.x, modes_h), k, true)
		for tile in hub._feature_tiles.values():
			tile.visible = features
		if features:
			_feature_row(hub, Rect2(right.position.x, right.end.y - feature_h, right.size.x, feature_h), k, true)
		return
	var modes_h := clampf(r.size.y * 0.14, 64.0, 104.0)
	var feature_h := clampf(r.size.y * 0.11, 56.0, 82.0)
	var season_h := clampf(r.size.y * 0.11, 58.0, 76.0)
	var top_h := r.size.y - modes_h - feature_h - season_h - 3.0 * g
	_hero_and_rotators(hub, Rect2(r.position, Vector2(left_w, top_h)), k)
	_highlight(hub, Rect2(right.position, Vector2(right.size.x, top_h)), k, false)
	var y := r.position.y + top_h + g
	_mode_row(hub, Rect2(r.position.x, y, r.size.x, modes_h), k, false)
	y += modes_h + g
	_feature_row(hub, Rect2(r.position.x, y, r.size.x, feature_h), k, feature_h < 76.0)
	_place(hub._progress, Rect2(r.position.x, y + feature_h + g, r.size.x, season_h), k)
