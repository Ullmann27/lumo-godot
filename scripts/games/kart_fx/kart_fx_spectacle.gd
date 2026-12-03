extends Node3D
## Lumo-Kart "Spektakel": the big, colourful, child-readable layer on top of
## kart_drive_fx (which stays the fine, physical layer: sparks, smoke, marks).
##   Turbo     a rainbow star trail and a long warm glow tail behind the kart,
##             one expanding ring when the turbo ignites
##   Drift     fat glowing sparks at both rear tyres whose colour follows the
##             drift tier (gelb, blau, orange, lila); a star burst and a ground
##             ring each time the next tier is reached
##   Bande     star sparks at the contact point while scraping, a star burst and
##             a light blink on a hard hit
##   Landung   an expanding dust ring on the road plus a ring of dust puffs
##   Items     confetti and a light blink when an item is collected or a kart
##             (player or rival) is hit
## The race owns every rule. This node only reads driving state once per race
## tick (advance()) and two hooks (rail_contact(), item_event()). It never
## changes speed, items, stars, rewards or records. Paused races freeze every
## particle and ring. Reduced motion: no light blinks, half the particles.
## The chase camera sits close behind a fast kart, so nothing here is left lying
## on the road: trails inherit most of the kart's speed and bursts, rings and
## blinks around the player travel with the kart for their short life.
## Renderer: CPUParticles3D and unshaded meshes only (gl_compatibility, Android).

const STAR_SOURCE = preload("res://scripts/games/kart_items/kart_fx_director.gd")

## Particle counts per quality profile ("ultra" from kart_drive_fx counts as high).
const BUDGETS := {
	"high": {"boost_stars": 44, "boost_glow": 30, "drift": 26, "wall": 22, "dust": 28,
		"confetti": 64, "burst": 22, "confetti_pool": 3},
	"medium": {"boost_stars": 28, "boost_glow": 18, "drift": 16, "wall": 14, "dust": 18,
		"confetti": 40, "burst": 14, "confetti_pool": 2},
	"low": {"boost_stars": 14, "boost_glow": 9, "drift": 9, "wall": 8, "dust": 10,
		"confetti": 20, "burst": 8, "confetti_pool": 2},
}
## Tier 0 (drift just started) is warm yellow; 1..3 match the race's own
## BLAU / ORANGE / LILA drift tiers.
const DRIFT_COLORS: Array[Color] = [
	Color("ffe45c"), Color("38b6ff"), Color("ff8a1f"), Color("c95cff")
]
const DRIFT_TIERS: Array[float] = [0.8, 1.8, 2.7]
const CONFETTI_COLORS: Array[Color] = [
	Color("ff5d7a"), Color("ffd23f"), Color("3ddc97"), Color("38b6ff"), Color("c95cff")
]
## Item events of the race (kart_fx_director ids) that get the big treatment:
## [confetti share 0..1.5, blink colour, blink size m, star burst].
const ITEM_EVENTS := {
	"item_box": [1.0, Color("ffe680"), 1.9, false],
	"hit_spin": [1.3, Color("ffffff"), 4.4, true],
	"rocket_hit": [1.5, Color("ffd166"), 4.8, true],
	"rocket_pop": [0.5, Color("ffe680"), 2.4, false],
	"blocked": [0.5, Color("66e8ff"), 3.4, false],
	"shield_deflect": [0.5, Color("8af4ff"), 3.4, false],
	"boost_ring": [0.6, Color("66f7e8"), 3.0, false],
}
const RING_POOL := 4
const BLINK_POOL := 3
const RING_TIME := 0.55
const BLINK_TIME := 0.28
const HARD_HIT := 4.0
const FAR_EVENT := 60.0

var race: Node
var profile: String = ""
var budget: Dictionary = BUDGETS.medium
var reduced_motion: bool = false
var counts: Dictionary = {}
var boost_stars: CPUParticles3D
var boost_glow: CPUParticles3D
var drift_sparks: Array[CPUParticles3D] = []
var wall_sparks: CPUParticles3D
var landing_dust: CPUParticles3D
var star_bursts: Array[CPUParticles3D] = []
var confetti: Array[CPUParticles3D] = []
var rings: Array[MeshInstance3D] = []
var blinks: Array[MeshInstance3D] = []
var drift_tier: int = -1

