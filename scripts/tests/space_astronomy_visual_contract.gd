extends SceneTree

const APPEARANCE = preload("res://scripts/learning/weltraum/astronomy_appearance.gd")
var failures := 0

func _initialize() -> void:
	var env: Environment = APPEARANCE.environment()
	_expect(env.background_mode == Environment.BG_SKY, "Hintergrund folgt der Kamerarichtung")
	_expect(is_zero_approx(env.ambient_light_energy), "Sterne beleuchten die Planeten nicht")
	var sky_material := env.sky.sky_material as ShaderMaterial
	_expect(sky_material != null, "Sternhimmel trennt dunklen Himmel und punktförmige Sterne")
	if sky_material != null:
		_expect(sky_material.get_shader_parameter("star_survey") == APPEARANCE.STAR_MAP, "Originaler Sternsurvey unverändert")
		_expect(sky_material.get_shader_parameter("diffuse_gain") <= 0.21, "Milchstraße bleibt sichtbar, aber der schwarze Himmel dominiert")
	for i in 8:
		var globe: SphereMesh = APPEARANCE.planet(i, 2.0, Vector3.LEFT)
		var material := globe.material as ShaderMaterial
		_expect(globe.radius == 2.0 and material != null, "Planetenradius und 3D-Oberfläche bleiben erhalten: %s" % i)
		_expect(material.get_shader_parameter("sun_direction") == Vector3.LEFT, "Tagseite zeigt zur Sonne: %s" % i)
		if i in [3, 4]:
			_expect(material.get_shader_parameter("measured_map"), "Vermessene Mars-/Jupiter-Textur bleibt aktiv: %s" % i)
	var surface: ShaderMaterial = APPEARANCE.planet(0, 1.0, Vector3.LEFT).material
	_expect(surface.shader.code.contains("crater_depth"), "Merkur zeigt Kraterränder und Senken")
	_expect(surface.shader.code.contains("cloud_bands"), "Gasriesen haben mehrskalige Wolkenbänder")
	var rings: MeshInstance3D = APPEARANCE.saturn_rings(2.0, Vector3.LEFT)
	_expect(rings.mesh.material.shader.code.contains("footprint"), "Feine Saturnringe werden bei Entfernung ausgefiltert")
	rings.free()
	print("[SpaceAppearance] failures=", failures)
	quit(failures)

func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		printerr("[SpaceAppearance] FAIL ", label)
