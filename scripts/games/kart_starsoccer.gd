extends Node3D
## Kristallwerft. Positive Z is the blue team's own half. The match clock
## advances only from the caller's active physics steps, including overtime.
const WIDTH := 17.6
const GOAL := 6.4
const BAR := 5.2
const R := 1.24
const CONTACT := 2.64
const MODES := ["soccer","assist","blitz","ball_module"]
const TITLES := {"soccer":"Sternenball","assist":"Sternenpass","blitz":"Torblitz","ball_module":"Sternenball mit Modulen"}
var variant := "soccer"
var depth := 28.8
var orb: MeshInstance3D
var shadow: MeshInstance3D
var facets: Node3D
var lights := []
var state := {
	"p": Vector3.UP*R, "v": Vector3.ZERO, "clock": 0.0, "limit": 120.0,
	"score": [0,0], "over":false, "last":-1, "touch":-100.0,
	"bonus":-1, "until":0.0, "saves":0, "side":1, "spin":0.0,
	"strikers":[0,2], "swap":0.0, "ready":[0.0,0.0,0.0,0.0], "previous":[],
	"charge":[0.0,0.0,0.0,0.0], "module":0
}


func _piece(at: Vector3, size: Vector3, tint: Color, sphere := false) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = SphereMesh.new() if sphere else BoxMesh.new()
	part.scale = size
	part.position = at
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.emission_enabled = true
	mat.emission = tint * 0.45
	part.material_override = mat
	add_child(part)
	return part


func build(game, rule: String) -> void:
	variant = rule
	name = "Kristallwerft"
	if variant == "blitz":
		depth = 21.6
	state.module = int(game.setup_snapshot.get("ball_module",0))
	orb = _piece(Vector3.UP*R, Vector3.ONE*R*2, Color("ffe490"), true)
	facets = Node3D.new()
	add_child(facets)
	for face in [Vector3.UP,Vector3.DOWN,Vector3.LEFT,Vector3.RIGHT,Vector3.FORWARD,Vector3.BACK]:
		var badge := _piece(Vector3.ZERO,Vector3(0.95,0.95,0.19),Color("21406d"),true)
		badge.reparent(facets,false)
		badge.position = face*(R-0.05)
		badge.basis = Basis.looking_at(face,Vector3.RIGHT if absf(face.y)>0.9 else Vector3.UP)
		badge.scale = Vector3(0.95,0.95,0.19)
	shadow = _piece(Vector3.UP*0.04, Vector3(2.4,0.045,2.4), Color("102538"), true)
	_piece(Vector3.UP*0.021,Vector3(WIDTH*2,0.03,0.15),Color("bfebef"))
	for side in [-1,1]:
		var color := Color("fb8c55") if side < 0 else Color("49e3ff")
		for x in [-1,1]:
			_piece(Vector3(x*GOAL, BAR/2,side*depth),Vector3(0.25,BAR,0.38),color)
			_piece(Vector3(x*(WIDTH+GOAL)/2,0.55,side*depth), Vector3(WIDTH-GOAL,1.1,0.3),color)
			_piece(Vector3(x*WIDTH,0.5,depth*side*0.5),Vector3(0.28,1,depth),color)
			for i in 7:
				var h := 2.0 + 1.9*sin(i*0.52)
				var crystal := _piece(Vector3(x*(8.8+i*1.3),h/2,side*(depth+3)),Vector3(0.75,h,0.75),color)
				crystal.rotation.z = x*(i-3)*0.13
		_piece(Vector3(0,BAR,side*depth),Vector3(2*GOAL,0.35,0.35),color)
		_piece(Vector3(0,0.04,side*depth),Vector3(2*GOAL,0.04,0.3),color)
		for post in range(-5,6):
			_piece(Vector3(post,BAR/2,side*(depth+2)),Vector3(0.04,BAR,0.04),color)
		for row in range(1,6):
			_piece(Vector3(0,row,side*(depth+2)),Vector3(GOAL*2,0.04,0.04),color)
		if variant == "blitz":
			lights.append(_piece(Vector3(0,BAR+0.5,side*depth),Vector3(GOAL,0.4,0.6),Color("fff36d")))
	# Blue has a single stripe, orange two. Keep these out of the collision model.
	for id in range(1,4):
		var color := Color("49e3ff") if id == 1 else Color("fb8c55")
		for i in (1 if id == 1 else 2):
			var badge := _piece(Vector3(0,2.52+0.22*i,0),Vector3(1.05,0.15,0.28),color)
			badge.reparent(kart(game,id),false)
	kickoff(game)


func kart(game, id: int) -> Node3D:
	return game.player if id == 0 else game.opponents[id-1]