var _ring_age: Array[float] = []
var _ring_size: Array[float] = []
var _ring_color: Array[Color] = []
var _blink_age: Array[float] = []
var _blink_size: Array[float] = []
var _blink_color: Array[Color] = []
var _ring_cursor: int = 0
var _blink_cursor: int = 0
var _burst_cursor: int = 0
var _confetti_cursor: int = 0
var _previous_boost: bool = false
var _was_airborne: bool = false
var _air_seconds: float = 0.0
var _wall_timer: float = 0.0
var _wall_at := Vector3.ZERO
var _wall_out := Vector3.RIGHT
var _wall_cooldown: float = 0.0
var _frozen: bool = false
## Nodes that travel with the player for their short life: node -> world offset.
var _followers: Dictionary = {}
var _star_mesh: ArrayMesh
var _glow_mesh: QuadMesh
var _confetti_mesh: QuadMesh
var _ring_mesh: ArrayMesh


func _ready() -> void:
	name = "KartFxSpectacle"
	_star_mesh = STAR_SOURCE._star_mesh()
	_glow_mesh = _make_glow_mesh(false)
	_confetti_mesh = _make_confetti_mesh()
	_ring_mesh = _make_ring_mesh()
	boost_stars = _emitter("BoostStars", _star_mesh)
	boost_stars.lifetime = 0.7
	boost_stars.spread = 22.0
	boost_stars.gravity = Vector3(0, 1.2, 0)
	boost_stars.scale_amount_min = 0.55
	boost_stars.scale_amount_max = 1.15
	boost_stars.angular_velocity_min = -260.0
	boost_stars.angular_velocity_max = 260.0
	boost_stars.color_initial_ramp = _palette([
		Color("fff27a"), Color("ff7ab6"), Color("6ff3ff"), Color("ffffff"), Color("ffb347")
	])
	boost_stars.color_ramp = _fade(0.55)
	boost_glow = _emitter("BoostGlowTail", _make_glow_mesh(true))
	boost_glow.lifetime = 0.5
	boost_glow.spread = 9.0
	boost_glow.gravity = Vector3(0, 0.6, 0)
	boost_glow.scale_amount_min = 2.4
	boost_glow.scale_amount_max = 3.8
	boost_glow.scale_amount_curve = _shrink()
	boost_glow.color_initial_ramp = _palette([Color("fff1a8"), Color("ffb347"), Color("ff6a2a")])
	boost_glow.color_ramp = _fade(0.4)
	for index in range(2):
		var sparks := _emitter("DriftGlow%d" % index, _glow_mesh)
		sparks.lifetime = 0.5
		sparks.spread = 34.0
		sparks.gravity = Vector3(0, -8.0, 0)
		sparks.scale_amount_min = 1.0
		sparks.scale_amount_max = 2.0
		sparks.scale_amount_curve = _shrink()
		sparks.color_ramp = _fade(0.55)
		drift_sparks.append(sparks)
	wall_sparks = _emitter("WallStars", _star_mesh)
	wall_sparks.lifetime = 0.55
	wall_sparks.spread = 55.0
	wall_sparks.gravity = Vector3(0, -7.0, 0)
	wall_sparks.scale_amount_min = 0.7
	wall_sparks.scale_amount_max = 1.5
	wall_sparks.angular_velocity_min = -360.0
	wall_sparks.angular_velocity_max = 360.0
	wall_sparks.color_initial_ramp = _palette([Color("ffffff"), Color("ffe45c"), Color("ff9a3c")])
	wall_sparks.color_ramp = _fade(0.6)
	landing_dust = _emitter("LandingDust", _glow_mesh)
	landing_dust.one_shot = true
	landing_dust.local_coords = true
	landing_dust.explosiveness = 1.0
	landing_dust.lifetime = 0.7
	landing_dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	landing_dust.emission_ring_radius = 1.6
	landing_dust.emission_ring_inner_radius = 1.3
	landing_dust.emission_ring_height = 0.05
	landing_dust.emission_ring_axis = Vector3.UP
	landing_dust.direction = Vector3.UP
	landing_dust.spread = 80.0
	landing_dust.initial_velocity_min = 1.5
	landing_dust.initial_velocity_max = 3.5
	landing_dust.radial_accel_min = 6.0
	landing_dust.radial_accel_max = 11.0
	landing_dust.gravity = Vector3(0, -2.0, 0)
	landing_dust.scale_amount_min = 2.2
	landing_dust.scale_amount_max = 3.6
	landing_dust.color = Color(1.0, 0.95, 0.82, 0.85)
	landing_dust.color_ramp = _fade(0.3)
	for index in range(3):
		var burst := _emitter("StarBurst%d" % index, _star_mesh)
		burst.one_shot = true
		burst.local_coords = true
		burst.explosiveness = 1.0
		burst.lifetime = 0.8
		burst.spread = 180.0
		burst.initial_velocity_min = 3.5
		burst.initial_velocity_max = 7.5
		burst.gravity = Vector3(0, -6.0, 0)
		burst.damping_min = 1.0
		burst.damping_max = 2.5
		burst.scale_amount_min = 1.0
		burst.scale_amount_max = 2.2
		burst.angular_velocity_min = -300.0
		burst.angular_velocity_max = 300.0
		burst.color_ramp = _fade(0.7)
		star_bursts.append(burst)
	for index in range(3):
		var paper := _emitter("Confetti%d" % index, _confetti_mesh)
		paper.one_shot = true
		paper.local_coords = true
		paper.explosiveness = 0.96
		paper.lifetime = 1.2
		paper.direction = Vector3.UP
		paper.spread = 70.0
		paper.initial_velocity_min = 4.0
		paper.initial_velocity_max = 9.0
		paper.gravity = Vector3(0, -8.5, 0)
		paper.damping_min = 1.2
		paper.damping_max = 2.6
		paper.scale_amount_min = 0.8
		paper.scale_amount_max = 1.6
		paper.angle_min = 0.0
		paper.angle_max = 360.0
		paper.angular_velocity_min = -540.0
		paper.angular_velocity_max = 540.0
		paper.color_initial_ramp = _palette(CONFETTI_COLORS)
		paper.color_ramp = _fade(0.85)
		confetti.append(paper)
	for index in range(RING_POOL):
		var ring := MeshInstance3D.new()
		ring.name = "PulseRing%d" % index
		ring.mesh = _ring_mesh
		ring.material_override = _flat_material(false)
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ring.top_level = true
		ring.visible = false
		add_child(ring)
		rings.append(ring)
		_ring_age.append(RING_TIME)
		_ring_size.append(1.0)
		_ring_color.append(Color.WHITE)
	for index in range(BLINK_POOL):
		var blink := MeshInstance3D.new()
		blink.name = "LightBlink%d" % index
		blink.mesh = _glow_mesh
		var material := _glow_material(true)
		material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		material.billboard_keep_scale = true
		material.no_depth_test = false
		blink.material_override = material
		blink.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		blink.top_level = true
		blink.visible = false
		add_child(blink)
		blinks.append(blink)
		_blink_age.append(BLINK_TIME)
		_blink_size.append(1.0)
		_blink_color.append(Color.WHITE)
	_apply_profile("medium")


