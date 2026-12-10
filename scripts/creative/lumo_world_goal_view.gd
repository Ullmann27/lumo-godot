extends Node3D
## The compass of seven lights on the starting island: the visible overall
## goal of Lumo World. Reads the progress of the existing chapters and regions,
## shows one crystal per light above the compass pedestal, celebrates a light
## once and opens the festival when all seven shine. Uses the World's dialog
## surface and save file; it issues no stars or XP.

const GOAL = preload("res://scripts/creative/lumo_world_goal.gd")
const ERRANDS = preload("res://scripts/creative/lumo_world_errands.gd")
const KIT = preload("res://scripts/creative/creative_kit.gd")
## Top centre of the solid compass pedestal next to the spawn.
const COMPASS := Vector3(2.45, 1.31, 4.55)
const REACH := 4.2
const POLL := 0.5
const READING_PAUSE := 2.5
const RING_RADIUS := 0.9
const RING_HEIGHT := 1.25
const DARK := Color("51606f")

var model = GOAL.new()
var world: Node3D
var kit = KIT.new()
var save_valid := true
var adopted := 0
var ring: Node3D
var gems: Dictionary = {}
var halos: Dictionary = {}
var caption: Label3D
var beam: MeshInstance3D
var cached: Dictionary = {}
var shown_lit := -1
## HUD badge: seven dots, one per light. Not a touch target.
var chip: PanelContainer
var poll_clock := 0.0
var wait_clock := 0.0
var spin := 0.0


func setup(owner_world: Node3D, saved: Variant = {}) -> bool:
	world = owner_world
	name = "WorldGoal"
	save_valid = model.restore(saved)
	if ring == null:
		_build_visuals()
	cached = counts()
	# A profile from before the compass keeps what it already earned.
	if save_valid and saved is Dictionary and saved.is_empty():
		adopted = model.adopt(cached)
	refresh()
	return save_valid


func unlocked() -> bool:
	return save_valid and is_instance_valid(world) and not bool(world.get("save_blocked"))


func to_data() -> Dictionary:
	return model.to_data()


## Progress of every light, read from the modules that own it.
func counts() -> Dictionary:
	var result: Dictionary = {}
	if not is_instance_valid(world):
		return result
	result["freunde"] = {"done": world.model.completed.size(), "total": world.STATE.MISSIONS.size()}
	var post = world.get("friend_post")
	if is_instance_valid(post) and bool(post.save_valid):
		result["post"] = {"done": post.model.completed.size(), "total": ERRANDS.ERRANDS.size()}
	var open = world.get("open_world")
	if is_instance_valid(open) and open.unlocked():
		result["karten"] = {"done": open.model.cards().size(), "total": open.model.content.get("cards", []).size()}
	result["hafen"] = _missions(world.get("sonnenhafen"))
	result["wald"] = _missions(world.get("waldheim"))
	result["stadt"] = _missions(world.get("sternenstadt"))
	result[GOAL.FESTIVAL] = {"done": shells(), "total": GOAL.GIFT_SHELLS}
	return result


func _missions(region: Variant) -> Dictionary:
	if not is_instance_valid(region) or not region.unlocked():
		return {}
	var done := 0
	var all: Array = region.model.mission_ids()
	for mission_id in all:
		if region.model.state(mission_id) == "done":
			done += 1
	return {"done": done, "total": all.size()}


func shells() -> int:
	var harbour = world.get("sonnenhafen") if is_instance_valid(world) else null
	return int(harbour.wallet) if is_instance_valid(harbour) and harbour.unlocked() else 0


func hud_text() -> String:
	return model.hud_text(cached) if unlocked() else ""


func available(at: Vector3) -> bool:
	if not unlocked() or bool(world.driving) or not at.is_finite():
		return false
	return Vector2(at.x - COMPASS.x, at.z - COMPASS.z).length() <= REACH and absf(at.y) <= 3.0


func action_label(at: Vector3) -> String:
	return "Lichterkompass" if available(at) else ""


func interact(at: Vector3) -> bool:
	if not available(at) or bool(world.paused):
		return false
	open_overview()
	return true


