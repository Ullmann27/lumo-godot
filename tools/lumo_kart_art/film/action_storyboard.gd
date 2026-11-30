extends RefCounted
## One authored cinematic contract. Distances follow the released road and the
## actual KartVehicle animation/feedback interfaces. This is staged filmmaking,
## not evidence that an automated driver passed a gameplay or clearance gate.

const FPS := 24
const SECTION_SECONDS := 6.0
const SECTION_FRAMES := 144
const CAST := [
	{"driver": "fox", "style": "comet", "paint": "357cba"},
	{"driver": "rabbit", "style": "gecko_velo", "paint": "a9dd37"},
	{"driver": "lion", "style": "boru_rally", "paint": "cc7d3f"},
]
const SECTIONS := [
	{"track": "windwerk_3000", "start_m": 1270.0, "label": "Windwerk: Beschleunigung und Überholen"},
	{"track": "apex_lagune", "start_m": 80.0, "label": "Apex-Lagune r3: Haarnadel und Drift"},
	{"track": "tiefenrausch", "start_m": 900.0, "label": "Tiefenrausch: Rennfeld im Bergwerk"},
]


static func hero_speed(t: float) -> float:
	if t < 1.8:
		return lerpf(12.0, 30.0, t / 1.8)
	if t < 3.1:
		return lerpf(30.0, 19.0, (t - 1.8) / 1.3)
	return lerpf(19.0, 42.0, clampf((t - 3.1) / 2.9, 0.0, 1.0))


static func hero_distance(t: float) -> float:
	var first := minf(t, 1.8)
	var distance := 12.0 * first + 5.0 * first * first
	if t > 1.8:
		var second := minf(t - 1.8, 1.3)
		distance += 30.0 * second - (11.0 / 2.6) * second * second
	if t > 3.1:
		var third := minf(t - 3.1, 2.9)
		distance += 19.0 * third + (23.0 / 5.8) * third * third
	return distance


static func vehicle_sample(t: float, index: int) -> Dictionary:
	var u := clampf(t / SECTION_SECONDS, 0.0, 1.0)
	var drift_envelope := smoothstep(1.7, 2.2, t) * (1.0 - smoothstep(3.0, 3.5, t))
	var passing := smoothstep(0.6, 5.2, t)
	var pass_speed := 0.0
	if t > 0.6 and t < 5.2:
		var v := (t - 0.6) / 4.6
		pass_speed = 14.0 * 6.0 * v * (1.0 - v) / 4.6
	var offset := 0.0
	var lane := sin(u * PI) * 0.55
	var speed := hero_speed(t)
	if index == 1:
		offset = lerpf(-8.0, 6.0, passing)
		lane = -2.9
		speed += pass_speed
	elif index == 2:
		offset = lerpf(5.0, -6.0, passing)
		lane = 2.9
		speed -= pass_speed * 11.0 / 14.0
	var drift := drift_envelope * (1.0 if index == 0 else 0.55)
	return {"distance": hero_distance(t) + offset, "lane": lane,
		"speed": speed, "steer": drift * 0.86, "yaw": drift * 0.28,
		"drift": drift > 0.08, "brake": 0.36 if t >= 1.8 and t < 2.8 else 0.0,
		"boost": t >= 3.5 and t < 5.2, "throttle": not (t >= 1.8 and t < 2.8)}


static func camera_sample(t: float) -> Dictionary:
	if t < 1.5:
		var u := t / 1.5
		return {"eye": Vector3(2.5 + u * 1.5, 1.15 + u * 0.55, -4.8 - u),
			"aim": Vector3(0.0, 1.0, 0.0), "fov": 42.0, "shot": "hero_launch"}
	if t < 3.7:
		var u := (t - 1.5) / 2.2
		return {"eye": Vector3(-4.8 + u, 1.5 + u * 0.4, 7.2),
			"aim": Vector3(0.0, 0.8, -3.4), "fov": 52.0, "shot": "drift_and_pass"}
	var u := (t - 3.7) / 2.3
	return {"eye": Vector3(5.1 - u * 2.0, 3.0 - u * 1.0, -10.0),
		"aim": Vector3(0.0, 1.0, 1.0), "fov": 49.0, "shot": "overtake_exit"}