func bind_race(owner: Node) -> void:
	race = owner
	reduced_motion = bool(race.get("reduced_motion"))
	_apply_profile(_profile_of(race), true)
	reset()


static func _profile_of(owner: Node) -> String:
	var value: String = str(owner.get("graphics_profile"))
	return value if BUDGETS.has(value) else ("high" if value == "ultra" else "medium")


func _apply_profile(next: String, force: bool = false) -> void:
	if not BUDGETS.has(next):
		next = "medium"
	if next == profile and not force:
		return
	profile = next
	budget = BUDGETS[next]
	var share := 0.5 if reduced_motion else 1.0
	boost_stars.amount = _amount("boost_stars", share)
	boost_glow.amount = _amount("boost_glow", share)
	for sparks in drift_sparks:
		sparks.amount = _amount("drift", share)
	wall_sparks.amount = _amount("wall", share)
	landing_dust.amount = _amount("dust", share)
	for burst in star_bursts:
		burst.amount = _amount("burst", share)


func _amount(key: String, share: float) -> int:
	return maxi(3, int(round(float(budget[key]) * share)))


func reset() -> void:
	if not is_instance_valid(boost_stars):
		return
	for node in _emitters():
		node.emitting = false
		node.restart()
		node.emitting = false
	for index in range(rings.size()):
		rings[index].visible = false
		_ring_age[index] = RING_TIME
	for index in range(blinks.size()):
		blinks[index].visible = false
		_blink_age[index] = BLINK_TIME
	drift_tier = -1
	_followers.clear()
	_ring_cursor = 0
	_blink_cursor = 0
	_burst_cursor = 0
	_confetti_cursor = 0
	_previous_boost = false
	_was_airborne = false
	_air_seconds = 0.0
	_wall_timer = 0.0
	_wall_cooldown = 0.0
	_set_frozen(false)