func map_places() -> Array[Dictionary]:
	return [{"id": "goal_compass", "title": "Lichterkompass", "at": Vector3(COMPASS.x, 0, COMPASS.z), "view": Rect2(COMPASS.x - 40, COMPASS.z - 30, 80, 60)}]


# --- World picture ---------------------------------------------------------------


func _build_visuals() -> void:
	ring = Node3D.new()
	ring.name = "CompassLights"
	ring.position = COMPASS + Vector3.UP * RING_HEIGHT
	add_child(ring)
	var crystal := SphereMesh.new()
	crystal.radius = 0.2
	crystal.height = 0.58
	crystal.radial_segments = 4
	crystal.rings = 1
	var glow := SphereMesh.new()
	glow.radius = 0.34
	glow.height = 0.68
	glow.radial_segments = 12
	glow.rings = 6
	var all := GOAL.LIGHTS
	for index in range(all.size()):
		var angle := TAU * float(index) / float(all.size())
		var at := Vector3(sin(angle), 0, cos(angle)) * RING_RADIUS
		var gem := MeshInstance3D.new()
		gem.name = "Light_" + str(all[index].id)
		gem.mesh = crystal
		gem.position = at
		gem.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ring.add_child(gem)
		gems[str(all[index].id)] = gem
		var halo := MeshInstance3D.new()
		halo.name = "Halo_" + str(all[index].id)
		halo.mesh = glow
		halo.position = at
		halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		halo.material_override = _halo_material(Color(str(all[index].color)))
		halo.visible = false
		ring.add_child(halo)
		halos[str(all[index].id)] = halo
	var column := CylinderMesh.new()
	column.top_radius = 0.34
	column.bottom_radius = 0.12
	column.height = 26.0
	column.radial_segments = 12
	column.cap_top = false
	column.cap_bottom = false
	beam = MeshInstance3D.new()
	beam.name = "FestivalBeam"
	beam.mesh = column
	beam.position = COMPASS + Vector3.UP * (RING_HEIGHT + 13.0)
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam.material_override = _halo_material(Color("fff3c4"), 0.2)
	beam.visible = false
	add_child(beam)
	var art = world.get("art") if is_instance_valid(world) else null
	if art != null:
		caption = art._sign(self, "Lichterkompass", COMPASS + Vector3.UP * (RING_HEIGHT + 0.85), Color("fff3c4"))
		caption.font_size = 30
		caption.name = "CompassCaption"


func _halo_material(color: Color, alpha := 0.1) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = Color(color.r, color.g, color.b, alpha)
	return mat


func _gem_material(color: Color, lit: bool) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	if lit:
		# Saturated body, moderate glow: the light keeps its own colour
		# instead of burning out to white in daylight.
		var body := Color.from_hsv(color.h, minf(1.0, color.s * 1.5 + 0.12), color.v * 0.86)
		mat.albedo_color = body
		mat.roughness = 0.25
		mat.emission_enabled = true
		mat.emission = body
		mat.emission_energy_multiplier = 0.75
	else:
		mat.albedo_color = Color(DARK.r, DARK.g, DARK.b, 0.62)
		mat.roughness = 0.35
		mat.metallic = 0.2
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return mat


## Crystals, caption and beam follow the counted progress, also after a restart.
func refresh() -> void:
	var lit := 0
	for entry in model.evaluate(cached):
		var id := str(entry.id)
		var shines := bool(entry.lit)
		lit += 1 if shines else 0
		if gems.has(id):
			gems[id].material_override = _gem_material(Color(str(entry.color)), shines)
			halos[id].visible = shines
	shown_lit = lit
	if is_instance_valid(caption):
		caption.text = "Lichterkompass · %d/%d" % [lit, GOAL.LIGHTS.size()]
	if is_instance_valid(beam):
		beam.visible = lit == GOAL.LIGHTS.size()


