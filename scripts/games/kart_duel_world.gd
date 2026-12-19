extends Node3D
## One surface function is shared by tyres, cover and projectile tests.
const KIT = preload("res://scripts/games/kart_valley.gd")
const STEEL := Color("304261")
const GOLD := Color("ffb64a")
var shaft := false
var train: Node3D
var beacon: Node3D
var mounts := []


func floor_y(p: Vector3) -> float:
	if not shaft:
		return 0.0
	return clampf((-p.z-4)*0.27,0.0,4.32)


func build(game) -> void:
	shaft = game.setup_snapshot.get("field") == "shaft"
	name = "Schacht7" if shaft else "Gezeitenhafen"
	if shaft:
		for i in range(4,39):
			var z := -float(i)-0.5
			var w := sqrt(39*39-z*z)
			var h := floor_y(Vector3(0,0,z))
			KIT.part(self,Vector3(0,h-0.18,z),Vector3(w*2,0.35,1.04),STEEL if i%4 else Color("485776"))
			if i < 20:
				for x in [-22,-8,8,22]:
					KIT.part(self,Vector3(x,h+0.07,z),Vector3(0.18,0.09,1.05),GOLD)
		train = Node3D.new()
		add_child(train)
		for i in [-1,0,1]:
			KIT.part(train,Vector3(i*4.6,1.2,0),Vector3(4.2,2.4,2.5),Color("a34930"))
			KIT.part(train,Vector3(i*4.6,2.45,0),Vector3(4.4,0.18,2.65),GOLD)
		for z in [5,7]:
			KIT.part(self,Vector3(0,0.025,z),Vector3(76,0.05,0.14),GOLD)
		for x in [-36,36]:
			for z in [-15,15]:
				KIT.part(self,Vector3(x,9,z),Vector3(1.7,18,1.7),STEEL)
			KIT.part(self,Vector3(x,18,0),Vector3(2,1.6,34),GOLD)
	else:
		var tower := Vector3(0,0,-8)
		game.arena.obstacles.append(tower)
		for i in 6:
			game.arena._cylinder(tower+Vector3.UP*(1.2+i*2.4),2.3-i*0.19,2.4,Color("d6403a") if i%2 else Color("ebf6e8"))
		game.arena._cylinder(tower+Vector3.UP*14.5,2.4,0.4,STEEL)
		beacon = Node3D.new()
		add_child(beacon)
		beacon.position = tower+Vector3.UP*15.3
		KIT.part(beacon,Vector3(0,0,0.6),Vector3(1.6,1.4,2),GOLD)
		for i in 3:
			var p := tower+Vector3(0,0,8).rotated(Vector3.UP,TAU*(i+0.5)/3)
			game.arena.obstacles.append(p)
			KIT.part(self,p+Vector3.UP*1.35,Vector3(3.9,2.7,3.9),Color("117d8c"))
			KIT.part(self,p+Vector3.UP*2.8,Vector3(4,0.22,4),GOLD)


func equip(actor, state: Dictionary) -> void:
	var nodes := []
	for i in 3:
		var socket := Node3D.new()
		socket.name = state.parts[i]
		actor.add_child(socket)
		nodes.append(socket)
		match state.parts[i]:
			"spark":
				for x in [-0.48,0.48]:
					KIT.part(socket,Vector3(x,0.53,-1.28),Vector3(0.22,0.23,0.72),GOLD)
			"arc":
				KIT.part(socket,Vector3(0,0.65,-1.24),Vector3(0.68,0.55,0.47),GOLD)
			"wing","pulse":
				for side in [-1,1]:
					KIT.part(socket,Vector3(side*1.03,0.6,0),Vector3(0.17,0.6,1.7),Color("55f3ff") if state.parts[i]=="wing" else Color("eb76ff"))
			"drone":
				KIT.part(socket,Vector3(0,1.48,1.38),Vector3(0.9,0.28,0.62),Color("30efab"))
			"jet":
				KIT.part(socket,Vector3(0,0.5,1.48),Vector3(0.59,0.4,0.53),Color("ff722c"))
	mounts.append(nodes)


func advance(game, battle) -> void:
	if shaft:
		train.position = Vector3(sin(game.elapsed*0.43)*48,0,6)
	else:
		beacon.rotation.y = game.elapsed*0.9
	for id in 6:
		var actor: Node3D = battle._kart(game,id)
		actor.position.y = floor_y(actor.position)+0.035
		var s: Dictionary = game.combat.states[id]
		for slot in 3:
			mounts[id][slot].visible = s.disabled!=slot
		if game.combat.down(id):
			continue
		if s.parts[2]=="drone" and not s.drone_used and s.disabled in [0,1] and s.repair_at - game.elapsed <= 2.8 and absf(actor.motion_speed)<12:
			s.disabled = -1
			s.drone_used = true
		if s.parts[1]=="pulse" and s.disabled!=1 and game.elapsed >= s.pulse_at:
			for other in 6:
				if other==id or battle._shield(game,other)>0:
					continue
				var target: Node3D = battle._kart(game,other)
				var offset := target.position-actor.position
				if offset.length()>=5 or offset.is_zero_approx():
					continue
				var pushed := target.position + offset.normalized()*1.8
				var clear := pushed.length() < 37.5
				for p in game.arena.obstacles:
					if pushed.distance_to(p)<3.05:
						clear = false
				if clear:
					target.position = pushed
					game._fx("blocked",actor.position+Vector3.UP)
					s.pulse_at = game.elapsed+6.0
					break


func blocks(p: Vector3) -> bool:
	return shaft and (floor_y(p)>p.y or (absf(p.x-train.position.x)<6.7 and absf(p.z-6)<1.3 and p.y<2.6))