func _emitters() -> Array[CPUParticles3D]:
	var all: Array[CPUParticles3D] = [boost_stars, boost_glow, wall_sparks, landing_dust]
	all.append_array(drift_sparks)
	all.append_array(star_bursts)
	all.append_array(confetti)
	return all


func _set_frozen(value: bool) -> void:
	if value == _frozen:
		return
	_frozen = value
	for node in _emitters():
		node.speed_scale = 0.0 if value else 1.0


# --- hooks from the race -----------------------------------------------------


## The player's kart is pressed against the rail this tick ([param outward]
## points from the kart to the rail, world space; [param into_wall] in m/s).
func rail_contact(kart: Node3D, outward: Vector3, into_wall: float, speed: float) -> void:
	if not _can_emit() or not is_instance_valid(kart) or into_wall <= 0.0 or absf(speed) < 2.0:
		return
	_wall_out = outward.normalized()
	_wall_at = kart.global_position + _wall_out * 0.95 + kart.global_basis.y.normalized() * 0.45
	_wall_timer = 0.12
	if into_wall > HARD_HIT and _wall_cooldown <= 0.0:
		_wall_cooldown = 0.45
		_star_burst(_wall_at, Color("fff3a0"), Color("ff9a3c"), kart)
		_blink(_wall_at, Color(1.0, 0.86, 0.5), 2.2, kart)
		_count("wall_hits")


## An item event of the race (same ids as kart_fx_director.EVENTS).
func item_event(event_id: String, at: Vector3, strength: float = 1.0) -> void:
	if not ITEM_EVENTS.has(event_id) or not is_instance_valid(race) or bool(race.paused):
		return
	var spec: Array = ITEM_EVENTS[event_id]
	# Events at the player's own kart travel with it; a hit rival stays put.
	var anchor: Node3D = null
	if is_instance_valid(race.player):
		var away: float = (race.player as Node3D).global_position.distance_to(at)
		if away > FAR_EVENT:
			# Rivals far up or down the road must not use up the small pools.
			return
		if away < 3.0:
			anchor = race.player
	_confetti_burst(at, float(spec[0]) * clampf(strength, 0.5, 1.2), anchor)
	_blink(at, spec[1], float(spec[2]) * clampf(strength, 0.6, 1.2), anchor)
	if bool(spec[3]):
		_star_burst(at, Color("fff3a0"), Color("ff8fb8"), anchor)
	_count("item:" + event_id)


# --- per race tick -----------------------------------------------------------


