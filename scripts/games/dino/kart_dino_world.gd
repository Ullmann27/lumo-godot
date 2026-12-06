extends RefCounted

const COURSE = preload("res://scripts/games/dino/kart_dino_course.gd")
const FLORA = preload("res://scripts/games/visual/kart_scenery.gd")
const FERN := Color("78a751")
const BASALT := Color("4c5049")
const SHALE := Color("383d43")
const AMBER := Color("ffcd73")
const QUARTZ := Color("7bddcd")
const BONE := Color("d9c897")


static func build(w, geometry_only: bool) -> void:
	var strip_samples: Dictionary = {}
	var deck := SurfaceTool.new()
	deck.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count := ceili(float(w.length) / 2.0)
	for i in range(count):
		var a: float = w.length * i / count
		var b: float = w.length * (i + 1) / count
		var wa := COURSE.half_width(a)
		var wb := COURSE.half_width(b)
		var bridge := absf((a + b) * 0.5 - COURSE.BRIDGE) < COURSE.SPAN * 0.5
		var road_color := Color("896749") if bridge else Color("8a785f")
		if bridge and i % 2 == 0:
			road_color = Color("ac875b")
		_strip(deck, w, strip_samples, a, b, Vector2(-wa, 0), Vector2(wa, 0),
			Vector2(-wb, 0), Vector2(wb, 0), road_color)
		for side: float in [-1.0, 1.0]:
			var paint := AMBER if side < 0 or a < COURSE.ENTRY or a > COURSE.JOIN else QUARTZ
			_strip(deck, w, strip_samples, a, b, Vector2(side * (wa - 0.34), 0.035), Vector2(side * wa, 0.035),
				Vector2(side * (wb - 0.34), 0.035), Vector2(side * wb, 0.035), paint)
			_strip(deck, w, strip_samples, a, b, Vector2(side * wa, -0.5), Vector2(side * wa, 0.60),
				Vector2(side * wb, -0.5), Vector2(side * wb, 0.60), Color("75563d"))
		if i % 9 < 3 and not bridge:
			var ca := COURSE.racing_lane(a, false)
			var cb := COURSE.racing_lane(b, false)
			_strip(deck, w, strip_samples, a, b, Vector2(ca - 0.10, 0.045), Vector2(ca + 0.10, 0.045),
				Vector2(cb - 0.10, 0.045), Vector2(cb + 0.10, 0.045), Color("e6c992"))
	w.road = _mesh(w, deck, "Expeditionspiste")
	_tunnel(w)
	w._suspension_bridge(COURSE.BRIDGE, COURSE.SPAN,
		{"tower": Color("754b32"), "cap": AMBER, "crossbeam": Color("996743"),
		"cable": Color("5b4730"), "hanger": Color("a69763")}, true)
	w._arch(0.0, "DINO-SCHLUCHT", AMBER)
	_board(w, 68.0, -12.0, "TALWEG  ↑\nFOSSILIENTUNNEL  ↗", AMBER)
	_board(w, 108.0, 21.6, "ENG  •  RECHTSKURVE", QUARTZ)
	_board(w, 315.0, -21.6, "SCHLUCHTBRÜCKE  ↑", AMBER)
	for bank: Dictionary in w.THRILLS.of(w):
		_board(w, float(bank.start) - 25.0, 9.0, str(bank.name).to_upper(), AMBER)
	for n in range(1, 8):
		var d: float = w.length * n / 8.0
		for side: float in [-1.0, 1.0]:
			var p: Vector3 = w.position_at(d, side * (COURSE.half_width(d) + 0.6))
			w._beam(p, p + Vector3.UP * 3.2, 0.19, Color("69583b"))
			w._prop("box", p + Vector3.UP * 2.8, Vector3(0.9, 0.7, 0.1), AMBER, w.frame(d))
	if not geometry_only:
		w._lighting()
		_valley(w)
		_herd(w)
		_plants(w)
	w._flush_instances()


static func _xyz(w, d: float, p: Vector2) -> Vector3:
	var frame: Basis = w.frame(d)
	return w.curve.sample_baked(fposmod(d, w.length), true) + frame.x * p.x + frame.y * p.y


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, tint: Color) -> void:
	var normal := (c - a).cross(b - a).normalized()
	for point: Vector3 in [a, b, c, a, c, d]:
		st.set_color(tint)
		st.set_normal(normal)
		st.add_vertex(point)


# Strips reuse the exact same centreline samples for deck, paint and verge.
# Do not round distances: the cache never changes the authored road geometry.
static func _strip_sample(w, samples: Dictionary, distance: float) -> Transform3D:
	if not samples.has(distance):
		samples[distance] = Transform3D(w.frame(distance),
			w.curve.sample_baked(fposmod(distance, w.length), true))
	return samples[distance]