func kickoff(game) -> void:
	state.p = Vector3.UP*R
	state.v = Vector3.ZERO
	state.spin = 0.0
	state.last = -1
	state.saves = 0
	state.swap = state.clock
	state.bonus = -1
	state.previous.clear()
	for id in 4:
		var actor := kart(game,id)
		var flank := 1 if (state.score[0]+state.score[1])%2 == 0 else -1
		var heading := 0.0 if id < 2 else PI
		actor.position = Vector3(flank*[-3,1,3,-1][id],0.035,[0.52,0.78,-0.62,-0.78][id]*depth)
		actor.rotation.y = heading
		state.previous.append(actor.position)
		if id == 0:
			game.speed = 0
			game.physical_velocity = Vector3.ZERO
			game.player_heading = heading
		else:
			game.opponent_headings[id-1] = heading
	draw_ball()


func draw_ball() -> void:
	orb.position = state.p
	facets.position = state.p
	shadow.position = Vector3(state.p.x,0.04,state.p.z)
	orb.material_override.emission = Color("71ffff") if state.bonus >= 0 else Color("ef9a34")
	for bar in lights:
		bar.position.x = state.side * GOAL*0.5


func _bound(p: Vector3) -> Vector3:
	return Vector3(clampf(p.x,1-WIDTH,WIDTH-1),0.035,clampf(p.z,1-depth,depth-1))


func _pilot(game, dt: float) -> void:
	var aim: Vector3 = state.p + state.v * 0.24
	aim.y = 0
	if state.swap <= state.clock:
		for team in 2:
			var first := team*2
			state.strikers[team] = first if kart(game,first).position.distance_to(aim) < kart(game,first+1).position.distance_to(aim) else first+1
		state.swap = state.clock + 0.75
	for id in range(1,4):
		var actor := kart(game,id)
		var team := id/2
		var attack := -1 if team == 0 else 1
		var goal := Vector3(0,0,attack*depth)
		var target := aim - goal*0.095
		var guarding: bool = attack*state.v.z < -3 and attack*state.p.z < 6
		if guarding and id%2 == 1:
			# Stay behind the shot and intercept its projected path, even when
			# the nearest-player role switches just before the goal line.
			var line := -attack*(depth-4)
			var eta := clampf((line-state.p.z)/state.v.z,0,1.3)
			var x := clampf(state.p.x+state.v.x*eta,-GOAL,GOAL)
			target = Vector3(x,0,line)
		elif id != state.strikers[team]:
			target = Vector3(clampf(aim.x*0.6,-GOAL,GOAL),0,-attack*(depth-4))
			if attack*aim.z > 3:
				target = Vector3(-signf(aim.x)*8,0,aim.z*0.48)
		elif actor.position.distance_to(aim) < 4:
			target = aim
		var delta := _bound(target) - actor.position
		var desired := atan2(-delta.x,-delta.z)
		if delta.length_squared() < 0.36:
			desired = 0.0 if team == 0 else PI
		var heading := rotate_toward(actor.rotation.y,desired,dt*4.8)
		actor.rotation.y = heading
		game.opponent_headings[id-1] = heading
		var pace := minf(14.5, delta.length()*5) * clampf(-actor.basis.z.dot(delta.normalized()),0,1)
		actor.position = _bound(actor.position-actor.basis.z*pace*dt)
		actor.set_motion(pace,0,false,false)


func action(game) -> void:
	if state.over:
		return
	var diff: Vector3 = state.p - (game.player.position+Vector3.UP)
	if diff.length() > 3.6:
		return
	_strike(game,0,diff.normalized(),game.physical_velocity,true)