func advance(delta: float) -> void:
	if not is_instance_valid(race) or not is_instance_valid(race.player):
		return
	var reduce := bool(race.reduced_motion)
	if reduce != reduced_motion:
		reduced_motion = reduce
		_apply_profile(profile, true)
	_apply_profile(_profile_of(race))
	if bool(race.paused):
		_set_frozen(true)
		return
	_set_frozen(false)
	var step := clampf(delta, 0.0, 0.1)
	_advance_rings(step)
	_advance_blinks(step)
	_wall_timer = maxf(0.0, _wall_timer - step)
	_wall_cooldown = maxf(0.0, _wall_cooldown - step)
	var kart: Node3D = race.player
	_advance_followers(kart)
	if not _can_emit():
		boost_stars.emitting = false
		boost_glow.emitting = false
		wall_sparks.emitting = false
		for sparks in drift_sparks:
			sparks.emitting = false
		drift_tier = -1
		_previous_boost = false
		_was_airborne = false
		return
	var speed: float = absf(float(race.speed))
	var heading: float = float(race.player_heading)
	var frame: Basis = kart.get_parent().global_basis if kart.get_parent() is Node3D else Basis.IDENTITY
	var forward := (frame * Vector3(-sin(heading), 0.0, -cos(heading))).normalized()
	var up := (frame * Vector3.UP).normalized()
	var right := forward.cross(up).normalized()
	var grounded: bool = not bool(race.airborne)
	_advance_boost(kart, forward, up, speed)
	_advance_drift(kart, forward, up, right, speed, grounded)
	_advance_wall(forward, up, speed)
	_advance_landing(kart, step, grounded)


func _advance_boost(kart: Node3D, forward: Vector3, up: Vector3, speed: float) -> void:
	var boosting: bool = float(race.boost_time) > 0.0 and speed > 0.5
	var tail := kart.global_position - forward * 0.95 + up * 0.62
	if boosting:
		# Stars keep most of the kart's speed: they fan out sideways and upwards
		# around the tail instead of vanishing under the chase camera.
		# They must not drift back into the camera, where a star fills the screen.
		var carried := forward * speed * 0.97 + up * 2.4
		boost_stars.global_position = tail
		boost_stars.direction = carried.normalized()
		boost_stars.spread = clampf(rad_to_deg(atan2(3.6, maxf(speed, 3.0))), 6.0, 40.0)
		boost_stars.initial_velocity_min = carried.length() * 0.95
		boost_stars.initial_velocity_max = carried.length()
		boost_stars.gravity = -up * 3.0
		var glow := forward * speed * 0.86 + up * 0.5
		boost_glow.global_position = tail - up * 0.3
		boost_glow.direction = glow.normalized()
		boost_glow.spread = 1.5
		boost_glow.initial_velocity_min = glow.length() * 0.94
		boost_glow.initial_velocity_max = glow.length()
		if not _previous_boost:
			_count("boost_starts")
			# A ring of air where the turbo ignites, standing upright behind the kart.
			_ring(Transform3D(Basis(forward.cross(up).normalized(), forward, up), tail), Color("7ff4ff"), 3.4, kart)
			_star_burst(tail, Color("fff27a"), Color("6ff3ff"), kart)
	boost_stars.emitting = boosting
	boost_glow.emitting = boosting
	_previous_boost = boosting


func _advance_drift(kart: Node3D, forward: Vector3, up: Vector3, right: Vector3, speed: float, grounded: bool) -> void:
	var drifting: bool = bool(race.drifting) and absf(float(race.steering)) > 0.2 and speed > 1.0 and grounded
	if not drifting:
		for sparks in drift_sparks:
			sparks.emitting = false
		drift_tier = -1
		return
	var tier := 0
	for index in range(DRIFT_TIERS.size()):
		if float(race.drift_charge) >= DRIFT_TIERS[index]:
			tier = index + 1
	var color: Color = DRIFT_COLORS[tier]
	var side := signf(float(race.steering))
	var tyres := _rear_tyres(kart, right, forward, up)
	for index in range(drift_sparks.size()):
		var sparks := drift_sparks[index]
		sparks.global_position = tyres[index]
		# Thrown outwards and up while keeping most of the kart's speed (see header).
		var thrown := forward * speed * 0.78 - right * side * (2.2 + 0.4 * float(tier)) + up * (3.0 + 0.5 * float(tier))
		sparks.direction = thrown.normalized()
		sparks.spread = clampf(rad_to_deg(atan2(1.6, maxf(speed, 3.0))), 4.0, 30.0)
		sparks.initial_velocity_min = thrown.length() * 0.9
		sparks.initial_velocity_max = thrown.length()
		sparks.gravity = -up * 8.0
		sparks.scale_amount_max = 2.0 + 0.4 * float(tier)
		sparks.color = color
		sparks.emitting = true
	if tier != drift_tier:
		if drift_tier >= 0 and tier > drift_tier:
			# Next tier reached: the colour change is announced, not just swapped.
			var middle := (tyres[0] + tyres[1]) * 0.5
			_star_burst(middle + up * 0.5, color, Color.WHITE, kart)
			_ring(Transform3D(Basis(right, up, -forward), middle + up * 0.06), color, 3.2, kart)
			_count("drift_tier_ups")
		drift_tier = tier
		_count("drift_color:%d" % tier)


