extends SceneTree
## Physics-rule regression, not a race or a renderer/device acceptance.
## A measured-time steering response must agree at 30/60/120 Hz, and every
## actor samples the same actual ice mesh footprint.
const SURFACES = preload("res://scripts/games/kart_road_surfaces.gd")
var failures: int = 0
var checks: int = 0
var report: Dictionary = {"status": "PHYSICS_RULES_ONLY_NOT_A_DRIVE", "played_lap": false,
	"visual_acceptance": false, "device_measurement": false, "rates": [], "checks": 0}


class ContactWorld extends Node:
	var track_id: String = "winter_sprint"
	var low_detail: bool = false
	var jump: Dictionary = {"take_off": 842.0, "gap_end": 850.0}


func _initialize() -> void:
	var world := ContactWorld.new()
	SURFACES.prepare(world)
	_check(world.jump.is_empty(), "winter replaces its generic template gap")
	world.track_id = "crystal_canyon"
	world.jump = {"take_off": 842.0, "gap_end": 850.0}
	SURFACES.prepare(world)
	_check(world.jump.size() == 2, "other courses retain their authored expansion gap")
	world.track_id = "winter_sprint"
	var markers: Array = SURFACES.authored_markers(world)
	_check(markers.size() == 1, "winter has one authored lane decision")
	var marker: Dictionary = markers[0]
	var piece: Dictionary = {"type": marker.type, "start": marker.distance,
		"end": float(marker.distance) + float(marker.params.length),
		"lane": marker.lane, "params": marker.params}
	_check(SURFACES.get_surface_grip(world, 960.0, -2.65) == 1.0,
		"an unplanned marker has no invisible physical effect")
	world.set_meta(SURFACES.PIECES_META, [piece])
	for actor in [-1, 0, 1, 5, 11]:
		_check(is_equal_approx(SURFACES.get_surface_grip(world, 960.0, -2.65, actor), 0.18),
			"same icy contact for actor %d" % actor)
		for position in [Vector2(939.99, -2.65), Vector2(980.01, -2.65),
			Vector2(960.0, -4.751), Vector2(960.0, -0.549), Vector2(960.0, 2.5)]:
			_check(SURFACES.get_surface_grip(world, position.x, position.y, actor) == 1.0,
				"normal grip outside the visible footprint, actor %d" % actor)
	for low in [false, true]:
		world.low_detail = low
		_check(is_equal_approx(SURFACES.get_surface_grip(world, 960.0, -2.65), 0.18),
			"graphics quality retains the ice rule")
	var dry_width: float = 5.4 - (float(piece.lane) + float(piece.params.width) * 0.5)
	_check(dry_width >= 5.0, "at least five metres of one continuous dry lane")
	_check(float(marker.params.warning_lead_m) / float(marker.params.warning_speed_mps) >= 1.6,
		"warning provides at least 1.6 seconds at the declared approach speed")
	_check(SURFACES.rival_lane(world, 800.0, 0, "flott", 0.75) == 0.75,
		"rival guidance begins only after the visible approach")
	_check(SURFACES.rival_lane(world, 930.0, 0, "gemuetlich", 0.0) == 2.5,
		"relaxed rivals choose the marked snow lane")
	_check(SURFACES.rival_lane(world, 930.0, 1, "flott", 0.0) == 2.5,
		"two thirds of faster rivals choose snow")
	_check(SURFACES.rival_lane(world, 930.0, 3, "flott", 0.0) == -2.65,
		"the adventurous third uses the visible icy line")
	_check(SURFACES.rival_lane(world, 930.0, 1, "pro", 0.0) == -2.65,
		"pro rivals may use the icy line under the same contact rule")
	_check(SURFACES.rival_lane(world, 1001.0, 1, "flott", -0.5) == -0.5,
		"normal route choice resumes after the recovery")
	var expected: Dictionary = {}
	for hz in [30, 60, 120]:
		var trace: Dictionary = _response(world, hz)
		report.rates.append(trace)
		_check(float(trace.ice_turn_degrees) < float(trace.dry_turn_degrees) * 0.8,
			"ice preserves momentum through a sudden turn at %d Hz" % hz)
		_check(float(trace.recovered_turn_degrees) > 59.0,
			"normal directional control returns after the ice at %d Hz" % hz)
		if expected.is_empty():
			expected = trace
		else:
			_check(absf(float(trace.ice_turn_degrees) - float(expected.ice_turn_degrees)) < 0.002,
				"steering response is independent of tick rate at %d Hz" % hz)
			_check(absf(float(trace.recovered_turn_degrees) - float(expected.recovered_turn_degrees)) < 0.002,
				"recovery response is independent of tick rate at %d Hz" % hz)
		_check(float(trace.actor_velocity_error_mps) < 0.00001,
			"player and rival integrations agree at %d Hz" % hz)
	var previous := Vector3(0.0, 0.0, -48.0)
	var target := previous.rotated(Vector3.UP, deg_to_rad(60.0))
	_check(SURFACES.blend_velocity(previous, target, 12.0, 0.18, 0.0) == previous,
		"paused time cannot change physical velocity")
	var one_step: Vector3 = SURFACES.blend_velocity(previous, target, 12.0, 0.18, 0.2)
	var substeps: Vector3 = previous
	for index in range(24):
		substeps = SURFACES.blend_velocity(substeps, target, 12.0, 0.18, 1.0 / 120.0)
	_check(one_step.distance_to(substeps) < 0.0001,
		"a 200ms frame has the same directional response as subdivided time")
	world.track_id = "zauberwald"
	_check(SURFACES.authored_markers(world).is_empty(), "no ice is added to another theme")
	world.free()
	report.engine = Engine.get_version_info().string
	report.checks = checks
	report.failures = failures
	report.passed = failures == 0
	report.rule_revision = SURFACES.SURFACE_REVISION
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--report="):
			var path: String = argument.trim_prefix("--report=")
			DirAccess.make_dir_recursive_absolute(path.get_base_dir())
			var file := FileAccess.open(path, FileAccess.WRITE)
			if file != null:
				file.store_string(JSON.stringify(report, "\t") + "\n")
	print("KART_SURFACE_GRIP_REPORT ", JSON.stringify(report))
	if failures == 0:
		print("KART_SURFACE_GRIP_OK ", checks)
	quit(1 if failures else 0)