static func _strip_xyz(sample: Transform3D, p: Vector2) -> Vector3:
	return sample.origin + sample.basis.x * p.x + sample.basis.y * p.y


static func _strip(st: SurfaceTool, w, samples: Dictionary, a: float, b: float,
		al: Vector2, ar: Vector2, bl: Vector2, br: Vector2, tint: Color) -> void:
	var start := _strip_sample(w, samples, a)
	var end := _strip_sample(w, samples, b)
	_quad(st, _strip_xyz(start, al), _strip_xyz(end, bl), _strip_xyz(end, br),
		_strip_xyz(start, ar), tint)


static func _mesh(w, st: SurfaceTool, label: String) -> MeshInstance3D:
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	st.index()
	var node := MeshInstance3D.new()
	node.name = label
	node.mesh = st.commit()
	node.material_override = material
	w.add_child(node)
	return node


static func _tunnel(w) -> void:
	var strip_samples: Dictionary = {}
	var shell := SurfaceTool.new()
	shell.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(int(COURSE.ENTRY), int(COURSE.JOIN)):
		var a := float(i)
		var b := a + 1.0
		var ha := COURSE.ridge_half(a)
		var hb := COURSE.ridge_half(b)
		var roofed := COURSE.covered(a + 0.5)
		var cap := COURSE.ROOF if roofed else COURSE.SPLITTER_HEIGHT
		for side: float in [-1.0, 1.0]:
			var x := COURSE.RIDGE + side * ha
			var y := COURSE.RIDGE + side * hb
			_strip(shell, w, strip_samples, a, b, Vector2(x, 0), Vector2(x, cap), Vector2(y, 0), Vector2(y, cap),
				BASALT if side < 0 else SHALE)
		_strip(shell, w, strip_samples, a, b, Vector2(COURSE.RIDGE - ha, cap), Vector2(COURSE.RIDGE + ha, cap),
			Vector2(COURSE.RIDGE - hb, cap), Vector2(COURSE.RIDGE + hb, cap), Color("758258"))
		if not roofed:
			continue
		var left := COURSE.RIDGE + ha
		var right := COURSE.half_width(a)
		_strip(shell, w, strip_samples, a, b, Vector2(right, cap), Vector2(right, 0),
			Vector2(right, cap), Vector2(right, 0), SHALE)
		_strip(shell, w, strip_samples, a, b, Vector2(left, cap), Vector2(right, cap),
			Vector2(left, cap), Vector2(right, cap), SHALE)
		_strip(shell, w, strip_samples, a, b, Vector2(COURSE.RIDGE - ha, cap), Vector2(left + 2.2, cap + 2.7),
			Vector2(COURSE.RIDGE - hb, cap), Vector2(left + 2.2, cap + 2.7), Color("78755e"))
		_strip(shell, w, strip_samples, a, b, Vector2(left + 2.2, cap + 2.7), Vector2(right + 1.8, cap),
			Vector2(left + 2.2, cap + 2.7), Vector2(right + 1.8, cap), Color("657951"))
		if i % 9 == 0:
			for x: float in [left + 0.13, right - 0.13]:
				w._prop("crystal", _xyz(w, a, Vector2(x, 1.0)), Vector3(0.28, 1.05, 0.38),
					QUARTZ, w.frame(a), true)
				w._prop("box", _xyz(w, a, Vector2(x, 0.3)), Vector3(0.15, 0.12, 2.0), BONE, w.frame(a), true)
		if i % 19 == 0:
			_fossil(w, a, left)
		if i % 6 == 0:
			w._prop("rock", _xyz(w, a, Vector2(COURSE.RIDGE, 4.7)), Vector3(3.1, 4.6, 4.0),
				Color("786f56"), w.frame(a))
			w._prop("rock", _xyz(w, a, Vector2(right + 3.8, 2.5)), Vector3(3.7, 7.4, 5.2),
				Color("6f7558"), w.frame(a))
			w._prop("rock", _xyz(w, a, Vector2(14.1, 7.8)), Vector3(5.5, 2.8, 5.0),
				Color("67744d"), w.frame(a))
	_mesh(w, shell, "Fossilienfels")
	for d: float in [COURSE.PORTAL, COURSE.EXIT]:
		var b: Basis = w.frame(d)
		for x: float in [10.25, 18.25]:
			w._prop("box", _xyz(w, d, Vector2(x, COURSE.ROOF * 0.5)), Vector3(0.5, COURSE.ROOF, 1.1), BASALT, b)
		w._prop("box", _xyz(w, d, Vector2(COURSE.TUNNEL_LANE, COURSE.ROOF + 0.55)),
			Vector3(8.7, 1.1, 1.4), BASALT, b)
		w._sign(_xyz(w, d - 0.82, Vector2(COURSE.TUNNEL_LANE, COURSE.ROOF + 0.55)),
			b, "FOSSILIENTUNNEL", 0.025, Vector2(7.7, 0.8))