func _rear_tyres(kart: Node3D, right: Vector3, forward: Vector3, up: Vector3) -> Array[Vector3]:
	var result: Array[Vector3] = []
	var drive_fx = race.get("drive_fx")
	if is_instance_valid(drive_fx) and drive_fx.has_method("_rear_tyres") and kart.get("sparks") != null:
		for tyre in drive_fx._rear_tyres(kart):
			result.append((tyre as Node3D).global_position + up * 0.12)
	if result.size() < 2:
		result = [
			kart.global_position - right * 0.7 - forward * 0.75 + up * 0.2,
			kart.global_position + right * 0.7 - forward * 0.75 + up * 0.2,
		]
	return result


func _advance_wall(forward: Vector3, up: Vector3, speed: float) -> void:
	var scraping := _wall_timer > 0.0
	if scraping:
		wall_sparks.global_position = _wall_at
		var thrown := forward * speed * 0.6 - _wall_out * 2.0 + up * 3.2
		wall_sparks.direction = thrown.normalized()
		wall_sparks.spread = clampf(rad_to_deg(atan2(2.4, maxf(speed * 0.6, 2.0))), 8.0, 55.0)
		wall_sparks.initial_velocity_min = thrown.length() * 0.8
		wall_sparks.initial_velocity_max = thrown.length()
		if not wall_sparks.emitting:
			_count("wall_scrapes")
	wall_sparks.emitting = scraping


func _advance_landing(kart: Node3D, step: float, grounded: bool) -> void:
	if not grounded:
		_air_seconds += step
		_was_airborne = true
		return
	if _was_airborne and _air_seconds >= 0.22:
		var basis := kart.global_basis.orthonormalized()
		var at := kart.global_position + basis.y * 0.07
		# Wider than the kart from the first frames, or the body hides it.
		var size := clampf(6.5 + _air_seconds * 3.0, 6.5, 9.5)
		_ring(Transform3D(basis, at), Color(1.0, 0.93, 0.62), size, kart)
		landing_dust.global_transform = Transform3D(basis, at + basis.y * 0.1)
		_follow(landing_dust, kart)
		landing_dust.restart()
		landing_dust.emitting = true
		_count("landings")
	_was_airborne = false
	_air_seconds = 0.0


# --- building blocks ---------------------------------------------------------


func _follow(node: Node3D, anchor: Node3D) -> void:
	if is_instance_valid(anchor):
		_followers[node] = node.global_position - anchor.global_position
	else:
		_followers.erase(node)


func _advance_followers(kart: Node3D) -> void:
	for node in _followers.keys():
		var live: bool = node.visible if node is MeshInstance3D else (node as CPUParticles3D).emitting
		if not live:
			_followers.erase(node)
			continue
		(node as Node3D).global_position = kart.global_position + (_followers[node] as Vector3)


func _star_burst(at: Vector3, first: Color, second: Color, anchor: Node3D = null) -> void:
	var burst := star_bursts[_burst_cursor]
	_burst_cursor = (_burst_cursor + 1) % star_bursts.size()
	burst.color_initial_ramp = _palette([first, second, Color.WHITE])
	burst.global_position = at
	_follow(burst, anchor)
	burst.restart()
	burst.emitting = true
	_count("star_bursts")


