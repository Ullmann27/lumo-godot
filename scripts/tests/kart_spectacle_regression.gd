extends SceneTree
## Big driving effects (scripts/games/kart_fx/kart_fx_spectacle.gd) inside the
## production race scene: each one appears at its real event and only then.
##   cruise  -> nothing;  turbo -> star trail + glow tail + one ignition ring
##   drift   -> glow at both rear tyres, colour per tier, burst at each tier-up
##   rail    -> star sparks while scraping, burst on a hard hit
##   landing -> dust ring after real air time only
##   items   -> confetti for collect / hit through the race's own _fx() path
##   pause freezes, reduced motion halves and drops blinks, profiles scale,
##   stars / rewards / item state stay untouched.
## State checks only: a headless run proves no picture and no frame rate.
## godot --headless --path . --script res://scripts/tests/kart_spectacle_regression.gd

const SPECTACLE = preload("res://scripts/games/kart_fx/kart_fx_spectacle.gd")
const STEP := 1.0 / 60.0

var game
var fx
var checks: int = 0
var failures: Array[String] = []
var along: float = 0.0


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures.append(label)
		push_warning("[KartSpectacle] FAIL " + label)


func _run() -> void:
	root.get_node("SceneRouter").launch_options = {"childKey": "spectacle-regression"}
	var scene: PackedScene = load("res://scenes/games/kart_island.tscn")
	if scene == null:
		print("[KartSpectacle] FAIL race scene did not load")
		quit(1)
		return
	game = scene.instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	game.graphics_profile = "high"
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
	fx = game.get("spectacle")
	_check(is_instance_valid(fx), "race builds the spectacle node")
	if not is_instance_valid(fx):
		print("[KartSpectacle] FAIL ", failures)
		quit(1)
		return
	_check(fx.get_parent() == game.race_root, "spectacle lives in the race root (freed with the race)")
	_check(fx.profile == "high", "spectacle follows the race quality profile")
	for node in fx.find_children("*", "GPUParticles3D", true, false):
		_check(false, "no GPU particles (gl_compatibility): " + str(node.name))
	_check(fx.find_children("*", "CPUParticles3D", true, false).size() == 12, "twelve pooled CPU emitters, nothing spawned per event")
	var stars_before: int = game.collected.size()
	var item_before: String = str(game.item)
	await _cruise_is_quiet()
	await _turbo()
	await _drift()
	await _rail()
	await _landing()
	await _items()
	await _pause_freezes()
	await _reduced_motion()
	await _profiles()
	await _finish_clears()
	_check(game.collected.size() == stars_before, "effects never change the star count")
	_check(str(game.item) == item_before, "effects never change the held item")
	game.abandoned = true
	game.queue_free()
	await process_frame
	await create_timer(0.1).timeout
	if failures.is_empty():
		print("[KartSpectacle] PASS %d checks: cruise, turbo, drift tiers, rail, landing, items, pause, reduced motion, profiles" % checks)
		quit(0)
	else:
		print("[KartSpectacle] FAIL ", failures)
		quit(1)


func _place(distance: float, lane: float = 0.0) -> void:
	game.distance = distance
	game.previous_road_distance = distance
	game.lane = lane
	var placed: Transform3D = game.world.reset_transform(distance, 0.0)
	placed.origin += placed.basis.x.normalized() * lane
	game.player.transform = placed
	game.player.position.y += 0.035
	game.player_heading = game._heading(distance)


func _tick(count: int) -> void:
	for _i in range(count):
		along += maxf(0.05, game.speed * STEP)
		_place(along, game.lane)
		game._update_vehicles(STEP)


func _clean(speed: float = 20.0) -> void:
	game.paused = false
	game.racing = true
	game.finished = false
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
	along = game.track_length * 0.2
	_place(along, 0.0)


func _cruise_is_quiet() -> void:
	_clean(22.0)
	_tick(40)
	var state: Dictionary = fx.visual_state()
	_check((state.counts as Dictionary).is_empty(), "plain cruising fires nothing: " + str(state.counts))
	_check(not state.boost_trail and not state.drift_active and not state.wall_active, "no emitter runs while cruising")
	_check(state.live_rings == 0 and state.live_blinks == 0, "no ring or blink while cruising")
	await process_frame


