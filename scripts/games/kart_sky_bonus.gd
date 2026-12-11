extends RefCounted
## Practice-only discovery on the existing lifted fork. The normal route
## stays available. Never skip a checkpoint or alter competitive times.
const FRACTION := 0.80

static func qualifies(track: String, mode: String, length: float, distance: float,
		lane: float, speed: float, airborne: bool) -> bool:
	return track == "bergwelt" and mode == "training" and length > 0.0 and distance >= 0.0 \
		and speed > 0.0 and not airborne and absf(lane + 2.8) <= 0.85 \
		and absf(fposmod(distance, length) - FRACTION * length) <= 2.5
