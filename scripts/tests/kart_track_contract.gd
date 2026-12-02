extends SceneTree
## Surface projection, seam and geometry contracts required by free driving.
const SKY_ISLANDS=preload("res://scripts/games/kart_sky_islands.gd")
const GARDEN = preload("res://scripts/games/garden/kart_garden_course.gd")
const REFERENCE_COURSES = preload("res://scripts/games/kart_reference_courses.gd")

func _check_garden_wall(world) -> void:
	for apex in GARDEN.HOSE_APEXES:
		var basis: Basis = world.frame(apex)
		var pad := GARDEN.hose_wall_pads(world).filter(func(p): return p.start < apex and p.end > apex)
		assert(pad.size() == 1, "Eine Turbolinie pro Steilkurve")
		var lateral: float = pad[0].lateral
		assert(basis.x.y * lateral > 1.5, "Außenlinie liegt über der Innenbahn")
		var road: Dictionary = world.sample_road(world.position_at(apex), apex)
		var slow := GARDEN.wall_velocity(world, road, -basis.z, 2.0)
		var fast := GARDEN.wall_velocity(world, road, -basis.z, 45.0)
		assert(slow.dot(basis.x) * lateral < 0.0, "Langsam geht es hangabwärts")
		assert(fast.dot(basis.x) * lateral > 0.0, "Bei Tempo trägt es das Kart an die Außenwand")
		assert(absf(fast.dot(basis.y)) < 0.02, "Kontakt hält das Kart in der Wandebene")
	for metre in range(int(GARDEN.HOSE.x), int(GARDEN.HOSE.y)):
		assert(world.frame(metre).y.y > 0.69, "Höchstens 45 Grad Überhöhung plus Längsneigung")

func _check_banked_track(world) -> void:
	var banks: Array = world.THRILLS.of(world).filter(func(s): return s.kind == "bank")
	assert(banks.size() == 1, "%s: genau eine ausgewiesene Steilkurve" % world.track_id)
	var bank: Dictionary = banks[0]
	var steepest := 0.0
	var apex := 0
	for metre in range(ceili(bank.start), floori(bank.end)):
		var frame: Basis = world.frame(metre)
		if absf(frame.x.y) > steepest:
			steepest = absf(frame.x.y)
			apex = metre
		if absf(frame.x.y) < 0.40:
			continue
		var road: Dictionary = world.sample_road(world.position_at(metre), metre)
		var down: Vector3 = world.surface_velocity(road, -frame.z, 1.0)
		assert(down.dot(frame.x) * frame.x.y < 0.0, "%s: langsame Linie hangabwärts" % bank.id)
	var apex_road: Dictionary = world.sample_road(world.position_at(apex), apex)
	var basis: Basis = apex_road.basis
	var fast: Vector3 = world.surface_velocity(apex_road, -basis.z, 45.0)
	assert(fast.dot(basis.x) * basis.x.y > 0.0, "%s: Außenlinie trägt bei Renntempo" % bank.id)
	assert(steepest > sin(deg_to_rad(29.0)), "%s: mindestens 29 Grad Überhöhung" % bank.id)
	print("[KartBank] %s %s %.0f–%.0f m, maximal %.1f Grad" % [
		world.track_id, bank.id, bank.start, bank.end, rad_to_deg(asin(steepest))])


