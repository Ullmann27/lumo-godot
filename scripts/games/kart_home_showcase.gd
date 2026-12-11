extends Node3D
## Lebendige Startbühne für das Lumo-Kart-Hauptmenü: hinter dem echten Kart steht eine
## gebogene LED-Wand mit dem Bild der gerade gewählten Strecke, davor Spiegelung auf dem
## Hallenboden, Scheinwerferkegel, Lichtfunken und ein laufender Energiering am Drehteller.
## Alles ist reine Kulisse: kein Körper, keine Kollision, keine Rennlogik. Kart, Fahrer und
## die bestehende Halle (kart_neon_arena.gd) bleiben unverändert.
const STAGE_ART_DIR := "res://assets/kart/track_stage/"
const WALL_SHADER := "res://assets/shaders/kart_home_led_wall.gdshader"
const FX_SHADER := "res://assets/shaders/kart_home_stage_fx.gdshader"
const WALL_RADIUS := 12.5
const WALL_ARC := 0.82
const WALL_BOTTOM := 0.55
const WALL_HEIGHT := 7.4
const WALL_SEGMENTS := 28
const BEAM_COLORS := [Color("38d6ff"), Color("ff5fd0"), Color("ffc85a"), Color("7b8cff")]

var active := false
var reduced_motion := false
var track_id := ""
var elapsed := 0.0
var _wall: ShaderMaterial
var _mirror: ShaderMaterial
var _ring: ShaderMaterial
var _beams: Array[Node3D] = []
var _beam_materials: Array[ShaderMaterial] = []
var _motes: CPUParticles3D
var _blend := 1.0
var _fading := false