func tick(_at: Vector3, delta: float) -> void:
	if not is_instance_valid(world):
		return
	if is_instance_valid(ring) and not bool(world.reduced_motion):
		spin += delta
		ring.rotation.y = spin * (0.55 if shown_lit == GOAL.LIGHTS.size() else 0.22)
		for id in gems:
			gems[id].rotation.y = -spin * 1.4
	poll_clock += delta
	if poll_clock < POLL:
		return
	poll_clock = 0.0
	var before := model.lit_count(cached)
	cached = counts()
	if model.lit_count(cached) != shown_lit:
		refresh()
	if model.lit_count(cached) != before:
		world._update_mission()
	if not unlocked():
		return
	var fresh := model.newly_lit(cached)
	if fresh.is_empty() and not model.festival_due(cached):
		wait_clock = 0.0
		return
	# Leave the message of the finished task readable before the light answers.
	wait_clock += POLL
	if wait_clock < READING_PAUSE:
		return
	wait_clock = 0.0
	if not fresh.is_empty():
		_celebrate(fresh[0])
	else:
		_festival()


func _celebrate(entry: Dictionary) -> void:
	if not model.mark_seen(str(entry.id)):
		return
	if not world._save():
		model.seen.erase(str(entry.id))
		return
	var lit := model.lit_count(cached)
	world.status_label.text = "Das %s leuchtet jetzt am Lichterkompass! %d von %d Lichtern. %s" % [
		str(entry.title), lit, GOAL.LIGHTS.size(), _onward()]
	if not bool(world.driving):
		world.fox.gesture("celebrate")
	world.wonder.celebrate(world._active_position() + Vector3.UP * 1.6)
	world._update_mission()


func _onward() -> String:
	var following := model.next_step(cached)
	if following.is_empty():
		return "Geh zum Kompass auf der Schatzinsel."
	return "Als Nächstes: %s (%s)." % [str(following.title), str(following.where)]


func _festival() -> void:
	if not model.mark_festival(cached):
		return
	if not world._save():
		model.festival_seen = false
		return
	if not bool(world.driving):
		world.fox.gesture("celebrate")
	world.wonder.celebrate(world._active_position() + Vector3.UP * 1.6)
	world._open_dialog(
		"Das Fest der sieben Lichter",
		"Alle sieben Lichter leuchten am Kompass. Du hast Freunden geholfen, Post ausgetragen, Figurenkarten gesammelt, "
		+ "dem Hafen, dem Wald und der Stadt geholfen und deine Muscheln geteilt.\n\n"
		+ "Du bist jetzt Hüter der sieben Lichter. Der Lichtstrahl über der Schatzinsel bleibt und ist von weit her zu sehen.\n\n"
		+ "Deine Welt bleibt offen: Im Kontor von Sonnenhafen warten neue Lieferungen, in deinem Dorf kannst du weiterbauen, "
		+ "und alle Freunde freuen sich über einen Besuch."
	)
	world.modal_box.add_child(_lights_row())
	world.modal_box.add_child(KIT.button("Welt weiter erkunden", world._close_dialog, 200, Color("1b7d63")))
	world._update_mission()


# --- Overview --------------------------------------------------------------------


func _lights_row(dot_size := 26.0, gap := 8) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.name = "CompassLightsRow"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", gap)
	for entry in model.evaluate(cached):
		var dot := Panel.new()
		dot.name = "Dot_" + str(entry.id)
		dot.custom_minimum_size = Vector2.ONE * dot_size
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dot.set_meta("lit", bool(entry.lit))
		var style := StyleBoxFlat.new()
		style.set_corner_radius_all(int(dot_size * 0.5))
		style.bg_color = Color(str(entry.color)) if bool(entry.lit) else Color("2a3d50")
		style.border_color = Color(str(entry.color)) if bool(entry.lit) else Color("6d7f90")
		style.set_border_width_all(2 if dot_size >= 20.0 else 1)
		dot.add_theme_stylebox_override("panel", style)
		row.add_child(dot)
	return row


## Small always-visible badge for the HUD. It shows the goal without adding a
## line to the mission text.
func build_chip() -> PanelContainer:
	chip = PanelContainer.new()
	chip.name = "CompassChip"
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := KIT.tinted_panel(Color("102c42"), Color("7bdfa7"), 11)
	style.content_margin_left = 9
	style.content_margin_right = 9
	style.content_margin_top = 4
	style.content_margin_bottom = 4
	chip.add_theme_stylebox_override("panel", style)
	refresh_chip()
	return chip


