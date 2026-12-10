extends RefCounted
## Coastal hill relief for Sonnenhafen's extended island.
##
## The 1.85 km course rings an island whose inland was a flat plain with a
## regular lattice of sand spots. This relief turns that plain into rolling
## coastal hills, so the raised coast road looks at slopes, groves and a hill
## village instead of an empty floor. Pure terrain shaping: the legacy harbour
## core, every road corridor, the tidal inlet and the shoreline keep their
## existing heights. No collision, checkpoint or route data is involved.

## Inside this radius the original harbour ring keeps its built ground.
const CORE_INNER_M := 128.0
const CORE_OUTER_M := 190.0
## Hills start beyond the dressed road corridor and reach full height inland.
const ROAD_NEAR_M := 46.0
const ROAD_FAR_M := 128.0
## Search radius for the nearest road sample.
const QUERY_M := 205.0
const FOOT_M := 2.2
const CREST_M := 27.0


static func active(world) -> bool:
	return world.track_id == "sonnenhafen" and world.world_extent.x > 160.0


static func core_fade(x: float, z: float) -> float:
	return smoothstep(CORE_INNER_M, CORE_OUTER_M, Vector2(x, z * 1.1).length())


## 0..1 irregular hill pattern. Three wave fields at unrelated angles and
## scales break the egg-crate lattice of the old ground.
static func pattern(x: float, z: float) -> float:
	var a: float = sin(x * 0.0171 + 0.7) * cos(z * 0.0153 - 1.1)
	var b: float = sin((x * 0.62 + z * 0.78) * 0.0263 + 2.3)
	var c: float = cos((x * 0.83 - z * 0.55) * 0.0437 + 0.4)
	return clampf(0.5 + 0.33 * a + 0.15 * b + 0.07 * c, 0.0, 1.0)


## Replacement for the lattice ground outside the harbour core: gentle and
## always above the sand line, so beaches appear only at the real shore.
static func meadow(x: float, z: float, legacy_base: float) -> float:
	var soft: float = 1.15 + 0.75 * sin((x * 0.71 - z * 0.44) * 0.031 + 1.9) \
		+ 0.4 * cos((x * 0.38 + z * 0.9) * 0.057 - 0.6)
	return lerpf(legacy_base, soft, core_fade(x, z))


## Additional hill height (metres) at a point whose nearest road sample is
## `road_gap` metres away (capped at QUERY_M by the caller's search radius).
## A ridge runs parallel to the coast road, so every stretch of the course
## faces a slope; the wave pattern turns it into separate peaks and saddles.
static func lift(x: float, z: float, road_gap: float) -> float:
	var away: float = smoothstep(ROAD_NEAR_M, ROAD_FAR_M, road_gap)
	if away <= 0.0:
		return 0.0
	var core: float = core_fade(x, z)
	if core <= 0.0:
		return 0.0
	var wave: float = pattern(x, z)
	var ridge: float = smoothstep(58.0, 122.0, road_gap) \
		* (1.0 - 0.6 * smoothstep(150.0, QUERY_M, road_gap))
	var saddle: float = 0.62 + 0.38 * sin((x * 0.9 + z * 0.43) * 0.027 + 0.9)
	var shape: float = clampf(
		0.5 * smoothstep(0.22, 0.86, wave) + 0.62 * ridge * saddle, 0.0, 1.0
	)
	return away * core * (FOOT_M + CREST_M * shape)


## Distance of a point from the island's outer shoreline in the normalised
## units of the ground generator (0 at the waterline, growing inland).
static func shore_margin(world, x: float, z: float) -> float:
	var angle: float = atan2(z, x)
	var radius: float = Vector2(x / world.world_extent.x, z / world.world_extent.y).length()
	var shore: float = 1.0 + sin(angle * 5.0 + 0.6) * 0.035 + sin(angle * 9.0) * 0.018
	return shore - radius


## Vertex tint of the island ground. Sand belongs to the real shoreline and
## the tidal inlet; inland hollows stay meadow. Slopes, crests and broad
## meadow patches vary the green so the land no longer reads as one colour.
static func ground_tint(world, p: Vector3, grass: Color) -> Color:
	var margin: float = shore_margin(world, p.x, p.z)
	var inlet: bool = p.x > 92.0 and absf(p.z) < 96.0
	if p.y < -0.3 and (margin < 0.085 or inlet):
		return Color("dccb9c").lerp(Color("c9b98a"), 0.5 + 0.5 * sin(p.x * 0.21 + p.z * 0.17))
	var patch: float = 0.5 + 0.5 * sin((p.x * 0.74 + p.z * 0.31) * 0.043 + 1.2) \
		* cos((p.x * 0.27 - p.z * 0.81) * 0.037 - 0.5)
	var tint: Color = grass.lerp(Color("9fb56c"), 0.42 * patch)
	tint = tint.lerp(Color("c9c183"), 0.30 * smoothstep(0.72, 0.97, patch))
	var height: float = smoothstep(6.0, 26.0, p.y)
	tint = tint.lerp(Color("7f9d62"), 0.34 * height)
	if p.y < -0.3:
		tint = tint.lerp(Color("8fa77a"), 0.5)
	return tint.lightened(sin(p.x * 0.07 + p.z * 0.09) * 0.04)