func build() -> void:
	name = "KartHomeShowcase"
	var wall_shader := load(WALL_SHADER) as Shader
	var fx_shader := load(FX_SHADER) as Shader
	if wall_shader == null or fx_shader == null:
		return
	_wall = ShaderMaterial.new()
	_wall.shader = wall_shader
	_wall.set_shader_parameter("mirror", 0.0)
	var wall := MeshInstance3D.new()
	wall.name = "TrackLedWall"
	wall.mesh = _arc_mesh(WALL_RADIUS, WALL_BOTTOM, WALL_BOTTOM + WALL_HEIGHT)
	wall.material_override = _wall
	wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(wall)
	# Leuchtrahmen: je ein dünnes Band über und unter der Wand, dazu zwei Türme.
	for edge in [[WALL_BOTTOM - 0.16, WALL_BOTTOM, Color("38d6ff")],
			[WALL_BOTTOM + WALL_HEIGHT, WALL_BOTTOM + WALL_HEIGHT + 0.16, Color("ffc85a")]]:
		var band := MeshInstance3D.new()
		band.name = "LedWallEdge"
		band.mesh = _arc_mesh(WALL_RADIUS - 0.03, edge[0], edge[1])
		band.material_override = _glow(edge[2], 2.4)
		band.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(band)
	for side in [-1.0, 1.0]:
		var angle: float = side * (WALL_ARC + 0.035)
		var tower := MeshInstance3D.new()
		tower.name = "LedWallTower"
		var box := BoxMesh.new()
		box.size = Vector3(0.42, WALL_HEIGHT + 1.1, 0.42)
		tower.mesh = box
		tower.position = Vector3(sin(angle) * WALL_RADIUS, WALL_BOTTOM + WALL_HEIGHT * 0.5, cos(angle) * WALL_RADIUS)
		tower.rotation.y = angle
		tower.material_override = _glow(Color("1d3f9c"), 0.9)
		tower.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(tower)
	# Spiegelung der Wand auf dem glänzenden Hallenboden (additiv, läuft zum Kart hin aus).
	_mirror = ShaderMaterial.new()
	_mirror.shader = wall_shader
	_mirror.set_shader_parameter("mirror", 1.0)
	var mirror := MeshInstance3D.new()
	mirror.name = "LedWallFloorMirror"
	mirror.mesh = _floor_mesh(3.4, WALL_RADIUS - 0.1)
	mirror.position.y = -0.045
	mirror.material_override = _mirror
	mirror.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mirror)
	# Laufender Energiering um den Drehteller.
	_ring = ShaderMaterial.new()
	_ring.shader = fx_shader
	_ring.set_shader_parameter("kind", 0.0)
	_ring.set_shader_parameter("tint", Color("5fe3ff"))
	_ring.set_shader_parameter("tint_b", Color("ffc85a"))
	var ring := MeshInstance3D.new()
	ring.name = "TurntableEnergyRing"
	var plane := PlaneMesh.new()
	plane.size = Vector2(7.4, 7.4)
	ring.mesh = plane
	ring.position.y = -0.04
	ring.material_override = _ring
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring)
	# Vier Scheinwerferkegel hinter dem Kart, langsam schwenkend.
	for index in range(4):
		var pivot := Node3D.new()
		pivot.name = "StageBeam%d" % index
		var angle := lerpf(-WALL_ARC * 0.78, WALL_ARC * 0.78, float(index) / 3.0)
		pivot.position = Vector3(sin(angle) * (WALL_RADIUS - 1.4), 0.0, cos(angle) * (WALL_RADIUS - 1.4))
		add_child(pivot)
		var cone := MeshInstance3D.new()
		var mesh := CylinderMesh.new()
		mesh.top_radius = 1.55
		mesh.bottom_radius = 0.10
		mesh.height = 11.0
		mesh.radial_segments = 20
		mesh.rings = 1
		mesh.cap_top = false
		mesh.cap_bottom = false
		cone.mesh = mesh
		cone.position.y = 5.5
		var material := ShaderMaterial.new()
		material.shader = fx_shader
		material.set_shader_parameter("kind", 1.0)
		material.set_shader_parameter("tint", BEAM_COLORS[index])
		material.set_shader_parameter("tint_b", BEAM_COLORS[index])
		cone.material_override = material
		cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pivot.add_child(cone)
		_beams.append(pivot)
		_beam_materials.append(material)
	_place_beams(0.0)
	# Schwebende Lichtfunken zwischen Kart und Wand.
	_motes = CPUParticles3D.new()
	_motes.name = "StageLightMotes"
	_motes.amount = 56
	_motes.lifetime = 9.0
	_motes.preprocess = 9.0
	_motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_motes.emission_box_extents = Vector3(8.5, 2.8, 4.0)
	_motes.position = Vector3(0, 3.2, 6.2)
	_motes.direction = Vector3(0.15, 1.0, 0.0)
	_motes.spread = 35.0
	_motes.gravity = Vector3.ZERO
	_motes.initial_velocity_min = 0.06
	_motes.initial_velocity_max = 0.22
	_motes.scale_amount_min = 0.5
	_motes.scale_amount_max = 1.25
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0))
	fade.add_point(0.2, Color(1, 1, 1, 1))
	fade.add_point(0.8, Color(1, 1, 1, 0.9))
	fade.set_color(fade.get_point_count() - 1, Color(1, 1, 1, 0))
	_motes.color_ramp = fade
	var dot := QuadMesh.new()
	dot.size = Vector2(0.11, 0.11)
	var dot_material := ShaderMaterial.new()
	dot_material.shader = fx_shader
	dot_material.set_shader_parameter("kind", 2.0)
	dot_material.set_shader_parameter("tint", Color("bfefff"))
	dot_material.set_shader_parameter("tint_b", Color("ffe6a8"))
	dot.material = dot_material
	_motes.mesh = dot
	_motes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_motes.emitting = false
	add_child(_motes)
	set_meta("race_logic_unchanged", true)
	visible = false


## Zeigt das Bühnenbild der gewählten Strecke. Fehlt eines, bleibt das bisherige stehen.
func set_track(id: String) -> void:
	if id == track_id or _wall == null:
		return
	var path := STAGE_ART_DIR + id + ".webp"
	if not ResourceLoader.exists(path, "Texture2D"):
		return
	var texture := load(path) as Texture2D
	if texture == null:
		return
	var first := track_id.is_empty()
	track_id = id
	for material in [_wall, _mirror]:
		if first or reduced_motion or not active:
			material.set_shader_parameter("image_a", texture)
			material.set_shader_parameter("image_b", texture)
			material.set_shader_parameter("blend", 0.0)
		else:
			if _fading:
				material.set_shader_parameter("image_a", material.get_shader_parameter("image_b"))
			material.set_shader_parameter("image_b", texture)
			material.set_shader_parameter("blend", 0.0)
	_fading = not (first or reduced_motion or not active)
	_blend = 0.0 if _fading else 1.0


