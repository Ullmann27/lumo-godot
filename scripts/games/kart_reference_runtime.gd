extends Node3D
const FORK = preload("res://scripts/games/kart_fork.gd")
## One race-clock owner for water gates, shark animation/contact and jump aid.
## No independent AnimationPlayer timers or invisible attack triggers exist.
const RULES = preload("res://scripts/games/kart_reference_rules.gd")
const PRECISION = preload("res://scripts/games/kart_precision_jump.gd")
const LIGHTING = preload("res://scripts/games/kart_reference_lighting.gd")
const SPEED_MEASUREMENT = preload("res://scripts/games/kart_speed_measurement.gd")
const BAY_VISUALS = preload("res://scripts/games/kart_reference_bay_visuals.gd")
const WATER_STREAMS = preload("res://scripts/games/kart_water_window_streams.gd")
const WET_LANES = preload("res://scripts/games/kart_water_lane_marks.gd")
var world: Variant
var course: Dictionary = {}
const FOX_LINE = preload("res://scripts/games/kart_fox_line.gd")
var fox_line: FOX_LINE
var crossing_times := {}
var last_station := -1.0
var crane_start := -1.0
var shark: Node3D
var shark_mouth: Node3D
var shark_jaw: Node3D
var warning_fin: MeshInstance3D
var shark_signal: Label3D
var splash_rings: Array[MeshInstance3D] = []
var signals: Array[Label3D] = []
var jets: Array[MeshInstance3D] = []
var wet_lanes: Array[MeshInstance3D] = []
var target_marker: Node3D
var target_ring: MeshInstance3D
var target_label: Label3D
var previous_positions: Dictionary = {}
var contact_cooldowns: Dictionary = {}
var ring_passes: Dictionary = {}
var completed_bays: Dictionary = {}
var evidence: Array[Dictionary] = []
var last_seconds: float = 0.0
var catch_until: float = -1.0
var caught_position: Vector3 = Vector3.ZERO
var caught_basis: Basis = Basis.IDENTITY
var last_warning: String = ""
var measured_peak_ratio: float = 0.0
var measured_peak_mps: float = 0.0
var measured_normal_mps: float = 0.0
var previous_sample_position: Vector3 = Vector3.ZERO
var previous_sample_valid: bool = false
var _reference_samples: int = 0
var _normal_meter = SPEED_MEASUREMENT.new()
var _peak_meter = SPEED_MEASUREMENT.new()
var raw_normal_candidate_maximum: Dictionary = {}
var normal_maximum_window: Dictionary = {}
var peak_maximum_window: Dictionary = {}


func setup(race_world: Variant) -> void:
	name = "ReferenceCourseRuntime"
	world = race_world
	course = RULES.data(world)
	LIGHTING.prepare(world)
	_build_water()
	_build_shark()
	_build_target()


static func _material(color: Color, emission: bool = false) -> StandardMaterial3D:
	var result := StandardMaterial3D.new()
	result.albedo_color = color
	result.roughness = 0.35
	if emission:
		result.emission_enabled = true
		result.emission = color
		result.emission_energy_multiplier = 0.55
	return result


