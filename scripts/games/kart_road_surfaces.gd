class_name LumoKartRoadSurfaces
extends RefCounted
const POWERTRAIN = preload("res://scripts/games/kart_powertrain.gd")
## One road surface per course, so every track is recognisable by its ground
## alone. Styles are implemented in assets/shaders/kart_asphalt.gdshader.
## Courses without an entry keep the classic asphalt (Holo-City); Candy and
## Dschungelherz bring their own road shaders.

const ASPHALT: int = 0
const FOREST_PATH: int = 1
const STONE_SLABS: int = 2
const SAND: int = 3
const SNOW_ICE: int = 4
const BASALT_LAVA: int = 5
const STAR_GLASS: int = 6
const LAB_TILES: int = 7
## The contact rule consumes the same resolved pieces that build the visible
## ice. No random shader patch changes grip and no actor receives an exemption.
const ICE_GRIP_FACTOR: float = 0.18
const PIECES_META: StringName = &"track_pieces"
const SURFACE_REVISION: String = "20261129-ice-1"

## tint: main colour, detail: second colour of the style, marking: lane paint
## that stays readable on this ground, matte: asphalt only.
const SURFACES: Dictionary = {
	"sonnenhafen": {"style": ASPHALT, "tint": Color("4d525b"), "detail": Color("6b6f76"),
		"marking": Color("f5f7e9"), "matte": 0.6},
	"zauberwald": {"style": FOREST_PATH, "tint": Color("7a5a3c"), "detail": Color("3f7d3e"),
		"marking": Color("f3e7b8"), "matte": 1.0},
	"jungle_temple": {"style": STONE_SLABS, "tint": Color("9a9680"), "detail": Color("5f9a55"),
		"marking": Color("fff2c4"), "matte": 1.0},
	"bergwelt": {"style": STONE_SLABS, "tint": Color("7d84bd"), "detail": Color("c9d4ff"),
		"marking": Color("f4f6ff"), "matte": 1.0},
	"crystal_canyon": {"style": STONE_SLABS, "tint": Color("766e88"), "detail": Color("a2a0b3"),
		"marking": Color("f4efff"), "matte": 1.0},
	"desert_drift": {"style": SAND, "tint": Color("bd9867"), "detail": Color("866641"),
		"marking": Color("fff6dd"), "matte": 1.0},
	"winter_sprint": {"style": SNOW_ICE, "tint": Color("b9cedd"), "detail": Color("689dbd"),
		"marking": Color("2f5fae"), "matte": 1.0},
	"volcano_night": {"style": BASALT_LAVA, "tint": Color("46404a"), "detail": Color("ff7a1f"),
		"marking": Color("ffd9a0"), "matte": 1.0, "decoration_energy": 0.42},
	"galaxy_ringway": {"style": STAR_GLASS, "tint": Color("4f5477"), "detail": Color("8fb4d3"),
		"marking": Color("dff1ff"), "matte": 1.0, "decoration_energy": 0.80},
	"learning_lab": {"style": LAB_TILES, "tint": Color("9eafc1"), "detail": Color("348aa6"),
		"marking": Color("27407a"), "matte": 1.0},
}


## After EXPANSION.prepare: Winter's authored ice choice owns the clear
## 820..1000m approach. The expansion template's unrelated eight-metre gap
## at 842m would put that warning in mid-air. The three snow crests, glacier
## jump and bridge are authored separately by THRILLS/PASSAGES and remain.
static func prepare(world) -> void:
	if str(world.track_id) == "winter_sprint":
		world.jump = {}


static func has_surface(track_id: String) -> bool:
	return SURFACES.has(track_id)


static func surface(track_id: String) -> Dictionary:
	return SURFACES.get(track_id, {})


## Lane paint colour for [param track_id]; [param fallback] on classic asphalt.
static func marking(track_id: String, fallback: Color) -> Color:
	return surface(track_id).get("marking", fallback)


## Colour other road-coloured pieces (loops, ramps) should match.
static func tint(track_id: String, fallback: Color) -> Color:
	return surface(track_id).get("tint", fallback)


static func apply(material: ShaderMaterial, track_id: String) -> void:
	var entry: Dictionary = surface(track_id)
	if entry.is_empty():
		return
	material.set_shader_parameter("road_tint", entry.tint)
	material.set_shader_parameter("detail_tint", entry.detail)
	material.set_shader_parameter("surface_style", int(entry.style))
	material.set_shader_parameter("surface_matte", float(entry.matte))
	material.set_shader_parameter("authored_ice_only", track_id == "winter_sprint")
	material.set_shader_parameter("decoration_energy", float(entry.get("decoration_energy", 1.0)))


