extends RefCounted
## Individual roadside art pass for the nineteen catalogue worlds with authored roadside art.
## Runs once immediately before World flushes its instance batches. It never
## changes physics, hidden event timing, saved IDs, hazards or a route's identity.
const META: StringName = &"catalog_quality_pass"
const REVISION: String = "20261129-art1"
const PROFILES: Dictionary = {
	"sonnenhafen": {"theme": "harbor", "name": "Regatta-Terrassen", "sites": [0.12, 0.36, 0.79], "color": Color("f1d9a8"), "accent": Color("3edce6")},
	"zauberwald": {"theme": "root", "name": "Wurzellichtungen", "sites": [0.19, 0.48, 0.76], "color": Color("70583d"), "accent": Color("a6edaf")},
	"bergwelt": {"theme": "sky", "name": "Sternenobservatorien", "sites": [0.18, 0.43, 0.82], "color": Color("9094c0"), "accent": Color("c3f4ff")},
	"holo_city": {"theme": "city", "name": "Skyline-Atrien", "sites": [0.16, 0.55, 0.83], "color": Color("243e60"), "accent": Color("ef8ad9")},
	"crystal_canyon": {"theme": "geode", "name": "Amethyst-Geoden", "sites": [0.16, 0.45, 0.78], "color": Color("615c8c"), "accent": Color("aeeaf2")},
	"jungle_temple": {"theme": "temple", "name": "Tempelterrassen", "sites": [0.20, 0.56, 0.80], "color": Color("a6a778"), "accent": Color("e8d29d")},
	"candy_cloud": {"theme": "candy", "name": "Zucker-Karussells", "sites": [0.19, 0.51, 0.81], "color": Color("f7bfd9"), "accent": Color("9de3f2")},
	"volcano_night": {"theme": "basalt", "name": "Glut-Schlote", "sites": [0.18, 0.45, 0.76], "color": Color("4c4350"), "accent": Color("ff9e56")},
	"winter_sprint": {"theme": "alpine", "name": "Gletscherhütten", "sites": [0.18, 0.46, 0.81], "color": Color("b1c9d6"), "accent": Color("9bdcfa")},
	"galaxy_ringway": {"theme": "orbit", "name": "Orbit-Relais", "sites": [0.16, 0.48, 0.82], "color": Color("46426e"), "accent": Color("b1e9ff")},
	"desert_drift": {"theme": "oasis", "name": "Oasen-Windgärten", "sites": [0.17, 0.44, 0.79], "color": Color("d4b080"), "accent": Color("8adcc5")},
	"learning_lab": {"theme": "lab", "name": "Roboter-Werkinseln", "sites": [0.17, 0.52, 0.82], "color": Color("b5c7d8"), "accent": Color("62e9bc")},
	"jungle_emerald_3600": {"theme": "canopy", "name": "Kronen-Forschercamps", "sites": [0.19, 0.46, 0.78], "color": Color("6c7650"), "accent": Color("a5d86b")},
	"riesengarten_2400": {"theme": "garden", "name": "Garten-Werkzeugstillleben", "sites": [0.10, 0.57, 0.83], "color": Color("b17b58"), "accent": Color("ffe47a")},
	"windwerk_3000": {"theme": "signal", "name": "Windbahn-Stellwerke", "sites": [0.16, 0.45, 0.84], "color": Color("a6b8a0"), "accent": Color("6de2cf")},
	"vulkanexpress_3100": {"theme": "express", "name": "Express-Stützpunkte", "sites": [0.12, 0.41, 0.78], "color": Color("66545a"), "accent": Color("ffa25d")},
	"wolkensturm_3300": {"theme": "storm", "name": "Wetter-Beobachter", "sites": [0.17, 0.39, 0.77], "color": Color("7b8ca9"), "accent": Color("8bf0ff")},
	"kristallflut_2800": {"theme": "tide", "name": "Gezeiten-Pavillons", "sites": [0.13, 0.46, 0.78], "color": Color("bdc9b2"), "accent": Color("7ee5da")},
	"sternwarte_2700": {"theme": "observatory", "name": "Teleskopstationen", "sites": [0.19, 0.48, 0.81], "color": Color("64748c"), "accent": Color("bdeaff")},
}