static func _fossil(w, d: float, wall: float) -> void:
	var x := wall + 0.13
	for i in range(6):
		var t := float(i) / 5.0
		var z := d + t * 5.5
		var h := 3.4 + sin(t * PI) * 0.6
		var reach := 0.48 + sin(t * PI) * 0.82
		var spine: Vector3 = _xyz(w, z, Vector2(x, h))
		var elbow: Vector3 = _xyz(w, z - 0.32, Vector2(x, h - reach * 0.55))
		w._prop("ball", spine, Vector3(0.16, 0.20, 0.60), BONE, w.frame(z))
		w._beam(spine, elbow, 0.15, BONE)
		w._beam(elbow, _xyz(w, z + 0.18, Vector2(x, h - reach)), 0.13, BONE)


static func _board(w, d: float, lane: float, text: String, trim: Color) -> void:
	var b: Basis = w.frame(d)
	var p: Vector3 = w.position_at(d, lane)
	w._beam(p, p + b.y * 4.0, 0.22, BASALT)
	w._prop("box", p + b.y * 3.7, Vector3(6.6, 2.0, 0.18), Color("243a31"), b)
	w._prop("box", p + b.y * 4.72, Vector3(6.6, 0.12, 0.21), trim, b)
	w._sign(p + b.y * 3.7 + b.z * 0.13, b, text, 0.03, Vector2(6.2, 1.7))


static func _ground(x: float, z: float) -> float:
	var cut := (1.0 - smoothstep(13.0, 32.0, absf(z))) * smoothstep(50.0, 88.0, x)
	return 6.3 + sin(x * 0.021) * cos(z * 0.032) * 0.85 - cut * 28.0


## Query the same 8 m triangle plane rendered by _valley, not the analytic
## surface between vertices. Off-mesh points have no support.
static func detail_surface_height(at: Vector3) -> float:
	if at.x < -144.0 or at.x > 312.0 or at.z < -256.0 or at.z > 336.0:
		return NAN
	var x := minf(floorf(at.x / 8.0) * 8.0, 304.0)
	var z := minf(floorf(at.z / 8.0) * 8.0, 328.0)
	var u := (at.x - x) / 8.0
	var v := (at.z - z) / 8.0
	var a := _ground(x, z)
	var c := _ground(x + 8.0, z + 8.0)
	if u >= v:
		var b := _ground(x + 8.0, z)
		return a + (b - a) * u + (c - b) * v
	var d := _ground(x, z + 8.0)
	return a + (d - a) * v + (c - d) * u


static func _valley(w) -> void:
	var ground := SurfaceTool.new()
	ground.begin(Mesh.PRIMITIVE_TRIANGLES)
	for x in range(-144, 312, 8):
		for z in range(-256, 336, 8):
			var a := Vector3(x, _ground(x, z), z)
			var b := Vector3(x + 8, _ground(x + 8, z), z)
			var c := Vector3(x + 8, _ground(x + 8, z + 8), z + 8)
			var d := Vector3(x, _ground(x, z + 8), z + 8)
			var color := FERN.darkened(0.18 + 0.10 * sin(x * 0.043 + z * 0.065))
			if minf(a.y, d.y) < 3.5:
				color = Color("a67c56").lerp(Color("796354"), 0.5 + 0.3 * sin(a.y))
			_quad(ground, a, b, c, d, color)
	_mesh(w, ground, "TalbodenUndSchlucht")
	w._prop("box", Vector3(189, -14.5, 0), Vector3(250, 0.45, 37), Color("389b9a"))
	for i in range(17):
		var phi := TAU * i / 17
		var p := Vector3(57 + sin(phi) * 229, -7, 46 + cos(phi) * 275)
		w._prop("mountain", p, Vector3(53, 44 + 19 * sin(2.4 * i), 58), Color("527f68"))