func set_active(value: bool, motion_reduced: bool) -> void:
	if value == active and motion_reduced == reduced_motion:
		return
	active = value
	visible = value
	reduced_motion = motion_reduced
	var motion := 0.0 if reduced_motion else 1.0
	for material in [_wall, _mirror, _ring] + _beam_materials:
		if material != null:
			material.set_shader_parameter("motion", motion)
	if _motes != null:
		_motes.emitting = value and not reduced_motion
		_motes.visible = not reduced_motion
	if reduced_motion:
		_place_beams(0.0)


func advance(delta: float) -> void:
	if not active:
		return
	var step := clampf(delta, 0.0, 0.1)
	if _fading:
		_blend = minf(1.0, _blend + step / 0.5)
		var eased := smoothstep(0.0, 1.0, _blend)
		for material in [_wall, _mirror]:
			material.set_shader_parameter("blend", eased)
		if _blend >= 1.0:
			_fading = false
			for material in [_wall, _mirror]:
				material.set_shader_parameter("image_a", material.get_shader_parameter("image_b"))
				material.set_shader_parameter("blend", 0.0)
	if reduced_motion:
		return
	elapsed += step
	_place_beams(elapsed)


func _place_beams(time: float) -> void:
	for index in range(_beams.size()):
		var side := -1.0 if index < 2 else 1.0
		# Unter 0,2 Hz: ruhiges Schwenken, kein Blitzen.
		_beams[index].rotation = Vector3(
			-0.30 + sin(time * 0.42 + float(index) * 1.7) * 0.10,
			0.0,
			side * 0.16 + sin(time * 0.31 + float(index) * 0.9) * 0.20
		)


func _glow(color: Color, power: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = power
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material


## Wandbogen hinter dem Kart (Mitte in +Z), UV.x läuft von links nach rechts im Kamerabild.
func _arc_mesh(radius: float, bottom: float, top: float) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index in range(WALL_SEGMENTS):
		var u0 := float(index) / float(WALL_SEGMENTS)
		var u1 := float(index + 1) / float(WALL_SEGMENTS)
		var a0 := lerpf(WALL_ARC, -WALL_ARC, u0)
		var a1 := lerpf(WALL_ARC, -WALL_ARC, u1)
		var p0 := Vector3(sin(a0) * radius, bottom, cos(a0) * radius)
		var p1 := Vector3(sin(a1) * radius, bottom, cos(a1) * radius)
		var p2 := Vector3(p1.x, top, p1.z)
		var p3 := Vector3(p0.x, top, p0.z)
		for corner in [[p0, Vector2(u0, 1)], [p1, Vector2(u1, 1)], [p2, Vector2(u1, 0)],
				[p0, Vector2(u0, 1)], [p2, Vector2(u1, 0)], [p3, Vector2(u0, 0)]]:
			tool.set_uv(corner[1])
			tool.add_vertex(corner[0])
	return tool.commit()


## Bodenfächer zwischen Drehteller und Wand; UV.y = 0 an der Wand, 1 am Kart.
func _floor_mesh(inner: float, outer: float) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index in range(WALL_SEGMENTS):
		var u0 := float(index) / float(WALL_SEGMENTS)
		var u1 := float(index + 1) / float(WALL_SEGMENTS)
		var a0 := lerpf(WALL_ARC, -WALL_ARC, u0)
		var a1 := lerpf(WALL_ARC, -WALL_ARC, u1)
		var far0 := Vector3(sin(a0) * outer, 0, cos(a0) * outer)
		var far1 := Vector3(sin(a1) * outer, 0, cos(a1) * outer)
		var near0 := Vector3(sin(a0) * inner, 0, cos(a0) * inner)
		var near1 := Vector3(sin(a1) * inner, 0, cos(a1) * inner)
		for corner in [[far0, Vector2(u0, 0)], [far1, Vector2(u1, 0)], [near1, Vector2(u1, 1)],
				[far0, Vector2(u0, 0)], [near1, Vector2(u1, 1)], [near0, Vector2(u0, 1)]]:
			tool.set_uv(corner[1])
			tool.add_vertex(corner[0])
	return tool.commit()