## One authored lane choice on Winter-Sprint, following the glacier bridge
## and before the avalanche crest. Its warning replaces a generic bottleneck
## in spectacle planning; it does not stack on top of the glacier tunnel.
## The icy inside lane keeps its speed but resists abrupt direction changes;
## the broad packed-snow lane on the right retains normal grip.
static func authored_markers(world) -> Array:
	if str(world.track_id) != "winter_sprint":
		return []
	return [{"name": "WinterIceLane", "type": "hazard_zone", "distance": 940.0,
		"lane": -2.65, "params": {"kind": "ice", "length": 40.0, "width": 4.2,
			"grip_factor": ICE_GRIP_FACTOR, "warning_lead_m": 120.0,
			"warning_speed_mps": 75.0, "safe_lane": 2.5,
			"warning_text": "EIS LINKS\nRechts sicher", "authored_surface": true}}]


## Kept separate from the piece's own placement check: spectacle planning must
## leave this authored run-up, ice band and recovery corridor available.
static func reserved_ranges(world) -> Array:
	var result: Array = []
	for marker: Dictionary in authored_markers(world):
		result.append(Vector2(float(marker.distance) - float(marker.params.warning_lead_m),
			float(marker.distance) + float(marker.params.length) + 20.0))
	return result


## Surface contact is a property of the resolved road, shared by human and AI.
## Call only for grounded vehicles. A rejected/unbuilt marker cannot affect grip.
static func get_surface_grip(world, distance: float, lateral: float, _actor: int = -1) -> float:
	var result: float = 1.0
	for piece: Dictionary in world.get_meta(PIECES_META, []):
		if str(piece.get("type", "")) != "hazard_zone":
			continue
		var params: Dictionary = piece.get("params", {})
		if str(params.get("kind", "")) != "ice":
			continue
		if distance < float(piece.start) or distance > float(piece.end):
			continue
		if absf(lateral - float(piece.lane)) > float(params.width) * 0.5:
			continue
		result = minf(result, clampf(float(params.get("grip_factor", ICE_GRIP_FACTOR)), 0.05, 1.0))
	return result


## Uses only the visible authored signs/lanes. Cautious drivers select snow;
## every third faster rival and the pro profile may take the icy inside line.
## This changes preparation, never the common contact or traction rule.
static func rival_lane(world, distance: float, index: int, difficulty: String, fallback: float) -> float:
	for piece: Dictionary in world.get_meta(PIECES_META, []):
		var params: Dictionary = piece.get("params", {})
		if not bool(params.get("authored_surface", false)) or str(params.get("kind", "")) != "ice":
			continue
		var lead: float = float(params.get("warning_lead_m", 120.0))
		var start: float = float(piece.start)
		var end: float = float(piece.end)
		if distance < start - lead or distance > end + 20.0:
			continue
		var cautious: bool = difficulty == "gemuetlich" or (difficulty != "pro" and posmod(index, 3) != 0)
		var target: float = float(params.safe_lane) if cautious else float(piece.lane)
		var approach: float = smoothstep(start - lead, start - lead * 0.35, distance)
		var recovery: float = 1.0 - smoothstep(end, end + 20.0, distance)
		return lerpf(fallback, target, approach * recovery)
	return fallback


## Exact exponential response for a constant steering target over this step.
## The response time is measured in seconds, not in number of physics ticks.
## This is the only ice-direction integrator; TrackPieces.race_tick is HUD-only
## for ice, so player and rivals cannot accidentally stack different effects.
static func blend_velocity(previous: Vector3, target: Vector3, base_rate: float,
	grip_factor: float, delta: float) -> Vector3:
	if delta <= 0.0:
		return previous
	var rate: float = maxf(base_rate, 0.0) * clampf(grip_factor, 0.0, 1.0)
	return previous.lerp(target, POWERTRAIN.grip_response(rate, delta))


## Kulissen-Paket: Pfuetzen/Naesse je Strecke (0 trocken .. 1 nass nach Regen).
const WETNESS: Dictionary = {
	"holo_city": 0.75, "zauberwald": 0.4, "jungle_temple": 0.3, "sonnenhafen": 0.12,
	"bergwelt": 0.15, "crystal_canyon": 0.2,
}
## Grasnarbe im Bankett je Strecke.
const VERGE_GRASS: Dictionary = {
	"winter_sprint": Color("dfe8f2"), "desert_drift": Color("b89a62"), "volcano_night": Color("4a3a36"),
	"holo_city": Color("3a4a5a"), "galaxy_ringway": Color("3a3460"), "learning_lab": Color("9ab0c0"),
	"crystal_canyon": Color("6a5a8a"), "bergwelt": Color("4f7a5a"),
}


static func verge_grass(track_id: String) -> Color:
	return VERGE_GRASS.get(track_id, Color("5f8a3e"))


## Plastische Feinstruktur, Risse, Gullys, Reifenabrieb und Pfuetzen (nicht auf LOW).
static func apply_detail(material: ShaderMaterial, track_id: String, low_detail: bool) -> void:
	material.set_shader_parameter("road_detail", 0.0 if low_detail else 1.0)
	material.set_shader_parameter("wetness", 0.0 if low_detail else float(WETNESS.get(track_id, 0.0)))