func _turbo() -> void:
	_clean(24.0)
	_tick(3)
	game.boost_time = 2.0
	_tick(10)
	var state: Dictionary = fx.visual_state()
	_check(state.boost_trail, "turbo switches the star trail on")
	_check(fx.boost_glow.emitting, "turbo switches the glow tail on")
	_check(int(state.counts.get("boost_starts", 0)) == 1, "one ignition per turbo, not one per tick")
	_check(state.live_rings == 1, "ignition throws one ring")
	_check(fx.boost_stars.global_position.distance_to(game.player.global_position) < 1.6, "trail starts at the kart's tail")
	var forward: Vector3 = -game.player.global_basis.z.normalized()
	_check(fx.boost_stars.direction.dot(forward) > 0.9, "stars keep the kart's speed (stay in the chase picture)")
	_check((fx.boost_stars.global_position - game.player.global_position).dot(forward) < 0.0, "trail sits behind the kart")
	var ring: MeshInstance3D = null
	for candidate in fx.rings:
		if candidate.visible:
			ring = candidate
	var before: Vector3 = ring.global_position - game.player.global_position
	_tick(6)
	_check((ring.global_position - game.player.global_position).distance_to(before) < 0.05, "the ring travels with the kart")
	game.boost_time = 0.0
	_tick(2)
	_check(not fx.visual_state().boost_trail and not fx.boost_glow.emitting, "trail stops with the turbo")
	_tick(40)
	_check(fx.visual_state().live_rings == 0, "ring is gone after its short life")
	game.boost_time = 1.0
	_tick(2)
	_check(int(fx.counts.get("boost_starts", 0)) == 2, "a second turbo ignites again")
	game.boost_time = 0.0
	await process_frame


func _drift() -> void:
	_clean(19.0)
	_tick(3)
	game.drifting = true
	game.steering = 0.8
	game.drift_charge = 0.1
	_tick(4)
	var state: Dictionary = fx.visual_state()
	_check(state.drift_active, "drift lights both rear tyres")
	_check(state.drift_tier == 0, "fresh drift is tier 0")
	_check((state.drift_color as Color).is_equal_approx(SPECTACLE.DRIFT_COLORS[0]), "tier 0 glows yellow")
	_check(int(state.counts.get("drift_tier_ups", 0)) == 0, "starting a drift is no tier-up")
	var left: Vector3 = fx.drift_sparks[0].global_position
	var right: Vector3 = fx.drift_sparks[1].global_position
	_check(left.distance_to(right) > 0.6, "one emitter per rear tyre, not stacked")
	var back: Vector3 = game.player.global_basis.z.normalized()
	_check((left - game.player.global_position).dot(back) > 0.0 and (right - game.player.global_position).dot(back) > 0.0, "emitters sit at the rear axle")
	var seen: Array[Color] = [state.drift_color]
	for tier in range(1, 4):
		game.drift_charge = game.DRIFT_TIERS[tier - 1] + 0.05
		_tick(3)
		state = fx.visual_state()
		_check(state.drift_tier == tier, "drift time reaches tier %d" % tier)
		_check((state.drift_color as Color).is_equal_approx(SPECTACLE.DRIFT_COLORS[tier]), "tier %d has its own colour" % tier)
		_check(not seen.has(state.drift_color), "tier %d colour differs from every earlier tier" % tier)
		seen.append(state.drift_color)
		_check(int(state.counts.get("drift_tier_ups", 0)) == tier, "tier %d is announced once" % tier)
	_check(SPECTACLE.DRIFT_TIERS == game.DRIFT_TIERS, "spectacle tiers equal the race's drift tiers")
	game.steering = 0.0
	_tick(2)
	_check(not fx.visual_state().drift_active, "no glow without real steering")
	game.steering = 0.8
	game.airborne = true
	_tick(2)
	_check(not fx.visual_state().drift_active, "no drift glow in the air")
	game.airborne = false
	game.drifting = false
	_tick(2)
	_check(not fx.visual_state().drift_active and fx.visual_state().drift_tier == -1, "glow ends with the drift")
	await process_frame


func _scrape(ticks: int, into: float) -> void:
	var wall: float = game._wall_lateral_at(along)
	for _i in range(ticks):
		along += game.speed * STEP
		game.lane = wall + 0.12
		_place(along, game.lane)
		var road: Dictionary = game.world.sample_road(game.player.position, along)
		var basis: Basis = road.basis
		game.physical_velocity = -basis.z * game.speed + basis.x * into
		game._collide_with_rail(road)
		game._update_vehicles(STEP)


