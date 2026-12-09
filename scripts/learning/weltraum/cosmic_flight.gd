extends Node3D
## An illustrative, spatial atlas, not measured object positions.
const TITLES := ["Sonnensystem", "Milchstraße und Nachbarn", "Beobachtbares Universum"]
const LOCAL_NAME := ["Milchstraße", "Andromeda", "Dreiecksgalaxie"]
const LOCAL_AT := [Vector3(0, -2, -25), Vector3(-39, 3, -94), Vector3(48, -9, -107)]
const LOCAL_BLURB := [
	"Unsere Sonne ist einer von vielen Milliarden Sternen in dieser Galaxie.",
	"Andromeda ist die nächste große Nachbargalaxie der Milchstraße.",
	"Die Dreiecksgalaxie gehört wie Milchstraße und Andromeda zur Lokalen Gruppe."
]
const HORIZON_BLURB := "Wir sehen Licht aus der Vergangenheit. Weiter draußen muss das Universum nicht aufhören. Ob es weitere Universen gibt, wissen wir nicht."
var clouds: Array[Node3D] = []
var sector := 0

func _ready() -> void:
	for i in 2:
		var cloud := Node3D.new()
		cloud.name = "Galaxien" if i == 0 else "KosmischesNetz"
		add_child(cloud)
		clouds.append(cloud)
	_build_local(clouds[0])
	_build_cosmos(clouds[1])
	set_sector(0)

func set_sector(value: int) -> void:
	sector = clampi(value, 0, 2)
	for i in clouds.size():
		clouds[i].visible = sector == i + 1

func _stellar_batch(host: Node3D, count: int, color: Color) -> MultiMesh:
	var dot := SphereMesh.new()
	dot.radius = 0.14
	dot.height = 0.28
	dot.radial_segments = 5
	dot.rings = 2
	var light := StandardMaterial3D.new()
	light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	light.vertex_color_use_as_albedo = true
	light.albedo_color = color
	dot.material = light
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = dot
	batch.use_colors = true
	batch.instance_count = count
	var node := MultiMeshInstance3D.new()
	node.multimesh = batch
	host.add_child(node)
	return batch

func _build_local(host: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 71325
	for j in LOCAL_AT.size():
		var count := 2200 if j == 0 else 950
		var b := _stellar_batch(host, count, Color("#ffffff"))
		var radius := [22.0, 16.0, 9.0][j] as float
		for i in count:
			var r := pow(rng.randf(), 1.65) * radius
			var turn := float(i % (4 if j == 0 else 2)) * (TAU / (4.0 if j == 0 else 2.0))
			var angle := turn + r / radius * 2.9 + rng.randfn(0.0, 0.18)
			var disk := Vector3(cos(angle) * r, rng.randfn(0.0, 0.6 + exp(-r / 4.0)), sin(angle) * r)
			var scale := rng.randf_range(0.43, 1.37)
			var tint := Color("#6a91fd").lerp(Color("#ffe7af"), clampf(1.0 - r / radius + rng.randf_range(-0.2, 0.2), 0.0, 1.0))
			b.set_instance_color(i, tint)
			b.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * scale), LOCAL_AT[j] + disk.rotated(Vector3.RIGHT, 0.2 + j * 0.42)))

func _build_cosmos(host: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 29243
	var b := _stellar_batch(host, 2400, Color("#fff9eb"))
	# Filament samples join seeded clusters; each dot is symbolic, not a catalog entry.
	var hubs: Array[Vector3] = []
	for i in 25:
		hubs.append(Vector3(rng.randf_range(-102.0, 102.0), rng.randf_range(-65.0, 65.0), rng.randf_range(-180.0, -18.0)))
	for i in b.instance_count:
		var h := i % hubs.size()
		var p := hubs[h].lerp(hubs[(h + 5 + h % 4) % hubs.size()], rng.randf())
		p += Vector3(rng.randfn(0.0, 2.6), rng.randfn(0.0, 2.6), rng.randfn(0.0, 2.6))
		var scale := rng.randf_range(0.7, 2.35)
		b.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * scale), p))
		b.set_instance_color(i, Color("#6a88cd").lerp(Color("#ffd89f"), rng.randf()))

func scan(position_in_atlas: Vector3) -> String:
	if sector == 2:
		return HORIZON_BLURB
	var best := 0
	for i in range(1, LOCAL_AT.size()):
		if position_in_atlas.distance_squared_to(LOCAL_AT[i]) < position_in_atlas.distance_squared_to(LOCAL_AT[best]):
			best = i
	return LOCAL_NAME[best] + " · " + LOCAL_BLURB[best]
