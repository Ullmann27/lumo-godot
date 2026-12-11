extends SceneTree
## Weltraum-Steilkurve der Portal-Expedition (11.12.2026): die sichtbare,
## kollidierbare Fahrbahn liegt dort, wo die Fahrphysik (World.frame) sie
## erwartet, und das Bankprofil kommt aus dem gemeinsamen THRILLS-Plan.
## Headless-Geometrie; kein Bild- und kein Gerätebeleg.
const WORLD := preload("res://scripts/games/kart_world.gd")
const ROAD := preload("res://scripts/games/kart_portal/portal_road.gd")
const PLAN := preload("res://scripts/games/kart_portal/portal_event_plan.gd")
const CRYSTAL_FLOOR_END_M := 3020.0
var checks := 0
var failures: PackedStringArray = []


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append(label)


func _run() -> void:
	var world = WORLD.new()
	root.add_child(world)
	world.build(false, WORLD.PORTAL_QA_ID, true)
	await physics_frame
	await physics_frame
	var banks: Array = world.THRILLS.of(world).filter(func(s): return s.kind == "bank")
	_check(banks.size() == 1, "genau eine Steilkurve im Plan")
	if banks.size() == 1:
		_check(is_equal_approx(float(banks[0].start), ROAD.BANK_START_M)
			and is_equal_approx(float(banks[0].end), ROAD.BANK_END_M),
			"Plan und Fahrbahn nutzen dasselbe Fenster (%s)" % str([banks[0].start, banks[0].end]))
	var space: PhysicsDirectSpaceState3D = root.world_3d.direct_space_state
	var worst_height := 0.0
	var weight_error := 0.0
	var steepest := 0.0
	var roll_sum := 0.0
	var roll_worst := 0.0
	var plateau := 0
	for metre in range(int(ROAD.BANK_START_M) - 20, int(ROAD.BANK_END_M) + 21):
		var d := float(metre)
		weight_error = maxf(weight_error, absf(world.bank_weight(d) - ROAD.bank_weight(world.curve, d)))
		var frame: Basis = world.frame(d)
		steepest = maxf(steepest, rad_to_deg(asin(absf(frame.x.y))))
		# Drivable lanes end at the walls (6.1 m); 6.5 m stays inside the 7 m edge.
		for lateral in [-6.5, -6.0, -3.0, 0.0, 3.0, 6.0, 6.5]:
			var expected: Vector3 = world.position_at(d, lateral)
			var query := PhysicsRayQueryParameters3D.create(expected + frame.y * 3.0, expected - frame.y * 3.0, ROAD.ROAD_LAYER)
			var hit := space.intersect_ray(query)
			if hit.is_empty():
				_check(false, "Fahrbahn fehlt bei %d m / %.0f m" % [metre, lateral])
				continue
			worst_height = maxf(worst_height, (hit.position as Vector3).distance_to(expected))
			# World.frame measures its bend from 0.5 m chords of the baked curve,
			# so its roll jitters by about a degree from metre to metre on every
			# unclamped bank; the mesh keeps a row every 2 m. Compare the mean
			# roll on the fully banked middle, where both must agree.
			if lateral == 0.0 and world.bank_weight(d) >= 1.0:
				var ahead: Vector3 = -frame.z
				var level_up: Vector3 = ahead.cross(Vector3.UP).normalized().cross(ahead)
				var normal: Vector3 = (hit.normal as Vector3).slide(ahead).normalized()
				var difference := rad_to_deg(level_up.signed_angle_to(normal, ahead)
					- level_up.signed_angle_to(frame.y, ahead))
				roll_sum += difference
				roll_worst = maxf(roll_worst, absf(difference))
				plateau += 1
	var roll_mean := roll_sum / maxf(1.0, float(plateau))
	# Portal gates and warning gates span the road upright; the bank keeps clear.
	for index in PLAN.STATIONS.size():
		var role: String = str(PLAN.STATIONS[index][1])
		var at := float(index) * 100.0
		if role == "portal":
			_check(ROAD.bank_weight(world.curve, at) == 0.0, "Portal %s steht auf flacher Fahrbahn" % PLAN.STATIONS[index][0])
		if role == "hazard":
			var gate := at - float(PLAN.MIN_WARNING_METERS)
			for offset in [-2.0, 0.0, 2.0]:
				_check(ROAD.bank_weight(world.curve, gate + offset) == 0.0,
					"Warnschild %s bleibt aufrecht (%.0f m)" % [PLAN.STATIONS[index][0], gate])
	# The flat crystal floor ends at 3020 m; the lowered inner edge must not dip into it.
	_check(ROAD.BANK_START_M >= CRYSTAL_FLOOR_END_M - 5.0, "Steilkurve beginnt erst am Ende des Kristallbodens")
	# 70 m between the crystal floor and the warning gate, with the shared 30 m
	# ramps on both sides, leave a fully banked middle of about 10 m.
	_check(plateau >= 10, "voll überhöhter Teil ist mindestens 10 m lang (%d)" % plateau)
	_check(weight_error < 0.0001, "Bankgewicht von Straße und Physik identisch (%.6f)" % weight_error)
	_check(ROAD.BANK_LIMIT == world.THRILLS.BANK_LIMIT and ROAD.BANK_STEP_M == world.THRILLS.BANK_STEP,
		"Straße nutzt Grenze und Raster der gemeinsamen Steilkurven")
	_check(steepest > 29.0, "Steilkurve über 29 Grad (%.1f)" % steepest)
	# Outside the bank the flat road has always differed from the physics frame
	# by the small base roll (up to 1.5 degrees); inside, the same margin applies.
	_check(worst_height < 0.25, "sichtbare Fahrbahn trägt die Physiklinie bis zum Rand (%.3f m)" % worst_height)
	_check(absf(roll_mean) < 0.5, "sichtbare und physikalische Überhöhung stimmen im Mittel überein (%.2f Grad)" % roll_mean)
	# 1.5 degrees are under 0.19 m at the 7 m road edge, inside the height bound.
	_check(roll_worst < 1.5, "Überhöhung weicht an keinem Meter mehr als 1,5 Grad ab (%.2f Grad)" % roll_worst)
	print("[PortalBank] Steilkurve %.0f–%.0f m, %.1f Grad; Abstand bis %.3f m; Rollwinkel Mittel %.2f, Einzelwert bis %.2f Grad" % [
		ROAD.BANK_START_M, ROAD.BANK_END_M, steepest, worst_height, roll_mean, roll_worst])
	world.queue_free()
	await process_frame
	print("[PortalBank] %s %d checks, %d failures" % [
		"PASS" if failures.is_empty() else "FAIL", checks, failures.size()])
	for label in failures:
		printerr(label)
	quit(0 if failures.is_empty() else 1)