static func decorate(world) -> void:
	if world.has_meta(META) or not PROFILES.has(str(world.track_id)):
		return
	# Material-only instance flushes are valid before World builds its route.
	# Do not mark this pass complete: a later real build still needs its sites.
	if world.curve == null or world.curve.get_point_count() < 2 or float(world.length) <= 0.0:
		return
	var profile: Dictionary = PROFILES[str(world.track_id)]
	var report: Dictionary = {"revision": REVISION, "name": profile.name, "theme": profile.theme,
		"sites": [], "skipped": [], "physics_changed": false, "runtime_acceptance": "offen"}
	world.set_meta(META, report)
	if bool(world._only_geometry):
		report.geometry_only = true
		return
	var before: int = int(world.decoration_count)
	for index in range(profile.sites.size()):
		var d: float = float(profile.sites[index]) * float(world.length)
		var placed: bool = false
		for offset: float in [0.0, 18.0, -18.0, 36.0, -36.0]:
			var along: float = fposmod(d + offset, float(world.length))
			for side: float in [-1.0, 1.0]:
				var at: Vector3 = world.position_at(along, side * (float(world.road_width_at(along)) * 0.5 + 17.0))
				# Whole footprint, against all road decks. No novel hidden collision.
				if world._near_road(at, 10.5):
					continue
				var basis: Basis = world.frame(along)
				basis = Basis.looking_at(Vector3(-basis.z.x, 0, -basis.z.z).normalized(), Vector3.UP)
				_install(world, at, basis, profile, index)
				report.sites.append({"distance": along, "position": at, "side": side})
				placed = true
				break
			if placed:
				break
		if not placed:
			report.skipped.append(d)
	report.added_instances = int(world.decoration_count) - before
	world.set_meta(META, report)


static func material_for(world, kind: String, glow: bool, base: StandardMaterial3D) -> StandardMaterial3D:
	if not PROFILES.has(str(world.track_id)) or glow:
		return base
	var settings: Dictionary = {
		"rock": Vector2(0.89, 0.0), "mountain": Vector2(0.96, 0.0),
		"coastal_headland": Vector2(0.86, 0.0), "crystal": Vector2(0.23, 0.12),
		"glass_tower": Vector2(0.24, 0.26), "roof": Vector2(0.70, 0.0),
		"fir": Vector2(0.94, 0.0), "flower": Vector2(0.85, 0.0),
		"star": Vector2(0.30, 0.32), "torus": Vector2(0.33, 0.35),
	}
	if not settings.has(kind):
		return base
	var cache_key: String = "catalog_quality_material_" + str(world.track_id) + "_" + kind
	if world.materials.has(cache_key):
		return world.materials[cache_key]
	var material: StandardMaterial3D = base.duplicate()
	var values: Vector2 = settings[kind]
	material.roughness = values.x
	material.metallic = values.y
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	# Keep crystal facets crisp instead of overpowering the nearby road with glow.
	material.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
	world.materials[cache_key] = material
	return material


static func _put(world, kind: String, origin: Vector3, basis: Basis, local: Vector3,
		size: Vector3, color: Color, glow: bool = false) -> void:
	world._prop(kind, origin + basis * local, size, color, basis, glow)


static func _beam(world, origin: Vector3, basis: Basis, a: Vector3, b: Vector3, width: float, color: Color) -> void:
	world._beam(origin + basis * a, origin + basis * b, width, color)