func _rail() -> void:
	_clean(22.0)
	_tick(3)
	_scrape(8, 2.5)
	var state: Dictionary = fx.visual_state()
	_check(state.wall_active, "scraping the rail throws star sparks")
	_check(int(state.counts.get("wall_hits", 0)) == 0, "a light scrape is no hard hit")
	var out: Vector3 = (fx.wall_sparks.global_position - game.player.global_position)
	_check(out.dot(game.player.global_basis.x) * signf(game.lane) > 0.5, "sparks sit on the side that touches the rail")
	_scrape(1, 11.0)
	state = fx.visual_state()
	_check(int(state.counts.get("wall_hits", 0)) == 1, "a hard hit bursts once")
	_check(state.live_blinks == 1, "hard hit blinks at the contact point")
	_scrape(6, 11.0)
	_check(int(fx.counts.get("wall_hits", 0)) == 1, "hard-hit bursts are rate limited")
	game.lane = 0.0
	_tick(12)
	_check(not fx.visual_state().wall_active, "sparks stop when the kart leaves the rail")
	await process_frame


func _landing() -> void:
	_clean(18.0)
	_tick(3)
	game.airborne = true
	_tick(4)
	game.airborne = false
	_tick(2)
	_check(int(fx.counts.get("landings", 0)) == 0, "a tiny hop makes no dust ring")
	game.airborne = true
	_tick(24)
	_check(fx.visual_state().live_rings == 0, "nothing while still in the air")
	game.airborne = false
	_tick(2)
	var state: Dictionary = fx.visual_state()
	_check(int(state.counts.get("landings", 0)) == 1, "a real jump lands with one dust ring")
	_check(state.live_rings == 1 and state.landing_dust, "ring and dust puffs are live after touchdown")
	_check(fx.landing_dust.global_position.distance_to(game.player.global_position) < 0.5, "dust rises under the kart")
	_tick(20)
	_check(int(fx.counts.get("landings", 0)) == 1, "driving on does not land again")
	await process_frame


func _items() -> void:
	_clean(20.0)
	_tick(3)
	var director_before: int = int(game.fx.fired.get("item_box", 0))
	game._fx("item_box", game.player.global_position + Vector3.UP * 0.9)
	var state: Dictionary = fx.visual_state()
	_check(int(state.counts.get("item:item_box", 0)) == 1, "collecting an item reaches the spectacle through the race's _fx()")
	_check(int(game.fx.fired.get("item_box", 0)) == director_before + 1, "the existing item effect still fires")
	_check(int(state.counts.get("confetti_bursts", 0)) == 1 and state.live_blinks == 1, "collect: confetti and a light blink")
	var paper: CPUParticles3D = fx.confetti[0]
	var offset: Vector3 = paper.global_position - game.player.global_position
	_tick(6)
	_check((paper.global_position - game.player.global_position).distance_to(offset) < 0.05, "the player's confetti travels with the kart")
	var rival: Node3D = game.opponents[0]
	var rival_at: Vector3 = game.player.global_position + (-game.player.global_basis.z.normalized()) * 9.0
	game._fx("hit_spin", rival_at)
	state = fx.visual_state()
	_check(int(state.counts.get("item:hit_spin", 0)) == 1, "an item hit is shown")
	_check(int(state.counts.get("confetti_pieces", 0)) > 2 * int(SPECTACLE.BUDGETS.high.confetti), "a hit throws more confetti than a pickup")
	_check(int(state.counts.get("star_bursts", 0)) == 1, "a hit also throws stars")
	var hit_paper: CPUParticles3D = fx.confetti[1]
	_tick(6)
	_check(hit_paper.global_position.distance_to(rival_at) < 0.05, "confetti at a hit rival stays at the rival")
	_check(is_instance_valid(rival), "rivals are untouched")
	var before: Dictionary = (fx.counts as Dictionary).duplicate()
	game._fx("hit_spin", game.player.global_position + Vector3(0, 0, SPECTACLE.FAR_EVENT + 20.0))
	_check(fx.counts == before, "a hit far away from the player uses no confetti pool")
	game._fx("magnet", game.player.global_position)
	game._fx("no_such_event", game.player.global_position)
	_check(fx.counts == before, "small and unknown events get no big effect")
	_tick(120)
	_check(fx.visual_state().live_blinks == 0, "blinks end on their own")
	await process_frame


