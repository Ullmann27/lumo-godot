extends RefCounted
## Teaching model, not a general-relativistic trajectory solver.
## Fixed-step velocity Verlet in an inverse-square field, absorbing boundary.
const MU := 3.0
const HORIZON := 0.63
const DT := 0.025
const MAX_STEPS := 1360
const PRESETS := {
	"orbit": [Vector2(3.0, 0), Vector2(0, 1)],
	"flyby": [Vector2(-6, 2.4), Vector2(1.65, 0)],
	"capture": [Vector2(-6, 0.3), Vector2(1.65, 0)]
}

static func _acc(p: Vector2) -> Vector2:
	var r := maxf(p.length(), HORIZON)
	return -p * (MU / (r * r * r))

static func simulate(preset: String) -> Dictionary:
	if not PRESETS.has(preset):
		return {}
	var position: Vector2 = PRESETS[preset][0]
	var velocity: Vector2 = PRESETS[preset][1]
	var points := PackedVector2Array([position])
	var closest := position.length()
	var kind := "bounded"
	for i in range(MAX_STEPS):
		var next := position + velocity * DT + _acc(position) * (0.5 * DT * DT)
		var hit := Geometry2D.segment_intersects_circle(position, next, Vector2.ZERO, HORIZON)
		if hit >= 0.0:
			points.append(position.lerp(next, hit))
			closest = HORIZON
			kind = "capture"
			break
		velocity += (_acc(position) + _acc(next)) * (0.5 * DT)
		position = next
		points.append(position)
		closest = minf(closest, position.length())
		if position.length() > 7.0 and position.dot(velocity) > 0.0:
			kind = "escape"
			break
	return {"points": points, "outcome": kind, "closest": closest}
