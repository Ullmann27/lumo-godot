extends Node3D
## A common waterfront for the two outdoor courts. Static geometry is
## batched by colour. Moving landmarks follow the active match clock.
const KIT = preload("res://scripts/games/kart_valley.gd")
const RED := Color("bd3d37")
const GOLD := Color("ffb632")
const TEAL := Color("12808d")
const ICE := Color("71e4ef")
const NIGHT := Color("193759")
const WHITE := Color("ffefcc")
var groups := {}
var wheel: Node3D
var lift: Node3D
var train: Node3D


func bar(p: Vector3, size: Vector3, color: Color, tilt := 0.0) -> void:
	if not groups.has(color):
		groups[color] = []
	groups[color].append(Transform3D(Basis(Vector3.BACK,tilt).scaled_local(size),p))


func beam(a: Vector3, b: Vector3, thickness: float, color: Color) -> void:
	var v := b-a
	bar((a+b)*0.5,Vector3(v.length(),thickness,thickness),color,atan2(v.y,v.x))


func build(arena, pitch: bool) -> void:
	var env: Environment = arena.get_child(0).environment
	var sky := ProceduralSkyMaterial.new()
	sky.sky_top_color = Color("1268b5")
	sky.sky_horizon_color = Color("b1edf9")
	sky.ground_horizon_color = Color("9bdef0")
	sky.ground_bottom_color = Color("18517b")
	env.sky = Sky.new()
	env.sky.sky_material = sky
	env.background_mode = Environment.BG_SKY
	bar(Vector3(0,-2.5,0),Vector3(175,0.35,175),TEAL)
	for i in range(-10,11):
		var h := 14+6*cos(i*0.68)+4*cos(i*1.72)
		bar(Vector3(i*8,h/2-3,-67),Vector3(10,h,14),Color("2a6d86"))
		bar(Vector3(i*8,h-3,-67),Vector3(10,2,14),Color("419770"))
		for side in [-1,1]:
			var edge := Vector3(56*side,0.5,i*6)
			bar(edge,Vector3(8,6,5.8),NIGHT if i%2 else TEAL)
			bar(edge+Vector3.UP*3.25,Vector3(8.4,0.6,6),RED)
			for j in [-1,1]:
				bar(edge+Vector3(-4*side,1,j*1.5),Vector3(0.1,1.3,1),WHITE)
	for i in 8:
		var y := 16+2*cos(i*0.98)
		bar(Vector3(-2+i*1.15,y/2-2,-57),Vector3(1.13,y,0.85),ICE if i%2 else Color("4cbbdc"))
		bar(Vector3(-2+i*1.15,-1,-50),Vector3(1.5,0.6,15),WHITE)
	# Bridge spans the waterfall behind the far goal.
	for s in [-1,1]:
		bar(Vector3(21*s,1,-46),Vector3(2.4,14,4),NIGHT)
	bar(Vector3(0,7,-46),Vector3(63,1.2,4.2),RED)
	for i in range(-12,12):
		var a := Vector3(i*1.7,7.8+9*(1-pow(i/12.0,2)),-43.8)
		var b := Vector3((i+1)*1.7,7.8+9*(1-pow((i+1)/12.0,2)),-43.8)
		beam(a,b,0.64,RED)
		bar(Vector3(a.x,(a.y+7)/2,a.z),Vector3(0.22,a.y-7,0.22),RED)
	train = Node3D.new()
	add_child(train)
	for i in 4:
		KIT.part(train,Vector3(-3.6*i,0,0),Vector3(3.2,1.9,1.7),GOLD if i==0 else NIGHT)
		KIT.part(train,Vector3(-3.6*i,0.35,0.88),Vector3(2.7,0.56,0.12),ICE)
	for x in [-34,-26]:
		bar(Vector3(x,11,-37),Vector3(1.15,27,1.2),NIGHT)
	for i in 6:
		beam(Vector3(-34,i*4,-37),Vector3(-26,i*4+4,-37),0.38,RED)
		beam(Vector3(-26,i*4,-37),Vector3(-34,i*4+4,-37),0.38,RED)
	bar(Vector3(-18,24,-37),Vector3(37,1.2,2),GOLD)
	lift = Node3D.new()
	add_child(lift)
	KIT.part(lift,Vector3.ZERO,Vector3(4,3.8,3),GOLD)
	KIT.part(lift,Vector3(0,0.35,1.51),Vector3(3.6,1.9,0.1),NIGHT)
	for x in [-1,1]:
		KIT.part(lift,Vector3(x,7,0),Vector3(0.1,12,0.1),NIGHT)
	wheel = Node3D.new()
	wheel.position = Vector3(13,5,43)
	add_child(wheel)
	for i in 14:
		var a := TAU*i/14.0
		KIT.part(wheel,Vector3(cos(a),sin(a),0)*3, Vector3(6,0.38,1),RED)
		wheel.get_child(-1).rotation.z = a
		KIT.part(wheel,Vector3(cos(a),sin(a),0)*6, Vector3(0.9,2.4,2.2),GOLD)
		wheel.get_child(-1).rotation.z = a
	for i in range(-6,7):
		bar(Vector3(i*6,1,55),Vector3(5.5,8,7),TEAL if i%2 else NIGHT)
		bar(Vector3(i*6,5,55),Vector3(5.7,0.6,7.3),WHITE)
	if pitch:
		for x in [-1,1]:
			for i in range(-8,9):
				bar(Vector3(x*17.65,0.75,i*3.6),Vector3(0.5,1.5,0.14),WHITE)
	for color in groups:
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = BoxMesh.new()
		batch.instance_count = groups[color].size()
		for i in batch.instance_count:
			batch.set_instance_transform(i,groups[color][i])
		var node := MultiMeshInstance3D.new()
		node.multimesh = batch
		node.material_override = arena._material(color)
		add_child(node)
	groups.clear()
	sync(0)


func sync(seconds: float) -> void:
	wheel.rotation.z = seconds*0.5
	lift.position = Vector3(-12,14+4*sin(seconds*0.62),-37)
	train.position = Vector3(48*sin(seconds*0.14),8.5,-46)
