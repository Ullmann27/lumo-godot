extends SceneTree
## Real engine pictures of the big driving effects (kart_fx_spectacle) inside the
## production race scene: turbo star trail, drift glow per tier, rail stars,
## landing ring, item confetti. Every state goes through the race's own hooks;
## each picture is frozen with the race pause. Run with --fixed-fps 60 so the
## particles age exactly one race tick per drawn frame:
## LUMO_CAPTURE_DIR=... xvfb-run godot --path . --rendering-method gl_compatibility \
##   --fixed-fps 60 --script res://scripts/tests/kart_spectacle_capture.gd
## LUMO_CAPTURE_PROFILE=low|medium|high (default high).

const STEP := 1.0 / 60.0
const SIZE := Vector2i(1280, 720)

var game
var fx
var output: String
var along: float = 0.0
var report: Dictionary = {}


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("[KartSpectacleCapture] Real renderer required")
		quit(1)
		return
	output = OS.get_environment("LUMO_CAPTURE_DIR")
	if output.is_empty():
		push_error("[KartSpectacleCapture] Set LUMO_CAPTURE_DIR")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(output)
	var profile := OS.get_environment("LUMO_CAPTURE_PROFILE")
	if not profile in ["low", "medium", "high"]:
		profile = "high"
	root.size = SIZE
	root.get_node("SceneRouter").launch_options = {"childKey": "spectacle-capture"}
	var scene: PackedScene = load("res://scenes/games/kart_island.tscn")
	if scene == null:
		push_error("[KartSpectacleCapture] Race scene did not load")
		quit(1)
		return
	game = scene.instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	game.lightweight = false
	game.graphics_profile = profile
	await process_frame
	game._start_selected_race({
		"mode": "race", "driver": "fox", "kart": "comet", "track": "sonnenhafen", "difficulty": "gemuetlich"
	})
	game.countdown = 0.0
	game.racing = true
	game.paused = false
	game._end_preview(false)
	game.reduced_motion = false
	game.auto_gas = false
	fx = game.spectacle
	if not is_instance_valid(fx):
		push_error("[KartSpectacleCapture] Race has no spectacle node")
		quit(1)
		return
	for rival in game.opponents:
		rival.visible = false
	await process_frame
	await _turbo()
	for tier in [0, 1, 2, 3]:
		await _drift(tier)
	await _rail()
	await _landing()
	await _item_collect()
	await _item_hit()
	var file := FileAccess.open(output.path_join("report.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(report, "  "))
	file.close()
	game.abandoned = true
	game.queue_free()
	await process_frame
	print("[KartSpectacleCapture] PASS ", report.size(), " pictures, profile ", profile)
	quit(0)


func _place(distance: float, lane: float = 0.0) -> void:
	game.distance = distance
	game.previous_road_distance = distance
	game.lane = lane
	var placed: Transform3D = game.world.reset_transform(distance, 0.0)
	placed.origin += placed.basis.x.normalized() * lane
	game.player.transform = placed
	game.player.position.y += 0.035
	game.player_heading = game._heading(distance)


func _drive(steps: int) -> void:
	for _i in range(steps):
		along += maxf(0.05, game.speed * STEP)
		_place(along, game.lane)
		game._update_vehicles(STEP)
		game._update_camera(STEP)
		await _frame()


func _clean(speed: float, at: float) -> void:
	game.paused = false
	game.drive_fx.reset()
	fx.reset()
	fx.counts.clear()
	game.speed = speed
	game.boost_time = 0.0
	game.drifting = false
	game.drift_charge = 0.0
	game.brake_visual_amount = 0.0
	game.airborne = false
	game.steering = 0.0
	game.lane = 0.0
	game.auto_gas = false
	game.drive_fx._previous_speed = speed
	game.drive_fx._accel = 0.0
	along = game.track_length * at
	_place(along, 0.0)
	game._update_camera(1.0, true)


func _turbo() -> void:
	_clean(24.0, 0.24)
	await _drive(6)
	game.boost_time = 3.0
	await _drive(16)
	await _shot("01_turbo_start")
	game.boost_time = 3.0
	await _drive(30)
	await _shot("02_turbo_trail")


func _drift(tier: int) -> void:
	_clean(19.0, 0.28 + 0.03 * tier)
	await _drive(4)
	game.drifting = true
	game.steering = 0.8
	# Start just below the tier, so the colour change itself is in the picture.
	game.drift_charge = 0.0 if tier == 0 else game.DRIFT_TIERS[tier - 1] - 0.25
	for _i in range(30):
		game.drift_charge += STEP
		along += game.speed * STEP
		_place(along, game.lane)
		game.player.rotate_object_local(Vector3.UP, 0.32)
		game._update_vehicles(STEP)
		game._update_camera(STEP)
		await _frame()
	await _shot("03_drift_tier%d" % tier)


func _rail() -> void:
	_clean(23.0, 0.12)
	var wall: float = game._wall_lateral_at(along)
	game.lane = wall - 1.5
	await _drive(8)
	for i in range(34):
		game.lane = wall + (0.5 if i == 26 else 0.12)
		along += game.speed * STEP
		_place(along, game.lane)
		var road: Dictionary = game.world.sample_road(game.player.position, along)
		var basis: Basis = road.basis
		game.physical_velocity = -basis.z * game.speed + basis.x * (11.0 if i == 26 else 2.6)
		game._collide_with_rail(road)
		game._update_vehicles(STEP)
		game._update_camera(STEP)
		await _frame()
	await _shot("04_rail_stars")


func _landing() -> void:
	_clean(18.0, 0.42)
	await _drive(6)
	game.airborne = true
	for _i in range(24):
		along += game.speed * STEP
		_place(along, 0.0)
		game.player.position.y += 1.2
		game._update_vehicles(STEP)
		game._update_camera(STEP)
		await _frame()
	game.airborne = false
	await _drive(12)
	await _shot("05_landing_ring")


func _item_collect() -> void:
	_clean(20.0, 0.5)
	await _drive(6)
	game._fx("item_box", game.player.global_position + Vector3.UP * 0.9)
	await _drive(14)
	await _shot("06_item_collect")


func _item_hit() -> void:
	_clean(20.0, 0.56)
	var rival = game.opponents[0]
	rival.visible = true
	await _drive(4)
	for i in range(18):
		along += game.speed * STEP
		_place(along, -1.2)
		var ahead: Transform3D = game.world.reset_transform(along + 7.5, 1.4)
		rival.global_transform = game.race_root.global_transform * ahead
		if i == 4:
			game._fx("hit_spin", rival.global_position + Vector3.UP * 0.8)
		game._update_vehicles(STEP)
		game._update_camera(STEP)
		await _frame()
	await _shot("07_item_hit")
	rival.visible = false


## Software rendering is slow: driven ticks still run one engine frame each (the
## particles age one tick), but only the frozen picture itself is drawn.
func _frame() -> void:
	RenderingServer.render_loop_enabled = false
	await process_frame


func _shot(label: String) -> void:
	game.paused = true
	RenderingServer.render_loop_enabled = true
	game._update_vehicles(STEP)
	report[label] = fx.visual_state()
	game._update_hud()
	for _i in range(4):
		await process_frame
	await RenderingServer.frame_post_draw
	var picture: Image = root.get_texture().get_image()
	var file := "%s.png" % label
	if picture == null or picture.save_png(output.path_join(file)) != OK:
		push_error("[KartSpectacleCapture] Cannot write " + file)
	print("[KartSpectacleCapture] ", file, " ", JSON.stringify(fx.visual_state().counts))
	game.paused = false
