extends Node3D
## Static structure is instanced by the course. Only the moving pieces are
## separate nodes. Positions are driven by race time and route progress.
const RED := Color("d63e28")
const BRASS := Color("ffc044")
const IRON := Color("293947")
const PINE := Color("226655")
const WOOD := Color("985737")
const UP := Vector3.UP
var cable_a: Vector3
var cable_b: Vector3
var gondola: Node3D
var cage: Node3D
var train: Node3D
var crane: Node3D
var hall: float
var bridge: float

static func beam(world, a: Vector3, b: Vector3, w: float, color: Color) -> void:
	var v := b - a
	if v.length_squared() < 0.0001:
		return
	var basis := Basis.looking_at(v.normalized(), Vector3.RIGHT if absf(v.normalized().y) > 0.98 else UP)
	world._prop("box", (a + b) / 2.0, Vector3(w,w,v.length()), color, basis)


static func part(parent, p: Vector3, size: Vector3, color: Color) -> void:
	var node := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	node.mesh = box
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	node.material_override = material
	node.position = p
	parent.add_child(node)


func build(world, data: Dictionary) -> void:
	bridge = data.bridge
	hall = data.segment_ends[4]
	var top: Vector3 = world.position_at(bridge)
	# Two trussed arches, cross braces and stone footings on one continuous deck.
	for side: float in [-1.0, 1.0]:
		var last: Vector3
		for i in range(25):
			var t := i / 24.0
			var d := bridge + (t - 0.5) * 114.0
			var foot: Vector3 = world.position_at(d, side * 10.4)
			var arch := foot + UP * (2.0 + 24.0 * sin(PI * t))
			if i > 0:
				beam(world, last, arch, 1.65, RED)
				beam(world, foot, last, 0.34, RED)
			beam(world, foot - UP, arch, 0.48, RED)
			if i % 4 == 0 and i > 0 and i < 24 and side > 0:
				beam(world, arch, arch - world.frame(d).x * 20.8, 0.86, RED)
			if i == 0 or i == 24:
				beam(world, foot, foot - UP * 65, 5.0, Color("706760"))
			last = arch
	# Terraced valley sides leave the line of sight from the first bend clear.
	for i in range(66):
		var d := float(i) * 5.0
		var b: Basis = world.frame(d)
		var bank: Vector3 = world.position_at(d, 30)
		world._prop("rock", bank - UP * 10, Vector3(21,22,17), Color("719452"), b)
		world._prop("fir", bank, Vector3(4,8+i%6,4), PINE, b)
		if i % 3 == 0:
			world._prop("mountain", bank + b.x * 105 - UP * 26, Vector3(130,100+i%7*8,90), Color("749083"), b)
		world._prop("box", world.position_at(d) - b.y * 2.2, Vector3(18,3.8,5.5),Color("6d7662"),b)
	for i in range(16):
		var p := top + Vector3((i - 8) * 22, -55, -121)
		world._prop("rock", p, Vector3(44,82 + i%3*9,58), Color("527268"))
	cable_a = world.position_at(14, -64) + UP * 29
	cable_b = world.position_at(300, 41) + UP * 49
	for anchor in [cable_a, cable_b]:
		for side in [-1,1]:
			var foot: Vector3 = anchor + Vector3(0,-75,side * 10)
			beam(world, foot, anchor, 2.0, RED)
			beam(world, foot + Vector3(0,0,-side*20), anchor.lerp(foot,0.5), 1.0, RED)
		world._prop("box", anchor, Vector3(12,4,13), IRON)
	beam(world, cable_a, cable_b, 0.29, IRON)
	gondola = Node3D.new()
	gondola.name = "PassGondola"
	add_child(gondola)
	part(gondola, Vector3(0,-3,0), Vector3(0.45,6,0.45), IRON)
	part(gondola, Vector3(0,-6,0), Vector3(7,4.2,4.5), BRASS)
	part(gondola, Vector3(0,-5.5,0), Vector3(7.1,2.1,4.6), Color("164260"))
	for d in [244, 261, 278, 295, 312, 329]:
		var b: Basis = world.frame(d)
		var p: Vector3 = world.position_at(d)
		for side in [-1,1]:
			beam(world, p + b.x * (side * 11), p + b.x * (side * 11) + UP * 14, 1.3, WOOD)
		world._prop("box", p + UP * 14, Vector3(25,1.8,18), IRON,b)
	cage = Node3D.new()
	cage.name = "YellowHoist"
	add_child(cage)
	cage.position = world.position_at(data.segment_ends[3] + 108, -64)
	beam(world, cage.position + UP * 83, cage.position - UP * 117, 0.46, IRON)
	for y in [-4,4]:
		part(cage, UP*y, Vector3(9,1,9), BRASS)
	for x in [-4,4]:
		for z in [-4,4]:
			part(cage, Vector3(x,0,z),Vector3(0.8,8,0.8),BRASS)
	for i in range(10):
		var p: Vector3 = world.position_at(hall + 12 + i*16)
		for side in [-1,1]:
			beam(world,p + Vector3(0,-8,side*14),p + Vector3(0,21,side*14),1.2,IRON)
		beam(world,p + Vector3(0,21,14),p + Vector3(0,21,-14),1.4,BRASS)
		world._prop("box",p+UP*22,Vector3(17,1,32),IRON)
		world._prop("box",p+Vector3(0,0.06,5.5),Vector3(10,0.08,2),Color("32e3a9"))
	train = Node3D.new()
	train.name = "OreExpress"
	add_child(train)
	for i in range(5):
		part(train, Vector3(-i*7,0,0), Vector3(6,3,3), RED if i == 0 else WOOD)
		part(train, Vector3(-i*7,1.7,0), Vector3(4,1,2), Color("4aabbc"))
	part(train, Vector3(3,0.8,0.6), Vector3(0.5,1,1), BRASS)
	crane = Node3D.new()
	crane.name = "CraneLoad"
	add_child(crane)
	part(crane, Vector3.ZERO, Vector3(3.2,3,3), BRASS)
	part(crane, UP*7, Vector3(0.22,12,0.22), IRON)
	sync(world, 0.0, 0.0, 0.0)


func sync(world, seconds: float, progress: float, lift: float) -> void:
	var local := fposmod(progress, world.length)
	gondola.position = cable_a.lerp(cable_b, 0.5 + 0.48 * sin(seconds * 0.21 - 0.6))
	cage.position.y = lerpf(56, -18, clampf((local - 435.0) / 850.0, 0.0, 1.0))
	train.position = world.position_at(hall + 35.0 + 105.0 * sin(seconds * 0.23), -21) - UP * 3
	crane.position = world.position_at(hall + 78, -4.7) + UP * (1.5 + lift * 8)