func _strike(game, id: int, n: Vector3, motion: Vector3, active: bool) -> void:
	if state.clock < state.ready[id]:
		return
	var actor := kart(game,id)
	var front := -actor.basis.z
	n.y = 0
	n = n.normalized()
	if n.is_zero_approx():
		n = front
	var closing: float = (motion - state.v).dot(n)
	if not active and closing <= 0.1:
		return
	var team := id/2
	var sign_z := -1 if team == 0 else 1
	var dir := n.lerp(front,0.38).normalized() if front.dot(n)>0.25 else n
	var speed := clampf(7 + closing*0.75,8,29)
	if active or (id == 0 and game.boost_time > 0):
		speed = 32
	if id != 0 and front.dot(n)>0.15:
		var target := Vector3(0,R,sign_z*depth)
		var mate := kart(game,id^1)
		if sign_z*(mate.position.z-actor.position.z)>4 and absf(mate.position.x-state.p.x)>4:
			target = mate.position + Vector3.UP
		dir = n.lerp(state.p.direction_to(target),0.76).normalized()
		speed = 24
	if variant == "assist":
		if state.bonus == id and state.until > state.clock:
			if front.dot(n) >= 0.75 and dir.z*sign_z > 0.75:
				speed *= 1.15
			state.bonus = -1
		elif state.last == (id^1) and state.clock-state.touch <= 3.0 and state.v.dot(n) < -1.0:
			state.bonus = id
			state.until = state.clock+2.5
		else:
			state.bonus = -1
	if variant == "blitz" and front.dot(n)>0.67 and state.v.z*sign_z < 0:
		state.saves += 1
		state.side *= -1
		dir = state.p.direction_to(Vector3(state.side*GOAL*0.5,R,depth*sign_z))
		speed = minf(26,16+2*floori(state.saves/2))
	if variant == "ball_module" and (active or id>0) and state.clock >= state.charge[id]:
		state.charge[id] = state.clock+9
		match state.module if id==0 else id%3:
			0: speed *= 1.2
			1: dir.y = 0.38
			2: dir = dir.lerp(state.p.direction_to(Vector3(0,R,sign_z*depth)),0.4)
	state.v = dir.normalized()*minf(speed,26 if variant=="blitz" else 36)
	state.spin = front.cross(n).y * (0.08 if variant == "blitz" else 0.4)
	state.last = id
	state.touch = state.clock
	state.ready[id] = state.clock + 0.23
	game._sound_effect("item")


## Test the swept centre at the instant the trailing edge clears the plane.
func crossing(a: Vector3, b: Vector3) -> int:
	for side in [-1,1]:
		if side*a.z >= depth+R or side*b.z < depth+R:
			continue
		var p := a.lerp(b, (side*(depth+R)-a.z)/(b.z-a.z))
		if absf(p.x)+R <= GOAL and p.y+R <= BAR and p.y >= R-0.001:
			if variant != "blitz" or p.x*state.side >= R:
				return 0 if side < 0 else 1
	return -1


func _step(game, dt: float, start: float, end: float, total: float) -> void:
	var p: Vector3 = state.p
	var v: Vector3 = state.v.rotated(Vector3.UP, state.spin*dt)
	state.spin *= exp(-dt*1.8)
	v.y -= 20*dt
	v *= exp(-dt*0.32)
	var q := p+v*dt
	if q.y < R:
		q.y = R
		v.y = -v.y*0.55 if v.y < -2 else 0
	if absf(q.x)>WIDTH-R:
		q.x = signf(q.x)*(WIDTH-R)
		v.x *= -0.78
	var open: bool = absf(q.x)+R <= GOAL and q.y+R <= BAR and (variant != "blitz" or q.x*state.side >= R)
	if absf(q.z)>depth-R and not open:
		q.z = signf(q.z)*(depth-R)
		v.z *= -0.74
	state.v = v
	state.p = q
	var axis := Vector3.UP.cross(q-p)
	if axis.length_squared()>0.00001:
		facets.rotate(axis.normalized(),axis.length()/R)
	for id in 4:
		var actor := kart(game,id)
		var prev: Vector3 = state.previous[id]
		var a := prev.lerp(actor.position,start)+Vector3.UP
		var b := prev.lerp(actor.position,end)+Vector3.UP
		var normal := Geometry3D.get_closest_point_to_segment(Vector3.ZERO,p-a,q-b)
		if normal.length() >= CONTACT or q.y > 3:
			continue
		if normal.is_zero_approx():
			normal = -actor.basis.z
		_strike(game,id,normal.normalized(),(actor.position-prev)/total,false)
	var goal := crossing(p,q)
	if goal >= 0:
		state.score[goal] += 1
		game.arena_scores = state.score[0]
		game.message.text = "Tor für Blau!" if goal == 0 else "Tor für Orange!"
		state.over = state.score[goal] >= 3 or state.limit > 120
		kickoff(game)


func tick(game, dt: float) -> void:
	if state.over:
		return
	var dt_active := minf(dt,state.limit-state.clock)
	if dt_active > 0:
		game.player.position = _bound(game.player.position)
		_pilot(game,dt_active)
		var goals: int = state.score[0]+state.score[1]
		var count := maxi(1,ceili(dt_active*120))
		for i in count:
			_step(game,dt_active/count,float(i)/count,float(i+1)/count,dt_active)
			if goals != state.score[0]+state.score[1]:
				break
		for id in 4:
			state.previous[id] = kart(game,id).position
		state.clock += dt_active
	if state.clock >= state.limit:
		if state.limit == 120 and state.score[0]==state.score[1]:
			state.limit = 150.0
			game.message.text = "Verlängerung · Nächstes Tor gewinnt!"
		else:
			state.over = true
	if state.until < state.clock:
		state.bonus = -1
	draw_ball()


func score_text() -> String:
	return "%d ∶ %d" % [state.score[0],state.score[1]]
