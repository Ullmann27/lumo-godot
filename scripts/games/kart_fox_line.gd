extends Node3D
## Optional three-note challenge. Only the longitudinal station is shared by
## the routes. The two middle and exit prints are on their respective decks.
const FORK = preload("res://scripts/games/kart_fork.gd")
const PRECISION = preload("res://scripts/games/kart_precision_jump.gd")
var tracks: Array = []
var previous := -1.0
var lap := -1
var hits := 0
var pier := false
var resets := 0
var tail: Node3D
var end_time := -1.0
var note := 0


func build(game, runtime) -> void:
	var world = game.world
	var edge: Dictionary = world.get_meta(FORK.KEY)
	for i in 3:
		var d: float = runtime.course.shark_bay.take_off + [-102, -24, 80][i]
		for alt in ([false] if i==0 else [false,true]):
			var x: float = 1.6 if i==0 else FORK.aim(world,edge,d) if alt else 0
			var mark := Node3D.new()
			mark.transform = Transform3D(world.frame(d),world.position_at(d,x)+Vector3.UP*0.095)
			add_child(mark)
			runtime._sphere(mark,Vector3.ZERO,Vector3(1.34,0.07,1.08),Color("ffb935"))
			for j in 3:
				runtime._sphere(mark,Vector3((j-1)*0.58,0,-0.65-0.18*(j%2)),Vector3(0.42,0.07,0.52),Color("ffdc6b"))
			tracks.append({"d":d,"x":x,"alt":alt,"step":i,"mesh":mark})
	tail = Node3D.new()
	game.player.add_child(tail)
	for i in 8:
		var t := i/7.0
		var orb: MeshInstance3D = runtime._sphere(tail,Vector3(t*t*0.8,0.6+t*t,1.35+t*3),Vector3.ONE*(0.2+sin(t*PI)*0.5),Color("ffb028"))
		orb.material_override = runtime._material(Color("fff3c9" if i>=6 else "ff781c"), true)
	tail.hide()


func tick(game, runtime, local: float, round_id: int) -> void:
	tail.visible = not game.reduced_motion and game.elapsed < end_time
	if note > 0 and game.elapsed >= end_time-1.0+note*0.14:
		game._sound_effect("item",[1.0,1.25,1.5][note])
		note = (note+1)%3
	if lap != round_id:
		lap = round_id
		previous = local
		resets = game.reset_count
		hits = 0
		for mark in tracks:
			mark.mesh.show()
	for mark in tracks:
		if hits != mark.step or not (previous < mark.d and local >= mark.d and local-previous < 5):
			continue
		if hits==1:
			pier = FORK.on_branch(game.world,local,game.lane)
		if hits>0 and mark.alt != pier:
			continue
		if hits==0:
			resets = game.reset_count
		runtime.evidence.append({"event":"paw","step":hits,"actor":-1,"time":game.elapsed,"speed":game.speed,"offset":game.lane-mark.x,"pier":pier})
		if absf(game.lane-mark.x)>3.6 or game.reset_count != resets or game.speed<6:
			continue
		if hits==2 and (game.airborne or (not pier and (game.last_precision_landing != PRECISION.LANDING_ZONE or not runtime.completed_bays.has("-1:%d" % lap)))):
			continue
		mark.mesh.hide()
		hits += 1
		if hits==3:
			end_time = game.elapsed+1.0
			game._sound_effect("item",1.0)
			note = 1
			game.message.text = "Fuchsspur · alle drei Pfoten!"
			runtime.evidence.append({"event":"fox_line","pier":pier,"time":game.elapsed,"actor":-1,"lap":lap})
	previous = local