static func _sphere(parent: Node3D, at: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.5
	mesh.height = 1.0
	mesh.radial_segments = 24
	mesh.rings = 12
	node.mesh = mesh
	node.material_override = _material(color)
	node.position = at
	node.scale = size
	parent.add_child(node)
	return node


static func _label(parent: Node3D, text: String, at: Vector3, size: float) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.position = at
	label.pixel_size = size
	label.font_size = 64
	label.outline_size = 10
	label.outline_modulate = Color("10263b")
	label.no_depth_test = false
	parent.add_child(label)
	return label


func _build_water() -> void:
	var zone: Dictionary = course.get("water_window", {})
	if zone.is_empty():
		return
	var plane: float = float(zone.get("plane", (float(zone.start) + float(zone.end)) * 0.5))
	var basis: Basis = world.frame(plane)
	var width: float = float(world.road_width_at(plane))
	var sign_mesh := BoxMesh.new()
	sign_mesh.size = Vector3(3.3, 1.9, 0.22)
	var sign_material: StandardMaterial3D = _material(Color("122b40"))
	var nozzle_mesh := CylinderMesh.new()
	nozzle_mesh.top_radius = 0.43
	nozzle_mesh.bottom_radius = 0.35
	nozzle_mesh.height = 0.90
	nozzle_mesh.radial_segments = 20
	var nozzle_material: StandardMaterial3D = _material(Color("31566a"))
	nozzle_material.metallic = 0.45
	for lane_index in range(3):
		var lane: float = (float(lane_index) - 1.0) * width / 3.0
		var signal_centre: Vector3 = world.position_at(plane, lane) + basis.y * 5.5 + basis.z * 0.66
		var plate := MeshInstance3D.new()
		plate.name = "WaterLaneSignal%d" % lane_index
		plate.mesh = sign_mesh
		plate.material_override = sign_material
		plate.transform = Transform3D(basis, signal_centre)
		add_child(plate)
		var label: Label3D = _label(self, "↓", signal_centre + basis.z * 0.13, 0.021)
		label.basis = basis
		label.outline_size = 5
		signals.append(label)
		var nozzle := MeshInstance3D.new()
		nozzle.name = "WaterLaneNozzle%d" % lane_index
		nozzle.mesh = nozzle_mesh
		nozzle.material_override = nozzle_material
		nozzle.transform = Transform3D(basis, world.position_at(plane, lane) + basis.y * 4.85)
		add_child(nozzle)
		# Sparse water strands retain the real contact footprint and let the
		# player see the exit; phase and visibility remain owned by water_state.
		var stream: MeshInstance3D = WATER_STREAMS.build()
		stream.transform = Transform3D(basis, world.position_at(plane, lane) + basis.y * 2.3)
		add_child(stream)
		jets.append(stream)
		wet_lanes.append(WET_LANES.build(self, world, zone, lane_index))


func _build_shark() -> void:
	if course.get("shark_bay", {}).is_empty():
		return
	var visual: Dictionary = BAY_VISUALS.create_shark(self)
	shark = visual.body
	shark_mouth = visual.mouth
	shark_jaw = visual.jaw
	# The warning fin has no hitbox; contact remains the visible mouth above.
	warning_fin = BAY_VISUALS.create_warning_fin(self)
	var bay: Dictionary = course.shark_bay
	var cue_distance: float = float(bay.take_off) - 13.0
	# Keep the complete warning outside the actual deck. The previous long,
	# world-sized label crossed the driving view and the minimap in real captures.
	var board := Node3D.new()
	board.name = "SharkSignalBoard"
	board.transform = Transform3D(world.frame(cue_distance),
		world.position_at(cue_distance, float(world.road_width_at(cue_distance)) * 0.5 + 3.0))
	add_child(board)
	for part: Dictionary in [
		{"name": "Post", "size": Vector3(0.14, 3.2, 0.14), "at": Vector3(0, 1.6, 0)},
		{"name": "Panel", "size": Vector3(3.2, 1.65, 0.16), "at": Vector3(0, 3.2, 0)},
	]:
		var mesh := BoxMesh.new()
		mesh.size = part.size
		var piece := MeshInstance3D.new()
		piece.name = part.name
		piece.mesh = mesh
		piece.position = part.at
		piece.material_override = _material(Color("10263b"))
		piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		board.add_child(piece)
	shark_signal = _label(board, "FENSTER\nPRÜFEN", Vector3(0, 3.2, 0.10), 0.008)
	shark_signal.name = "SharkTimingCue"
	for index in range(3):
		var ring := MeshInstance3D.new()
		var shape := TorusMesh.new()
		shape.inner_radius = 1.8 + index * 1.1
		shape.outer_radius = shape.inner_radius + 0.11
		shape.rings = 32
		shape.ring_segments = 6
		ring.mesh = shape
		ring.material_override = _material(Color("cdf6f1"))
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(ring)
		splash_rings.append(ring)


func _build_target() -> void:
	target_marker = Node3D.new()
	target_marker.name = "ActualLandingPrediction"
	add_child(target_marker)
	target_marker.visible = false
	target_ring = MeshInstance3D.new()
	var ring := TorusMesh.new()
	ring.inner_radius = 0.70
	ring.outer_radius = 0.91
	ring.rings = 24
	ring.ring_segments = 10
	target_ring.mesh = ring
	target_ring.material_override = _material(Color("45e07a"), true)
	target_marker.add_child(target_ring)
	target_label = _label(target_marker, "ZIEL", Vector3(0, 1.8, 0), 0.018)
	target_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED


func holding_player(seconds: float) -> bool:
	return catch_until >= 0.0 and seconds < catch_until


func _shark_transform(seconds: float) -> Transform3D:
	var bay: Dictionary = course.get("shark_bay", {})
	var d: float = float(bay.get("attack_distance", bay.get("ring_distance", 0.0)))
	var basis: Basis = world.frame(d)
	var state: Dictionary = RULES.shark_state(bay, seconds)
	var at: Vector3 = world.position_at(d)
	at.y = lerpf(float(bay.get("sea_level", -2.5)) - 4.8, at.y + float(bay.get("attack_height", 7.0)), float(state.rise))
	return Transform3D(basis, at)


func _mouth_at(seconds: float) -> Vector3:
	return _shark_transform(seconds) * shark_mouth.position


func _ring_transform() -> Transform3D:
	var bay: Dictionary = course.shark_bay
	var d: float = float(bay.ring_distance)
	return Transform3D(world.frame(d), world.position_at(d) + Vector3.UP * float(bay.ring_height))


func sync_visuals(game: Variant, delta: float = 0.0) -> void:
	# A capture/restore can synchronise the visible state without running a
	# second contact query, advancing an actor, emitting audio or measuring speed.
	if not is_instance_valid(game.player):
		return
	LIGHTING.update(world, float(game.distance), delta)
	var seconds: float = float(game.elapsed)
	var valley = world.get_node_or_null("Valley")
	if valley != null:
		valley.sync(world, seconds, game.distance, float(world.get_meta("crane_lift", 0.0)))
	_update_water_visuals(seconds)
	if is_instance_valid(shark):
		shark.transform = _shark_transform(seconds)
		var state: Dictionary = RULES.shark_state(course.shark_bay, seconds)
		shark_jaw.rotation.x = float(state.jaw) * 0.20
		BAY_VISUALS.animate_shark(shark, seconds, state)
		BAY_VISUALS.advance_fire(world, seconds)
		_update_shark_cues(seconds, state)
	_update_prediction(game)


func advance_race(game: Variant, delta: float) -> void:
	if not is_instance_valid(game.player) or game.paused:
		return
	if world.track_id == "tiefenrausch":
		var lead: float = game.distance
		for i in range(game.opponents.size()):
			lead = maxf(lead, game.opponent_distances[i])
		if lead >= world.length and crane_start < 0 and game.mode != "time_trial":
			crane_start = game.elapsed
		var lift := smoothstep(0.0, 2.0, float(game.elapsed) - crane_start) if crane_start >= 0 else 0.0
		world.set_meta("crane_lift", lift)
	sync_visuals(game, delta)
	if is_instance_valid(game.kart_audio):
		var selected_score: String = game.kart_audio.update_reference_course(world)
		if not selected_score.is_empty():
			evidence.append({"event": "course_music_transition", "actor": -1,
				"time": game.elapsed, "distance": game.previous_road_distance, "score": selected_score,
				"crossfade_seconds": 1.2, "audio_output_measured": false})
	var seconds: float = float(game.elapsed)
	if not game.racing or game.finished:
		_previous(game)
		last_seconds = seconds
		return
	if catch_until >= 0.0:
		if seconds >= catch_until:
			_rescue_player(game)
		else:
			var u: float = clampf(1.0 - (catch_until - seconds) / 0.70, 0.0, 1.0)
			# The real swept hit has already happened. The short held reaction
			# keeps the kart outside the rising body, with its nose at the mouth,
			# instead of letting the shark mesh swallow the seated driver.
			var attack_frame: Basis = world.frame(float(course.shark_bay.attack_distance))
			var contact_pose: Vector3 = _mouth_at(seconds) + attack_frame.z * 2.05 - Vector3.UP * 0.60
			game.player.position = caught_position.lerp(contact_pose, smoothstep(0.0, 0.30, u))
			game.player.position += Vector3.UP * sin(PI * u) * 0.35
			game.player.basis = caught_basis.rotated(caught_basis.z, sin(PI * u) * 0.20)
	else:
		_check_actor(game, -1, game.player, float(game.distance))
	for index in range(game.opponents.size()):
		_check_actor(game, index, game.opponents[index], float(game.opponent_distances[index]))
	_measure(game, delta)
	_previous(game)
	last_seconds = seconds


func _previous(game: Variant) -> void:
	previous_positions[-1] = game.player.position + Vector3.UP * 0.8
	for index in range(game.opponents.size()):
		previous_positions[index] = game.opponents[index].position + Vector3.UP * 0.8


func _update_water_visuals(seconds: float) -> void:
	var zone: Dictionary = course.get("water_window", {})
	for index in range(signals.size()):
		var state: Dictionary = RULES.water_state(zone, seconds, index)
		var recovery: bool = str(state.phase) == "recovery"
		signals[index].text = "×" if bool(state.active) else ("!" if bool(state.warn) else ("↓ ≈" if recovery else "↓"))
		signals[index].modulate = Color("ff5555") if bool(state.active) else (Color("ffd15c") if bool(state.warn) else (Color("80d7e7") if recovery else Color("75f5b8")))
		jets[index].visible = bool(state.active)
		if jets[index].visible:
			WATER_STREAMS.update(jets[index], seconds)
		WET_LANES.update(wet_lanes[index], state, seconds)


func _update_shark_cues(seconds: float, state: Dictionary) -> void:
	var at: Vector3 = world.position_at(float(course.shark_bay.attack_distance))
	at.y = float(course.shark_bay.get("sea_level", -2.5)) + 0.05
	var frame: Basis = world.frame(float(course.shark_bay.attack_distance))
	warning_fin.transform = Transform3D(frame, at + frame.x * sin(seconds * 1.7) * 1.3)
	warning_fin.visible = str(state.phase) in ["prepare", "warning"]
	shark_signal.text = "! HAI\nBEREIT" if str(state.phase) == "warning" else ("× HAI\nSPRINGT" if bool(state.active) else "FENSTER\nPRÜFEN")
	shark_signal.modulate = Color("ffca56") if str(state.phase) == "warning" else (Color("ff5656") if bool(state.active) else Color("75efcf"))
	for index in range(splash_rings.size()):
		var wave: MeshInstance3D = splash_rings[index]
		wave.position = at + Vector3.UP * (0.025 * index)
		var pulse: float = fposmod(seconds * (1.8 if bool(state.active) else 0.65) + index * 0.24, 1.0)
		wave.scale = Vector3.ONE * (0.75 + pulse * (1.6 if bool(state.active) else 0.55))
		wave.visible = str(state.phase) != "rest"


func _check_actor(game: Variant, index: int, actor: Node3D, progress: float) -> void:
	var seconds: float = float(game.elapsed)
	var at: Vector3 = actor.position + Vector3.UP * 0.8
	var previous: Vector3 = previous_positions.get(index, at)
	var local: float = fposmod(progress, float(world.length))
	_sample_branch(game, actor, index, local, progress)
	if index == -1 and world.track_id == "apex_lagune":
		var lap := floori(progress/world.length)
		if game.setup_snapshot.get("fox_line",true):
			if not is_instance_valid(fox_line):
				fox_line = FOX_LINE.new()
				add_child(fox_line)
				fox_line.build(game,self)
			fox_line.tick(game,self,local,lap)
		var edge: Dictionary = world.get_meta(FORK.KEY)
		if local - last_station < 5.0 and last_station < edge.start and local >= edge.start:
			crossing_times[lap] = {"start":seconds,"resets":game.reset_count}
		if last_station < edge.end and local >= edge.end and crossing_times.has(lap):
			var entry: Dictionary = crossing_times[lap]
			evidence.append({"event":"bay_split","actor":-1,"time":seconds,"seconds":seconds-entry.start,
				"clean":entry.resets==game.reset_count,"lap":lap,"pier":completed_passages.has(Vector2i(-1,lap)),
				"ring_landing":completed_bays.has("-1:%d" % lap)})
			crossing_times.erase(lap)
		last_station = local
	if world.track_id == "apex_lagune" and FORK.on_branch(world, local, game.lane if index == -1 else game.opponent_lanes[index]):
		return
	if seconds < float(contact_cooldowns.get(index, -1.0)):
		return
	var water: Dictionary = course.get("water_window", {})
	if not water.is_empty() and local >= float(water.start) and local <= float(water.end):
		var plane: float = float(water.get("plane", (float(water.start) + float(water.end)) * 0.5))
		var basis: Basis = world.frame(plane)
		var hit_lane: int = -1
		for lane_index in range(3):
			var phase: Dictionary = RULES.water_state(water, seconds, lane_index)
			if not bool(phase.active):
				continue
			var side: float = (float(lane_index) - 1.0) * world.road_width_at(plane) / 3.0
			var centre: Vector3 = world.position_at(plane, side) + basis.y * 2.3
			if RULES.swept_contact(basis.inverse() * previous, basis.inverse() * at,
				basis.inverse() * centre, basis.inverse() * centre, Vector3(2.2, 2.3, 0.70) + Vector3.ONE * RULES.CONTACT_RADIUS):
				hit_lane = lane_index
				break
		if hit_lane >= 0:
			contact_cooldowns[index] = seconds + 1.4
			if index == -1:
				game.speed *= 0.68
				game.physical_velocity *= 0.68
				game.hit_timer = maxf(float(game.hit_timer), 0.25)
				game.message.text = "Wasser erwischt! Achte auf den grünen Pfeil."
				game._sound_effect("splash")
			else:
				game.opponent_stuns[index] = maxf(float(game.opponent_stuns[index]), 0.45)
			evidence.append({"event": "water_contact", "actor": index, "time": seconds, "lane": hit_lane})
	var bay: Dictionary = course.get("shark_bay", {})
	if bay.is_empty() or not is_instance_valid(shark):
		return
	var key: String = "%d:%d" % [index, floori(progress / float(world.length))]
	if RULES.ring_crossing(previous, at, _ring_transform(), float(bay.ring_radius)):
		ring_passes[key] = true
		evidence.append({"event": "ring_pass", "actor": index, "time": seconds})
	if local > float(bay.gap_end) + 3.0 and local < float(bay.gap_end) + 40.0 and ring_passes.has(key) and not completed_bays.has(key):
		var landed: bool = not game.airborne if index == -1 else false
		if index >= 0:
			var flight: Variant = actor.get_meta(&"lumo_ballistic_flight") if actor.has_meta(&"lumo_ballistic_flight") else null
			landed = (flight == null or not bool(flight.active)) and str(actor.get_meta(&"lumo_flight_result", "")) == PRECISION.LANDING_ZONE
		if landed:
			completed_bays[key] = true
			evidence.append({"event": "shark_bay_success", "actor": index, "time": seconds})
			if index == -1:
				game.message.text = "Feuerring geschafft! Sauber gelandet!"
	if local < float(bay.take_off) - 40.0 or local > float(bay.gap_end) + 5.0:
		return
	var state: Dictionary = RULES.shark_state(bay, seconds)
	if index == -1 and local < float(bay.take_off):
		var warning: String = str(state.phase)
		if warning != last_warning:
			last_warning = warning
			if warning == "warning":
				game.message.text = "Die Flosse taucht auf! Schau auf das Sprungfenster."
				game._sound_effect("countdown")
	var previous_state: Dictionary = RULES.shark_state(bay, last_seconds)
	if not bool(state.active) and not bool(previous_state.active):
		return
	var mouth: Vector3 = _mouth_at(seconds)
	var mouth_before: Vector3 = _mouth_at(last_seconds)
	var basis: Basis = world.frame(float(bay.attack_distance))
	var radii := Vector3(1.60, 1.25, 0.62) + Vector3.ONE * RULES.CONTACT_RADIUS
	if not RULES.swept_contact(basis.inverse() * previous, basis.inverse() * at,
		basis.inverse() * mouth_before, basis.inverse() * mouth, radii):
		return
	contact_cooldowns[index] = seconds + 4.0
	ring_passes.erase(key)
	evidence.append({"event": "shark_contact", "actor": index, "time": seconds,
		"kart_position": at, "mouth_position": mouth, "phase": str(state.phase)})
	if index == -1:
		catch_until = seconds + 0.70
		caught_position = game.player.position
		caught_basis = game.player.basis
		game.speed = 0.0
		game.physical_velocity = Vector3.ZERO
		game.hit_timer = 0.95
		game.ghost_valid = false
		game.message.text = "Erwischt! Die Wolke bringt dich sicher weiter."
		game._sound_effect("collision")
	else:
		var target: float = float(bay.respawn)
		game.opponent_distances[index] = progress - local + target
		game.opponent_headings[index] = game._heading(target)
		game.opponent_lanes[index] = 0.0
		actor.transform = world.reset_transform(target)
		actor.set_motion(8.0, 0.0, false, false)
		game.opponent_stuns[index] = 0.7
		if actor.has_meta(&"lumo_ballistic_flight"):
			actor.get_meta(&"lumo_ballistic_flight").active = false


func _rescue_player(game: Variant) -> void:
	var bay: Dictionary = course.shark_bay
	var target: float = float(bay.respawn)
	game.distance = float(game.distance) - fposmod(float(game.distance), float(world.length)) + target
	game.previous_road_distance = target
	game.player.transform = world.reset_transform(target)
	game.player_heading = game._heading(target)
	game.lane = 0.0
	game.speed = 8.0
	game.physical_velocity = -game.player.basis.z * 8.0
	game.vertical_speed = 0.0
	game.air_time = 0.0
	game.airborne = false
	game.precision_kicker = {}
	game.spatial_flight = {}
	game.air_trick = {}
	game.open_edge_fall = false
	game.offroad_seconds = 0.0
	game.reset_count += 1
	game.player_grace_time = maxf(float(game.player_grace_time), 2.5)
	game.shield_time = maxf(float(game.shield_time), 2.5)
	game.message.text = "Wieder sicher auf der Strecke! Weiter geht's."
	catch_until = -1.0
	previous_sample_valid = false
	evidence.append({"event": "shark_safe_reset", "actor": -1, "time": game.elapsed, "distance": target})


func _update_prediction(game: Variant) -> void:
	target_marker.visible = false
	if FORK.on_branch(world, game.previous_road_distance, game.lane):
		return
	if game.airborne or not game.racing or game.finished or holding_player(float(game.elapsed)):
		return
	for kicker: Dictionary in world.action.get("kickers", []):
		if not bool(kicker.get("spatial_jump", false)):
			continue
		var lead: float = float(kicker.take_off) - float(game.previous_road_distance)
		if lead < 0.0 or lead > 75.0:
			continue
		var result: Dictionary = RULES.jump_prediction(world, kicker, game.player.position, game.physical_velocity)
		target_marker.visible = true
		var landing: Transform3D = RULES.landing_frame(world, kicker)
		target_marker.transform = Transform3D(landing.basis, result.position + landing.basis.y * 0.10)
		var material: StandardMaterial3D = target_ring.material_override
		var color: Color = PRECISION.hint(str(result.status)).color
		material.albedo_color = color
		material.emission = color
		target_label.text = "ZIEL PASST" if bool(result.reachable) else str(PRECISION.hint(str(result.status)).text)
		return


## Static island contact is reported from the actual swept road constraint.
## One scrape cannot emit a new penalty/sound on every physics substep.
func harbor_contact(game: Variant, impact: float) -> void:
	var now: float = float(game.elapsed)
	if impact < 1.0 or now < float(contact_cooldowns.get("harbor_player", -1.0)):
		return
	contact_cooldowns["harbor_player"] = now + 0.6
	game.speed *= 0.82
	game.physical_velocity *= 0.82
	game.wall_contacts += 1
	game.message.text = "Hafenkante! Wähle deinen Weg vor der Insel."
	game._sound_effect("collision")
	evidence.append({"event": "harbor_island_contact", "actor": -1, "time": now,
		"impact_mps": impact, "speed_after": game.speed,
		"position": game.player.position, "distance": game.previous_road_distance})


func _measure(game: Variant, delta: float) -> void:
	var current: Vector3 = game.player.position
	var path_metres: float = current.distance_to(previous_sample_position) if previous_sample_valid else 0.0
	var normal_qualified: bool = false
	var peak_qualified: bool = false
	var gameplay_factor: float = 1.0
	if previous_sample_valid and delta > 0.0 and not game.airborne and not holding_player(float(game.elapsed)):
		var measured: float = path_metres / delta
		# Rescue/restore movement never qualifies as a speed measurement.
		if measured <= maxf(10.0, absf(float(game.speed)) * 1.12):
			var reference: float = RULES.reference_speed(game.kart_factors)
			var d: float = float(game.previous_road_distance)
			var factor: float = RULES.speed_factor(world, d)
			var legacy_candidate: bool = factor < 1.001 and absf(float(game.speed) - reference) < reference * 0.015 and game.boost_time <= 0.0 and game.hit_timer <= 0.0 and absf(float(game.steering)) < 0.04 and absf(world.frame(d).z.y) < 0.02
			if legacy_candidate:
				gameplay_factor = float(game._gameplay_speed_factor()) * float(world.dive_factor(d))
				# Retain the old instantaneous candidate and its conditions. It
				# is diagnostic evidence, never silently clamped to a target.
				if measured > float(raw_normal_candidate_maximum.get("mps", 0.0)):
					raw_normal_candidate_maximum = {"mps": measured, "time": game.elapsed,
						"road_distance": d, "delta": delta, "path_metres": path_metres,
						"scalar_speed": game.speed, "velocity_mps": game.physical_velocity.length(),
						"gameplay_factor": gameplay_factor, "rival_contact_timer": game.rival_contact_timer,
						"landing_settle": game.landing_settle, "position": current,
						"previous_position": previous_sample_position}
				normal_qualified = absf(gameplay_factor - 1.0) < 0.0001 and game.rival_contact_timer <= 0.0 and game.landing_settle <= 0.0 and not game.drifting and maxf(float(game.brake), float(game.control_brake)) < 0.001 \
					and absf(float(world.ramp_height(d))) < 0.001
			var speed_zone: Dictionary = course.get("speed_zone", {})
			var in_measuring_interval: bool = not speed_zone.is_empty() and d >= float(speed_zone.full_start) and d <= float(speed_zone.full_end)
			peak_qualified = factor > 4.999 and _normal_meter.completed_windows > 0 and in_measuring_interval
	var previous_normal: float = _normal_meter.maximum_mps
	var previous_peak: float = _peak_meter.maximum_mps
	_normal_meter.sample(path_metres, delta, normal_qualified)
	_peak_meter.sample(path_metres, delta, peak_qualified)
	_reference_samples = _normal_meter.contributing_substep_pieces
	measured_normal_mps = _normal_meter.maximum_mps
	measured_peak_mps = _peak_meter.maximum_mps
	if measured_normal_mps > previous_normal:
		normal_maximum_window = {"end_time": float(game.elapsed) - _normal_meter.maximum_completion_lag,
			"road_distance": game.previous_road_distance, "path_metres": _normal_meter.maximum_metres,
			"seconds": _normal_meter.maximum_duration, "mps": measured_normal_mps,
			"gameplay_factor": gameplay_factor}
	if measured_peak_mps > previous_peak:
		peak_maximum_window = {"end_time": float(game.elapsed) - _peak_meter.maximum_completion_lag,
			"road_distance": game.previous_road_distance, "path_metres": _peak_meter.maximum_metres,
			"seconds": _peak_meter.maximum_duration, "mps": measured_peak_mps}
	# Later ordinary windows may improve the baseline. Report only the ratio
	# of the current, independently measured path/time values on both sides.
	measured_peak_ratio = measured_peak_mps / measured_normal_mps if measured_normal_mps > 0.0 else 0.0
	previous_sample_position = current
	previous_sample_valid = true


func speed_measurement_report() -> Dictionary:
	return {"method": SPEED_MEASUREMENT.METHOD,
		"normal": _normal_meter.report(), "peak": _peak_meter.report(),
		"normal_maximum_window": normal_maximum_window.duplicate(true),
		"peak_maximum_window": peak_maximum_window.duplicate(true),
		"raw_instantaneous_normal_candidate": raw_normal_candidate_maximum.duplicate(true),
		"normal_excludes": "boost, catch-up/item/dive speed modifiers, contact, drift, braking, landing, authored ramps, flight, rescue; then 250ms settling",
		"formula": "maximum complete 250ms sum of actual per-substep world path / actual summed simulation seconds; same method for peak and normal"}


func telemetry() -> Dictionary:
	return {"reference_mps": measured_normal_mps, "reference_samples": _reference_samples,
		"normal_maximum_window": normal_maximum_window.duplicate(true),
		"measurement": speed_measurement_report(),
		"peak_measured_mps": measured_peak_mps, "peak_measured_ratio": measured_peak_ratio,
		"events": evidence.duplicate(true)}



## Only count a ground passage after continuous travelled samples from the
## splitter through the protected span. A reset or lane switch invalidates it.
var passages := {}
var completed_passages := {}
func _sample_branch(game, actor: Node3D, index: int, local: float, progress: float) -> void:
	var edge := FORK.active(world, local)
	if edge.is_empty():
		passages.erase(index)
		return
	var lane: float = game.lane if index == -1 else game.opponent_lanes[index]
	var lap := floori(progress / world.length)
	var key := Vector2i(index, lap)
	if completed_passages.has(key):
		return
	var inside := FORK.on_branch(world, local, lane)
	var start: float = edge.start + FORK.TAPER
	var finish: float = edge.end - FORK.TAPER
	if not passages.has(index):
		if inside and local < start + 3.0:
			passages[index] = {"at":actor.position, "d":local, "time":game.elapsed, "metres":0.0}
		return
	var span: Dictionary = passages[index]
	var moved: float = actor.position.distance_to(span.at)
	if moved > 5.0 or local < span.d - 0.1 or (not inside and local < finish):
		passages.erase(index)
		return
	span.metres += moved
	span.at = actor.position
	span.d = local
	if local >= finish:
		if span.metres > (finish - start) * 0.6:
			evidence.append({"event":"branch_crossing", "route":edge.id, "actor":index,
				"lap":lap, "time":game.elapsed, "seconds":game.elapsed - span.time, "metres":span.metres})
			completed_passages[key] = true
		passages.erase(index)