func _check_reference_banks(world) -> void:
	# The authored bridge/spiral bank lives in the same course plan as the road.
	# Exercise World's actual frame, projected contact and velocity, instead of
	# forcing the legacy THRILLS layout and its distinct centrifugal-slip rule.
	var id: String = str(world.track_id)
	var data: Dictionary = REFERENCE_COURSES.plan(id)
	var checked_sections: int = 0
	var checked_samples: int = 0
	for section: Dictionary in data.sections:
		var expected_peak: float = 0.0
		var actual_peak: float = 0.0
		var section_samples: int = 0
		for metre in range(ceili(float(section.start)), floori(float(section.end)), 2):
			var ahead: Vector3 = world.forward(metre)
			var horizontal_right: Vector3 = ahead.cross(Vector3.UP).normalized()
			var bend: float = horizontal_right.dot(world.forward(metre + 5.0) - ahead)
			var authored: float = REFERENCE_COURSES.bank_angle(id, metre, bend)
			if absf(authored) < 0.0001:
				continue
			var target_roll: float = clampf(-bend * 0.68, -0.14, 0.14) + authored
			var basis: Basis = world.frame(metre)
			var actual_roll: float = horizontal_right.signed_angle_to(basis.x, ahead)
			assert(absf(angle_difference(actual_roll, target_roll)) < 0.0001,
				"%s/%s: actual road bank follows the authored course plan at %dm" % [id, section.id, metre])
			assert((-basis.z).dot(ahead) > 0.9999 and absf(basis.determinant() - 1.0) < 0.001,
				"%s: bank preserves a continuous orthonormal driving frame" % id)
			var left: Vector3 = world.position_at(metre, -3.0)
			var right: Vector3 = world.position_at(metre, 3.0)
			assert((right - left).dot(basis.x) > 5.99,
				"%s: visible lane width follows the same banked frame" % id)
			for lateral: float in [-3.0, 0.0, 3.0]:
				var position: Vector3 = world.position_at(metre, lateral)
				var road: Dictionary = world.sample_road(position, metre)
				assert(road.on_road and absf(float(road.lateral) - lateral) < 0.12,
					"%s: three-dimensional bank contact stays on its driving lane" % id)
				assert(absf(float(road.height) - position.y) < 0.08,
					"%s: projected contact retains the banked lane height" % id)
				for speed: float in [2.0, 45.0, 220.0]:
					var velocity: Vector3 = world.surface_velocity(road, -basis.z, speed)
					assert(absf(velocity.dot(road.basis.y)) < 0.002,
						"%s: reference adhesion remains in the actual bank plane" % id)
					assert(absf(velocity.length() - speed) < 0.002,
						"%s: banked reference movement preserves measured world speed" % id)
			expected_peak = maxf(expected_peak, absf(target_roll))
			actual_peak = maxf(actual_peak, absf(actual_roll))
			section_samples += 1
		if section_samples > 0:
			assert(absf(actual_peak - expected_peak) < 0.0001,
				"%s: peak bank must match the course's own authored value" % id)
			checked_sections += 1
			checked_samples += section_samples
			print("[KartReferenceBank] %s/%s samples=%d actual_peak=%.2f authored_peak=%.2f degrees" %
				[id, section.id, section_samples, rad_to_deg(actual_peak), rad_to_deg(expected_peak)])
	assert(checked_sections > 0 and checked_samples > 20,
		"%s: meaningful authored banking is present and was exercised" % id)
	var lip: float = float(data.precision_jump.take_off)
	assert(is_zero_approx(REFERENCE_COURSES.bank_angle(id, lip, 0.1)),
		"%s: precision launch remains outside the authored bank transition" % id)


func _check_relief(world) -> void:
	var low := INF
	var high := -INF
	var ascent := 0.0
	var descent := 0.0
	for metre in range(0, floori(world.length), 4):
		var y: float = world.position_at(metre).y
		low = minf(low, y)
		high = maxf(high, y)
		var tangent: Vector3 = world.forward(metre)
		var grade := tangent.y / maxf(Vector2(tangent.x, tangent.z).length(), 0.01)
		ascent = maxf(ascent, grade)
		descent = maxf(descent, -grade)
	print("[KartRelief] %s Höhe %.1f m, maximal bergauf %.1f%%, bergab %.1f%%" % [
		world.track_id, high - low, ascent * 100.0, descent * 100.0])
	assert(high - low > 5.0 and ascent > .025 and descent > .025, "Anstieg, Kuppe und Abfahrt auf " + world.track_id)