static func _herd(w) -> void:
	for mark: Vector3 in [Vector3(-15, 0, 26), Vector3(24, 0, 7), Vector3(91, 0, 52),
			Vector3(145, 0, -25), Vector3(64, 0, 182)]:
		var root := Transform3D(Basis(Vector3.UP, -1.05 if mark.x < 0 else 0.98),
			Vector3(mark.x, _ground(mark.x, mark.z), mark.z))
		var skin := Color("518c73") if mark.x < 60 else Color("b58050")
		var long_neck := mark.x < 0 or mark.x == 91 or mark.x == 64
		var scale_factor := 1.35 if long_neck else 0.92
		root.basis = root.basis.scaled(Vector3.ONE * scale_factor)
		_animal(w, root, skin, long_neck)


static func _animal(w, base: Transform3D, skin: Color, long_neck: bool) -> void:
	var pose := base.basis.orthonormalized()
	var size := base.basis.get_scale().x
	w._prop("ball", base * Vector3(0, 3.6, 0), Vector3(2.2, 1.75, 4.3) * size, skin, pose)
	for x: float in [-1.25, 1.25]:
		for z: float in [-2.0, 2.0]:
			w._prop("ball", base * Vector3(x, 1.75, z), Vector3(0.66, 1.85, 0.77) * size, skin, pose)
	var head := Vector3(0, 10.0, -5.7) if long_neck else Vector3(0, 3.4, -4.7)
	var neck := Vector3(0, 4.0, -2.6)
	var tip := Vector3(0, 3.6, 9.0)
	var joint := Vector3(0, 7.0, -4.8) if long_neck else neck.lerp(head, 0.5)
	_limb(w, base * neck, base * joint, size * 1.12, skin)
	_limb(w, base * joint, base * head, size * 0.70, skin)
	_limb(w, base * Vector3(0, 3.8, 2.8), base * tip, size * 0.8, skin)
	_limb(w, base * tip, base * Vector3(1.0, 3.05, 12.0), size * 0.32, skin)
	w._prop("ball", base * head, Vector3(0.93, 0.79, 1.4) * size, skin.lightened(0.14), pose)
	w._prop("ball", base * (head + Vector3(0, -0.29, -0.7)), Vector3(0.83, 0.36, 0.95) * size, BONE, pose)
	for side: float in [-1, 1]:
		w._prop("ball", base * (head + Vector3(0.78 * side, 0.30, -0.30)),
			Vector3(0.18, 0.24, 0.26) * size, BONE, pose)
		w._prop("ball", base * (head + Vector3(0.83 * side, 0.29, -0.34)),
			Vector3(0.14, 0.18, 0.21) * size, Color("192d2a"), pose)
		for i in range(5):
			var z := (i - 2) * 0.95
			var x := 1.87 * sqrt(1.0 - pow(z / 4.3, 2.0))
			w._prop("ball", base * Vector3(x * side, 4.45, z),
				Vector3(0.21, 0.39, 0.30) * size, skin.darkened(0.32), pose)
	if not long_neck:
		for i in range(8):
			var f := float(i) / 7.0
			w._prop("roof", base * Vector3(0, 4.7 + sin(f * PI) * 0.45, lerpf(-3, 5, f)),
				Vector3(0.5, 1.65 + sin(f * PI), 1.05) * size, Color("ca7345"), pose)


static func _limb(w, a: Vector3, b: Vector3, radius: float, skin: Color) -> void:
	w._prop("ball", (a + b) * 0.5, Vector3(radius, radius, a.distance_to(b) * 0.55),
		skin, Basis.looking_at(b - a, Vector3.UP))


static func _plants(w) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(w.definition.seed)
	for i in range(165):
		var d: float = i * w.length / 165.0
		var side := 1.0 if i % 2 == 0 else -1.0
		var at: Vector3 = w.position_at(d, side * (COURSE.half_width(d) + rng.randf_range(6.0, 32.0)))
		at.y = _ground(at.x, at.z)
		if at.y < 3.5 or w._near_road(at, 11.5):
			continue
		w.plant_scenery("dschungelbaum" if i % 3 != 0 else "palme", at, rng.randf_range(0.72, 1.22),
			rng.randf_range(-PI, PI), Color("839982"), rng.randf())
		var near: Vector3 = w.position_at(d, side * (COURSE.half_width(d) + rng.randf_range(2.5, 5.8)))
		near.y = _ground(near.x, near.z)
		if near.y >= 3.5:
			w.plant_scenery("busch" if i % 4 == 0 else "farnflur", near, rng.randf_range(1.0, 1.7),
				rng.randf_range(-PI, PI), Color("78936e"), rng.randf())
	var root := Node3D.new()
	root.name = "Urwald"
	w.add_child(root)
	var budget: Dictionary = FLORA.BUDGETS[FLORA.quality_name(w)]
	var mat := FLORA.foliage_material(w, {"wind": 0.4, "fill": 0.20}, budget)
	FLORA._instance_plants(w, root, mat, budget, {"species": {}})