func _response(world: ContactWorld, hz: int) -> Dictionary:
	var original := Vector3(0.0, 0.0, -48.0)
	var target: Vector3 = original.rotated(Vector3.UP, deg_to_rad(60.0))
	var icy: Vector3 = original
	var dry: Vector3 = original
	var rival: Vector3 = original
	var delta: float = 1.0 / float(hz)
	for index in range(roundi(float(hz) * 0.6)):
		icy = SURFACES.blend_velocity(icy, target, 12.0,
			SURFACES.get_surface_grip(world, 960.0, -2.65, -1), delta)
		rival = SURFACES.blend_velocity(rival, target, 12.0,
			SURFACES.get_surface_grip(world, 960.0, -2.65, 3), delta)
		dry = SURFACES.blend_velocity(dry, target, 12.0,
			SURFACES.get_surface_grip(world, 960.0, 2.5, -1), delta)
	var recovered: Vector3 = icy
	for index in range(roundi(float(hz) * 0.4)):
		recovered = SURFACES.blend_velocity(recovered, target, 12.0,
			SURFACES.get_surface_grip(world, 981.0, -2.65, -1), delta)
	return {"hz": hz, "fixture_speed_mps": 48.0, "fixture_base_grip_per_s": 12.0,
		"ice_turn_degrees": rad_to_deg(original.angle_to(icy)),
		"dry_turn_degrees": rad_to_deg(original.angle_to(dry)),
		"recovered_turn_degrees": rad_to_deg(original.angle_to(recovered)),
		"actor_velocity_error_mps": icy.distance_to(rival)}


func _check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("[SurfaceGrip] FAIL: ", message)