func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	var script=load("res://scripts/games/kart_world.gd")
	var definitions=load("res://scripts/games/kart_tracks.gd")
	for id in definitions.IDS:
		var world=script.new()
		root.add_child(world)
		world.build(true, id, true)
		assert(world.length>340.0)
		_check_relief(world)
		if id=="bergwelt":
			assert(world.length>400.0, "Himmelsinseln must remain a long-form course")
			world.jump=SKY_ISLANDS.jump_layout(world.length)
			var inside_gap: float=(float(world.jump.take_off)+float(world.jump.gap_end))*0.5
			var safe_reset: float=world.safe_respawn_distance(
				inside_gap,
				0.0,
				world.length/8.0*5.0
			)
			assert(not world.in_gap(safe_reset), "Reset must never place the kart inside the sky gap")
			assert(safe_reset<float(world.jump.ramp_start), "Reset returns before the jump danger zone")
			var lap2_gap: float=world.length+inside_gap
			var lap2_reset: float=world.safe_respawn_distance(lap2_gap,world.length+world.length*3.0/8.0,world.length+world.length*4.0/8.0-1.0)
			assert(lap2_reset>world.length)
			assert(not world.in_gap(lap2_reset))
			var split: Dictionary=SKY_ISLANDS.split_route_layout(world.length)
			assert(float(split.start)>float(world.jump.gap_end)+20.0)
			assert(float(split.end)<SKY_ISLANDS.STAR_GATE*world.length-17.0, "Wolkenweg rejoins before Sternentor")
			var split_mid: float=(float(split.start)+float(split.end))*0.5
			assert(world.alternate_route_height(split_mid,-3.0)>1.5, "Wolkenweg left lane is physically raised")
			assert(world.alternate_route_height(split_mid,3.0)<0.01, "Main lane remains on the original road surface")
			assert(absf(world.alternate_route_height(float(split.start)-0.5,-3.0))<0.01)
			assert(absf(world.alternate_route_height(float(split.end)+0.5,-3.0))<0.01)
			assert(world.alternate_route_pitch(float(split.start)+2.0,-3.0)>0.0)
			assert(world.alternate_route_pitch(float(split.end)-2.0,-3.0)<0.0)
		if id == GARDEN.ID:
			_check_garden_wall(world)
		elif REFERENCE_COURSES.has(id):
			_check_reference_banks(world)
		else:
			_check_banked_track(world)
		assert(world.position_at(0).distance_to(world.position_at(world.length))<0.001)
		assert(world.checkpoint_positions.size()==8)
		var min_radius: float=INF
		for i in range(300):
			var d: float=float(i)*world.length/300.0
			var bend: float=world.forward(d).angle_to(world.forward(d+2.0))
			if bend>0.001: min_radius=minf(min_radius,2.0/bend)
			# +/-4 m lanes, or the outer lanes of a narrower passage deck (Kronenbrücke
			# in Dschungelherz: 3.6 m); just beyond such a deck edge is not road.
			var half: float=world.road_width_at(d)*0.5
			var lane: float=minf(4.0,half-0.3)
			assert(lane>0.5, "%s: road narrower than one kart at %.0f m" % [id,d])
			if half<4.3:
				assert(not world.sample_road(world.position_at(d,half+0.5),d).on_road,
					"%s: narrow deck accepts a lane beyond its edge at %.0f m" % [id,d])
			for lateral in [-lane,0.0,lane]:
				var p: Vector3=world.position_at(d,lateral)
				var sample: Dictionary=world.sample_road(p,d)
				assert(absf(sample.lateral-lateral)<0.12)
				assert(absf(sample.height-p.y)<0.08)
				assert(sample.on_road, "%s: valid lane %.1f m rejected at %.0f m" % [id,lateral,d])
				var in_wall: bool = id == GARDEN.ID and d >= GARDEN.HOSE.x and d <= GARDEN.HOSE.y
				var on_banked_curve: bool = world.bank_weight(d) > 0.0
				assert(sample.basis.y.y > (0.69 if in_wall else (0.78 if on_banked_curve else 0.9)), "%s: road tilt %.2f at %.0f m lane %.1f" % [id,sample.basis.y.y,d,lateral])
				assert(sample.distance>=0.0 and sample.distance<world.length)
		var clearance: float=INF
		for a in range(100):
			for b in range(a+1,100):
				var separation: float=minf(float(b-a),float(100-b+a))*world.length/100.0
				if separation<25.0: continue
				var pa: Vector3=world.position_at(float(a)*world.length/100.0)
				var pb: Vector3=world.position_at(float(b)*world.length/100.0)
				# Gewollte Überführungen (z. B. Blumentopf-Spirale im Riesengarten) liegen
				# mindestens 6 m übereinander und berühren sich nicht.
				if absf(pa.y-pb.y)>6.0: continue
				clearance=minf(clearance,Vector2(pa.x-pb.x,pa.z-pb.z).length())
		assert(clearance>world.WIDTH+2.0, "%s: track crosses itself (clearance %.1f m)" % [id,clearance])
		assert(min_radius>18.0)
		print("[TrackContract] ",id," length=",snappedf(world.length,0.1)," minimum_curve_radius=",snappedf(min_radius,0.1)," PASS")
		world.free()
	quit(0)