func _pause_freezes() -> void:
	_clean(24.0)
	_tick(3)
	game.boost_time = 2.0
	_tick(8)
	game.paused = true
	game._update_vehicles(STEP)
	var state: Dictionary = fx.visual_state()
	_check(state.frozen, "pause freezes the particles")
	_check(fx.boost_stars.speed_scale == 0.0 and fx.confetti[0].speed_scale == 0.0, "every emitter stands still while paused")
	var counts: Dictionary = (fx.counts as Dictionary).duplicate()
	game._fx("item_box", game.player.global_position)
	game._collide_with_rail(game.world.sample_road(game.player.position, along))
	for _i in range(10):
		game._update_vehicles(STEP)
	_check(fx.counts == counts, "nothing is born while paused")
	game.paused = false
	game._update_vehicles(STEP)
	_check(not fx.visual_state().frozen and fx.boost_stars.speed_scale == 1.0, "resume lets the particles run again")
	game.boost_time = 0.0
	await process_frame


func _reduced_motion() -> void:
	_clean(22.0)
	var full: int = fx.boost_stars.amount
	game.reduced_motion = true
	_tick(2)
	_check(fx.reduced_motion, "spectacle reads the reduced-motion setting")
	_check(fx.boost_stars.amount <= int(ceil(full * 0.5)), "reduced motion halves the star trail")
	game._fx("hit_spin", game.player.global_position + Vector3.UP)
	_check(fx.visual_state().live_blinks == 0, "reduced motion: no light blink")
	_check(int(fx.counts.get("confetti_bursts", 0)) == 1, "reduced motion keeps the colour feedback")
	game.reduced_motion = false
	_tick(2)
	_check(fx.boost_stars.amount == full, "full amount returns with normal motion")
	await process_frame


func _profiles() -> void:
	var totals: Dictionary = {}
	for name in ["low", "medium", "high"]:
		_clean(22.0)
		game.graphics_profile = name
		_tick(2)
		var state: Dictionary = fx.visual_state()
		_check(state.profile == name, "profile %s is applied" % name)
		var budget: Dictionary = SPECTACLE.BUDGETS[name]
		_check(state.boost_star_amount == int(budget.boost_stars) and state.drift_amount == int(budget.drift)
			and state.wall_amount == int(budget.wall) and state.dust_amount == int(budget.dust),
			"profile %s sets every emitter to its budget" % name)
		game._fx("item_box", game.player.global_position)
		_check(int(fx.counts.get("confetti_pieces", 0)) == int(budget.confetti), "profile %s caps the confetti" % name)
		totals[name] = (int(budget.boost_stars) + int(budget.boost_glow) + 2 * int(budget.drift) + int(budget.wall)
			+ int(budget.dust) + 3 * int(budget.burst) + int(budget.confetti_pool) * int(float(budget.confetti) * 1.5 * 1.2))
	_check(totals.low < totals.medium and totals.medium < totals.high, "low < medium < high: " + str(totals))
	_check(totals.high <= 600, "worst case stays small on high (all pools at once): %d" % totals.high)
	_check(totals.low <= 180, "low profile worst case: %d" % totals.low)
	game.graphics_profile = "high"
	_tick(2)
	await process_frame


func _finish_clears() -> void:
	_clean(24.0)
	_tick(3)
	game.boost_time = 2.0
	game.drifting = true
	game.steering = 0.8
	_tick(6)
	_check(fx.visual_state().boost_trail and fx.visual_state().drift_active, "setup: trail and drift glow run")
	game.racing = false
	_tick(2)
	var state: Dictionary = fx.visual_state()
	_check(not state.boost_trail and not state.drift_active and not state.wall_active, "nothing runs once the race is over")
	game.racing = true
	fx.reset()
	state = fx.visual_state()
	_check(state.live_rings == 0 and state.live_blinks == 0 and not state.boost_trail, "reset leaves a clean scene for the next race")
	game.boost_time = 0.0
	game.drifting = false
	game.steering = 0.0
	await process_frame