func _confetti_burst(at: Vector3, share: float, anchor: Node3D = null) -> void:
	var pool := mini(int(budget.confetti_pool), confetti.size())
	_confetti_cursor = _confetti_cursor % pool
	var paper := confetti[_confetti_cursor]
	_confetti_cursor = (_confetti_cursor + 1) % pool
	paper.amount = maxi(6, int(float(budget.confetti) * share * (0.5 if reduced_motion else 1.0)))
	paper.global_position = at
	_follow(paper, anchor)
	paper.restart()
	paper.emitting = true
	_count("confetti_bursts")
	counts["confetti_pieces"] = int(counts.get("confetti_pieces", 0)) + paper.amount


## Flat ring in the X/Z plane of [param placed], growing to [param size] metres.
func _ring(placed: Transform3D, color: Color, size: float, anchor: Node3D = null) -> void:
	var ring := rings[_ring_cursor]
	_ring_age[_ring_cursor] = 0.0
	_ring_size[_ring_cursor] = size
	_ring_color[_ring_cursor] = color
	ring.global_transform = Transform3D(placed.basis.orthonormalized().scaled(Vector3.ONE * 0.2), placed.origin)
	(ring.material_override as StandardMaterial3D).albedo_color = color
	ring.visible = true
	_follow(ring, anchor)
	_ring_cursor = (_ring_cursor + 1) % rings.size()
	_count("rings")


func _advance_rings(step: float) -> void:
	for index in range(rings.size()):
		if _ring_age[index] >= RING_TIME:
			continue
		_ring_age[index] += step
		var ring := rings[index]
		var t := clampf(_ring_age[index] / RING_TIME, 0.0, 1.0)
		if t >= 1.0:
			ring.visible = false
			continue
		var grow := (0.25 + 0.75 * (1.0 - (1.0 - t) * (1.0 - t))) * _ring_size[index] * 0.5
		ring.global_transform = Transform3D(
			ring.global_basis.orthonormalized().scaled(Vector3.ONE * maxf(0.2, grow)), ring.global_position
		)
		var color := _ring_color[index]
		color.a = (1.0 - t) * 0.9
		(ring.material_override as StandardMaterial3D).albedo_color = color


## A short, world-anchored light blink (never a screen flash). Off with reduced motion.
func _blink(at: Vector3, color: Color, size: float, anchor: Node3D = null) -> void:
	if reduced_motion:
		return
	var blink := blinks[_blink_cursor]
	_blink_age[_blink_cursor] = 0.0
	_blink_size[_blink_cursor] = size
	_blink_color[_blink_cursor] = color
	blink.global_position = at
	blink.scale = Vector3.ONE * size * 0.6
	(blink.material_override as StandardMaterial3D).albedo_color = color
	blink.visible = true
	_follow(blink, anchor)
	_blink_cursor = (_blink_cursor + 1) % blinks.size()
	_count("blinks")


func _advance_blinks(step: float) -> void:
	for index in range(blinks.size()):
		if _blink_age[index] >= BLINK_TIME:
			continue
		_blink_age[index] += step
		var blink := blinks[index]
		var t := clampf(_blink_age[index] / BLINK_TIME, 0.0, 1.0)
		if t >= 1.0:
			blink.visible = false
			continue
		blink.scale = Vector3.ONE * _blink_size[index] * (0.6 + 0.9 * t)
		var color := _blink_color[index]
		color.a = (1.0 - t) * (1.0 - t) * 0.7
		(blink.material_override as StandardMaterial3D).albedo_color = color


func _can_emit() -> bool:
	return (
		is_instance_valid(race) and is_instance_valid(race.player) and not bool(race.paused)
		and bool(race.racing) and not bool(race.finished) and not bool(race.menu_active)
	)


func _count(tag: String) -> void:
	counts[tag] = int(counts.get(tag, 0)) + 1


func _emitter(label: String, mesh: Mesh) -> CPUParticles3D:
	var particles := CPUParticles3D.new()
	particles.name = label
	particles.mesh = mesh
	particles.emitting = false
	particles.local_coords = false
	particles.top_level = true
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	particles.amount = 8
	add_child(particles)
	return particles