static func _install(world, at: Vector3, basis: Basis, profile: Dictionary, index: int) -> void:
	var main: Color = profile.color
	var accent: Color = profile.accent
	var theme: String = str(profile.theme)
	match theme:
		"harbor":
			_put(world, "box", at, basis, Vector3(0, -0.5, 0), Vector3(14, 1, 12), main)
			for x in [-5.0, 5.0]:
				_put(world, "cylinder", at, basis, Vector3(x, 3.0, 0), Vector3(0.18, 6, 0.18), Color("ddd9c8"))
			_put(world, "roof", at, basis, Vector3(0, 6.5, 0), Vector3(14, 2, 10), accent)
			for i in range(4):
				_put(world, "box", at, basis, Vector3(-4.5 + i * 3.0, 1.2, 0), Vector3(2, 0.25, 2), Color("e8dbb9"))
		"root":
			for side in [-1.0, 1.0]:
				_beam(world, at, basis, Vector3(side * 5, -1, 0), Vector3(side * 3, 7, 0), 1.5, main)
				_beam(world, at, basis, Vector3(side * 3, 7, 0), Vector3(0, 10, 0), 1.1, main)
			_put(world, "ball", at, basis, Vector3(0, 10, 0), Vector3(7, 3, 6), Color("447b53"))
			for i in range(5):
				_put(world, "ball", at, basis, Vector3(-4.0 + i * 2.0, 1.0, 2.5), Vector3(0.7, 0.5, 0.7), accent, true)
		"sky":
			_put(world, "rock", at, basis, Vector3(0, -3, 0), Vector3(10, 7, 9), main)
			_put(world, "cylinder", at, basis, Vector3(0, 0.5, 0), Vector3(6, 1.0, 6), Color("ccd9d8"))
			_put(world, "cylinder", at, basis, Vector3(0, 4, 0), Vector3(0.35, 7, 0.35), main)
			_put(world, "star", at, basis, Vector3(0, 8.0, 0), Vector3(4, 4, 1), accent, true)
		"city":
			for side in [-1.0, 1.0]:
				_put(world, "glass_tower", at, basis, Vector3(side * 5, 8, 0), Vector3(5, 16, 7), main)
				_put(world, "box", at, basis, Vector3(side * 5, 8, 3.7), Vector3(0.2, 14, 0.1), accent, true)
			_put(world, "box", at, basis, Vector3(0, 14, 0), Vector3(14, 1.8, 6), main.lightened(0.1))
		"geode":
			_put(world, "rock", at, basis, Vector3(0, 1, 0), Vector3(10, 5, 8), main)
			for i in range(7):
				var angle: float = float(i) * TAU / 7.0
				_put(world, "crystal", at, basis, Vector3(cos(angle) * 4.0, 3.0 + i % 2, sin(angle) * 3.0),
					Vector3(1.1, 4.0 + i % 3, 1.1), accent.lerp(Color("c294df"), float(i) / 9.0))
		"temple":
			for level in range(3):
				_put(world, "box", at, basis, Vector3(0, level * 1.0, 0), Vector3(14.0 - level * 2, 1, 11.0 - level * 2), main)
			for x in [-4.0, 4.0]:
				_put(world, "box", at, basis, Vector3(x, 6, 0), Vector3(1.8, 7, 2), main.darkened(0.12))
				_put(world, "box", at, basis, Vector3(x, 6, 1.1), Vector3(0.5, 4, 0.1), accent)
			_put(world, "box", at, basis, Vector3(0, 9.7, 0), Vector3(12, 1.5, 3), main)
		"candy":
			_put(world, "cylinder", at, basis, Vector3(0, 1, 0), Vector3(7, 2, 7), main)
			for i in range(6):
				var a: float = i * TAU / 6.0
				_put(world, "cylinder", at, basis, Vector3(cos(a) * 4, 4, sin(a) * 4), Vector3(0.28, 6, 0.28), WHITE_COLOR())
				_put(world, "ball", at, basis, Vector3(cos(a) * 4, 4.3, sin(a) * 4), Vector3(1.5, 1.5, 1.5), accent)
			_put(world, "cone", at, basis, Vector3(0, 8, 0), Vector3(8, 4, 8), main.lightened(0.1))
		"basalt":
			for i in range(7):
				_put(world, "cylinder", at, basis, Vector3((i % 3 - 1) * 3.0, 1.5 + i * 0.6, (i / 3) * 2.5),
					Vector3(1.6, 5 + i, 1.6), main)
				_put(world, "ball", at, basis, Vector3((i % 3 - 1) * 3.0, 4.2 + i * 1.1, (i / 3) * 2.5),
					Vector3(0.9, 0.25, 0.9), accent, true)
		"alpine":
			_hut(world, at, basis, Color("766459"), accent)
			_put(world, "roof", at, basis, Vector3(0, 7.2, 0), Vector3(11, 2.5, 9), Color("edf3f3"))
			for x in [-6.0, 6.0]:
				_put(world, "crystal", at, basis, Vector3(x, 2, 2), Vector3(1.8, 5, 1.7), main)
		"orbit":
			_put(world, "cylinder", at, basis, Vector3(0, 3, 0), Vector3(3.3, 6, 3.3), main)
			_put(world, "torus", at, basis, Vector3(0, 6, 0), Vector3(17, 3, 17), accent, true)
			_put(world, "ball", at, basis, Vector3(0, 7, 0), Vector3(3.5, 3.5, 3.5), Color("c7b9ed"))
		"oasis":
			_put(world, "cylinder", at, basis, Vector3(0, 0.1, 0), Vector3(7, 0.4, 6), Color("48a5a0"))
			for side in [-1.0, 1.0]:
				_put(world, "box", at, basis, Vector3(side * 5, 4, 0), Vector3(2, 8, 2), main)
				_put(world, "cone", at, basis, Vector3(side * 5, 9, 0), Vector3(2.2, 2, 2.2), main.lightened(0.1))
			_put(world, "roof", at, basis, Vector3(0, 7.5, -3), Vector3(13, 1.0, 6), accent)
		"lab":
			_put(world, "box", at, basis, Vector3(0, 1, 0), Vector3(12, 2, 9), main)
			for i in range(3):
				var x: float = -3.5 + i * 3.5
				_put(world, "box", at, basis, Vector3(x, 3, 0), Vector3(2, 3, 2), main.darkened(0.2))
				_put(world, "ball", at, basis, Vector3(x, 5, 0), Vector3(1.3, 1.0, 1.0), main)
				_put(world, "box", at, basis, Vector3(x, 5, 1.1), Vector3(1.2, 0.3, 0.1), accent, true)
		"canopy":
			for side in [-1.0, 1.0]:
				_put(world, "cylinder", at, basis, Vector3(side * 5, 9, 0), Vector3(1.0, 18, 1.0), main)
				_put(world, "ball", at, basis, Vector3(side * 5, 17, 0), Vector3(6, 4, 6), Color("397544"))
			_put(world, "box", at, basis, Vector3(0, 8, 0), Vector3(13, 0.6, 8), Color("8c744b"))
			_put(world, "roof", at, basis, Vector3(0, 12.5, 0), Vector3(12, 2, 9), accent)
		"garden":
			_put(world, "cylinder", at, basis, Vector3(0, 2, 0), Vector3(4, 4, 4), main)
			_put(world, "ball", at, basis, Vector3(0, 5, 0), Vector3(5, 2, 5), Color("5f9a5b"))
			for i in range(5):
				var a: float = float(i) * TAU / 5.0
				_put(world, "flower", at, basis, Vector3(cos(a) * 2.5, 7, sin(a) * 2.5), Vector3(3, 3, 3), accent)
			_beam(world, at, basis, Vector3(-7, 0, -3), Vector3(-3, 10, -3), 0.55, Color("b38c61"))
		"signal":
			_hut(world, at, basis, main, accent)
			_put(world, "cylinder", at, basis, Vector3(6, 6, 0), Vector3(0.25, 12, 0.25), Color("445c65"))
			for i in range(3):
				_put(world, "box", at, basis, Vector3(6, 5 + i * 2.0, 0), Vector3(2.3, 0.8, 0.3), accent)
		"express":
			_hut(world, at, basis, main, accent)
			for i in range(4):
				_put(world, "box", at, basis, Vector3(-5 + i * 3, -0.5, 4), Vector3(2.5, 0.3, 5), Color("92745a"))
			_put(world, "box", at, basis, Vector3(0, 0.2, 4), Vector3(16, 0.2, 0.2), Color("989ca4"))
		"storm":
			_put(world, "box", at, basis, Vector3(0, 1, 0), Vector3(11, 2, 10), main)
			_put(world, "cylinder", at, basis, Vector3(0, 7, 0), Vector3(0.3, 12, 0.3), Color("c0ccd6"))
			_put(world, "ball", at, basis, Vector3(0, 13, 0), Vector3(2.3, 2.3, 2.3), accent)
			for side in [-1.0, 1.0]:
				_beam(world, at, basis, Vector3(0, 10, 0), Vector3(side * 5, 10, 0), 0.18, Color("c0ccd6"))
				_put(world, "ball", at, basis, Vector3(side * 5, 10, 0), Vector3(1.0, 0.7, 1.0), accent)
		"observatory":
			_put(world, "cylinder", at, basis, Vector3(0, 0.8, 0), Vector3(12, 1.6, 12), main.darkened(0.25))
			_put(world, "cylinder", at, basis, Vector3(0, 3.2, 0), Vector3(2.2, 4.8, 2.2), main)
			# Give the barrel and lens one transform, pivoting the assembly on
			# the pedestal instead of rotating its position around ground level.
			var pivot: Vector3 = at + basis * Vector3(0, 5.5, 0)
			var tube: Basis = basis * Basis(Vector3.RIGHT, -0.75)
			_put(world, "cylinder", pivot, tube, Vector3.ZERO, Vector3(2.2, 8, 2.2), main.lightened(0.32))
			_put(world, "cylinder", pivot, tube, Vector3(0, 4.04, 0), Vector3(2.1, 0.24, 2.1), accent)
			for side in [-1.0, 1.0]:
				_put(world, "box", at, basis, Vector3(side * 4.0, 1.2, 3.7), Vector3(1.3, 0.5, 1.1), accent)
		"tide":
			for i in range(4):
				var a: float = float(i) * TAU / 4.0
				_put(world, "cylinder", at, basis, Vector3(cos(a) * 4, 4, sin(a) * 4), Vector3(0.6, 8, 0.6), main)
			_put(world, "roof", at, basis, Vector3(0, 9, 0), Vector3(12, 3, 12), accent)
			_put(world, "crystal", at, basis, Vector3(0, 3, 0), Vector3(2.5, 6, 2.5), accent, true)
	# A different, small colour signature on the landscape helps orientation;
	# it never imitates the game's danger colours or spans the driving corridor.
	_put(world, "box", at, basis, Vector3(0, -1.0, 0), Vector3(14, 0.3, 12), main.darkened(0.15))
	world.set_meta("catalog_quality_theme_" + str(index), theme)


static func _hut(world, at: Vector3, basis: Basis, color: Color, accent: Color) -> void:
	_put(world, "box", at, basis, Vector3(0, 3.0, 0), Vector3(9, 6, 7), color)
	_put(world, "roof", at, basis, Vector3(0, 6.9, 0), Vector3(10, 2.6, 8), color.darkened(0.22))
	for x in [-2.5, 2.5]:
		_put(world, "box", at, basis, Vector3(x, 3.8, 3.6), Vector3(1.7, 1.9, 0.15), accent)


static func WHITE_COLOR() -> Color:
	return Color("f7f2e5")