func refresh_chip() -> void:
	if not is_instance_valid(chip):
		return
	for child in chip.get_children():
		chip.remove_child(child)
		child.queue_free()
	chip.visible = unlocked()
	chip.tooltip_text = hud_text()
	chip.add_child(_lights_row(12.0, 5))


func open_overview(message := "") -> void:
	if not is_instance_valid(world):
		return
	cached = counts()
	refresh()
	var lit := model.lit_count(cached)
	var intro := "Sieben Lichter gehören zu dieser Welt. Jedes leuchtet, wenn du einem Teil der Welt geholfen hast. Leuchten alle sieben, feiert die Welt das Fest der Lichter."
	if model.festival_seen:
		intro = "Alle sieben Lichter leuchten. Das Fest ist gefeiert, und deine Welt bleibt offen."
	if not message.is_empty():
		intro = message + "\n\n" + intro
	world._open_dialog("Lichterkompass · %d von %d · %s" % [lit, GOAL.LIGHTS.size(), model.rank(cached)], intro)
	world.modal_box.add_child(_lights_row())
	for entry in model.evaluate(cached):
		world.modal_box.add_child(_light_card(entry))
	var gift: Dictionary = model.evaluate(cached).back()
	if not bool(gift.lit):
		var owned := shells()
		var give: Button = KIT.button("%d Muscheln schenken" % GOAL.GIFT_SHELLS, _give, 220, Color("b8762a"))
		give.name = "CompassGiftButton"
		give.disabled = not unlocked() or not model.can_give(owned)
		world.modal_box.add_child(give)
		var note := KIT.label(
			"Du hast %d Muscheln. Muscheln sind Spielmünzen dieser Welt, kein echtes Geld." % owned
			if owned >= GOAL.GIFT_SHELLS else
			"Du hast %d Muscheln, es fehlen noch %d. Im Kontor von Sonnenhafen gibt es Muscheln für jede Lieferung." % [owned, GOAL.GIFT_SHELLS - owned], 16)
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		world.modal_box.add_child(note)
	world.modal_box.add_child(KIT.button("Weiter erkunden", world._close_dialog, 180))


func _light_card(entry: Dictionary) -> PanelContainer:
	var lit := bool(entry.lit)
	var color := Color(str(entry.color))
	var card := PanelContainer.new()
	card.name = "CompassLight_" + str(entry.id)
	card.add_theme_stylebox_override("panel", KIT.tinted_panel(Color("163a52") if lit else Color("12283a"), color if lit else Color("4d6072"), 14))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	card.add_child(box)
	var progress := "%d/%d %s" % [int(entry.done), int(entry.total), str(entry.unit)]
	if int(entry.total) <= 0:
		progress = "noch nicht geöffnet"
	var heading := KIT.label("%s · %s" % [str(entry.title), "leuchtet" if lit else progress], 19)
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	heading.add_theme_color_override("font_color", color if lit else Color("d7e4ef"))
	box.add_child(heading)
	var detail := KIT.label("%s · geschafft" % str(entry.where) if lit else "%s: %s" % [str(entry.where), str(entry.how)], 16)
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(detail)
	return card


## Shells leave the wallet only together with a saved Festlicht.
func _give() -> void:
	var harbour = world.get("sonnenhafen")
	if not unlocked() or not is_instance_valid(harbour) or not harbour.unlocked():
		return
	var before := int(harbour.wallet)
	if not model.give(before):
		return
	harbour.wallet = before - GOAL.GIFT_SHELLS
	if not world._save():
		harbour.wallet = before
		model.gift_given = false
		open_overview("Speichern hat noch nicht geklappt. Deine Muscheln bleiben bei dir.")
		return
	world._close_dialog()
	cached = counts()
	refresh()
	world._update_mission()
	world.status_label.text = "Danke! %d − %d = %d Muscheln. Die Laternen für das Fest sind bezahlt." % [before, GOAL.GIFT_SHELLS, int(harbour.wallet)]