static func _palette(colors: Array) -> Gradient:
	var gradient := Gradient.new()
	gradient.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	var offsets := PackedFloat32Array()
	var values := PackedColorArray()
	for index in range(colors.size()):
		offsets.append(float(index) / float(colors.size()))
		values.append(colors[index])
	gradient.offsets = offsets
	gradient.colors = values
	return gradient


## Opaque until [param hold] of the lifetime, then fading out.
static func _fade(hold: float) -> Gradient:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, hold, 1.0])
	gradient.colors = PackedColorArray([Color.WHITE, Color.WHITE, Color(1, 1, 1, 0)])
	return gradient


static func _shrink() -> Curve:
	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 1.0))
	curve.add_point(Vector2(1.0, 0.25))
	return curve


static func _glow_material(additive: bool) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if additive:
		material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	var glow := Gradient.new()
	glow.offsets = PackedFloat32Array([0.0, 0.3, 0.62, 1.0])
	glow.colors = PackedColorArray([
		Color(1, 1, 1, 1), Color(1, 1, 1, 0.95), Color(1, 1, 1, 0.45), Color(1, 1, 1, 0)
	])
	var dot := GradientTexture2D.new()
	dot.gradient = glow
	dot.fill = GradientTexture2D.FILL_RADIAL
	dot.fill_from = Vector2(0.5, 0.5)
	dot.fill_to = Vector2(0.5, 0.0)
	dot.width = 32
	dot.height = 32
	material.albedo_texture = dot
	return material


static func _make_glow_mesh(additive: bool) -> QuadMesh:
	var quad := QuadMesh.new()
	quad.size = Vector2(0.26, 0.26)
	quad.material = _glow_material(additive)
	return quad


static func _flat_material(billboard: bool) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	if billboard:
		material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	return material


static func _make_confetti_mesh() -> QuadMesh:
	var quad := QuadMesh.new()
	quad.size = Vector2(0.15, 0.24)
	quad.material = _flat_material(true)
	return quad


## Unit ring (outer radius 1) in the X/Z plane with a soft inner and outer edge.
static func _make_ring_mesh() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bands: Array[Vector2] = [Vector2(0.74, 0.0), Vector2(0.86, 1.0), Vector2(0.94, 1.0), Vector2(1.0, 0.0)]
	var segments := 28
	for index in range(segments):
		var a := TAU * float(index) / float(segments)
		var b := TAU * float(index + 1) / float(segments)
		for band in range(bands.size() - 1):
			var inner := bands[band]
			var outer := bands[band + 1]
			var corners: Array = [
				[a, inner], [a, outer], [b, outer], [a, inner], [b, outer], [b, inner]
			]
			for corner in corners:
				var angle: float = corner[0]
				var edge: Vector2 = corner[1]
				surface.set_color(Color(1, 1, 1, edge.y))
				surface.add_vertex(Vector3(cos(angle) * edge.x, 0.0, sin(angle) * edge.x))
	return surface.commit()


func visual_state() -> Dictionary:
	var live_rings := 0
	for ring in rings:
		live_rings += 1 if ring.visible else 0
	var live_blinks := 0
	for blink in blinks:
		live_blinks += 1 if blink.visible else 0
	return {
		"profile": profile,
		"reduced_motion": reduced_motion,
		"frozen": _frozen,
		"boost_trail": boost_stars.emitting,
		"boost_star_amount": boost_stars.amount,
		"boost_glow_amount": boost_glow.amount,
		"drift_active": drift_sparks[0].emitting and drift_sparks[1].emitting,
		"drift_tier": drift_tier,
		"drift_color": drift_sparks[0].color,
		"drift_amount": drift_sparks[0].amount,
		"wall_active": wall_sparks.emitting,
		"wall_amount": wall_sparks.amount,
		"landing_dust": landing_dust.emitting,
		"dust_amount": landing_dust.amount,
		"live_rings": live_rings,
		"live_blinks": live_blinks,
		"counts": counts.duplicate(),
	}
