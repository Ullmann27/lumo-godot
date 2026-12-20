extends RefCounted
## Opt-in GP. Loaded on the player only. Existing seat, driver, tyres' contact
## probes and steering pivots remain authoritative. No extra physics clock.
const LIMITS := [0.46, 1.0, 1.68, 2.45, 3.32]
const DURATIONS := [0.48, 0.85, 1.31, 1.83, 2.44]
const COLORS := [Color("24dfce"),Color("4095ff"),Color("bd83ff"),Color("ff782e"),Color("fff1b2")]
const MODEL := "res://assets/kart/comet_r/comet_r.glb"
const PRECISION = preload("res://scripts/games/kart_precision_jump.gd")
var shell: Node3D
var body: Node3D
var yoke: Node3D
var wheels: Array[Node3D] = []
var tyres: Array[Node3D] = []
var wings: Array[Node3D] = []
var lamps: Array[Node3D] = []
var deployment := 0.0
var charge := 0.0
var counts := [0,0,0,0,0]
var air_brake := false
var phase := 0.0
var brake_lens: StandardMaterial3D


static func tier(energy: float) -> int:
	var n := 0
	for v in LIMITS:
		if energy >= v:
			n += 1
	return n


static func drift_step(energy: float, dt: float, speed: float, travel: float,
		axis: float, slip: float, alignment: float, grip: float, tune: float) -> float:
	# Positive station progress and a forward-facing car are necessary even at high RPM.
	if speed < 9 or travel < speed*dt*.36 or travel > speed*dt*1.8 or alignment < .57 or slip > .84:
		return move_toward(energy,0,dt*2.35)
	var control := smoothstep(.024,.135,slip)*(1.0-smoothstep(.43,.84,slip))
	var steering := smoothstep(.065,.48,absf(axis))
	var quality := control*(.45+.55*steering)*smoothstep(8,24,speed)
	var amount := quality*clampf(grip,.55,1.15)*clampf(tune,.6,1.6)*1.32
	return clampf(energy + dt*(amount-.08*(1.0-quality)),0,LIMITS[-1])


static func opening(seconds: float, remaining: float) -> float:
	return smoothstep(0,.41,seconds)*smoothstep(.035,.38,remaining)


func mount(game) -> void:
	var kart = game.player
	for i in 5:
		var lamp: Node3D = game.world.get_node_or_null("GridLamp%d" % i)
		if lamp != null:
			lamps.append(lamp)
	if not is_instance_valid(kart.production_vehicle):
		return
	shell = load(MODEL).instantiate()
	shell.name = "CometR"
	shell.rotation.y = PI
	shell.scale = Vector3(.87,.86,.84)
	kart.add_child(shell)
	for anim in shell.find_children("*","AnimationPlayer",true,false):
		anim.free()
	body = shell.find_child("Monocoque",true,false)
	for suffix in ["L","R"]:
		for part in ["Hinge","Spar","Foil"]:
			wings.append(shell.find_child(part+suffix,true,false))
	yoke = shell.find_child("Yoke",true,false)
	if game.selected_kart != "comet":
		# Other fleet cars retain all original panels, steering and running gear.
		shell.find_child("SkinMonocoque",true,false).hide()
		yoke.hide()
		for o in shell.find_children("Corner*","Node3D",true,false):
			o.hide()
		shell.hide()
		return
	kart.production_vehicle.asset_root.hide()
	var panels := shell.find_child("SkinMonocoque",true,false) as MeshInstance3D
	for j in panels.mesh.get_surface_count():
		var material := panels.get_active_material(j) as StandardMaterial3D
		if material and material.resource_name.begins_with("Tail LED"):
			brake_lens = material.duplicate()
			panels.set_surface_override_material(j,brake_lens)
	for tag in ["FL","FR","BL","BR"]:
		wheels.append(shell.find_child("Corner"+tag,true,false))
		tyres.append(shell.find_child("Tyre"+tag,true,false))
	for i in kart.flames.size():
		kart.flames[i].position = Vector3((1 if i else -1)*.187,.32,1.235)
	sync(game,0.0)


func sync(game, dt: float) -> void:
	for i in lamps.size():
		lamps[i].visible = game.countdown > 0 and game.countdown <= 3.5-.56*i
	if not is_instance_valid(shell) or game.paused:
		return
	var kart = game.player
	var remaining := 0.0
	if not game.spatial_flight.is_empty():
		var f: Dictionary = game.spatial_flight
		var prediction := PRECISION.spatial_prediction(kart.position,f.velocity,
			float(f.kicker.flight_gravity),f.landing,100,100)
		remaining = prediction.time
	elif game.airborne and not game.precision_kicker.is_empty():
		remaining = maxf(0.0,2.0*game.vertical_speed/maxf(1,game.current_jump_gravity)+game.air_time)
	deployment = opening(game.air_time,remaining) if game.airborne else 0.0
	if not game.airborne:
		air_brake = false
	shell.visible = not wheels.is_empty() or deployment > 0.0
	if not shell.visible:
		return
	var motion: Vector3 = kart.production_vehicle.body_motion()
	body.rotation = Vector3(-motion.x,0,-motion.y)
	body.position.y = motion.z
	shell.position.y = -kart.road_contact_drop
	for i in 2:
		var s := -1.0 if i==0 else 1.0
		var pivot := wings[i*3]
		pivot.position.y = .723+.19*deployment
		pivot.rotation.y = s*lerpf(-1.56,.05,smoothstep(0,.65,deployment))
		pivot.rotation.z = s*.11*deployment
		wings[i*3+1].position.x = s*(.07+.319*smoothstep(.15,.83,deployment))
		wings[i*3+2].rotation.z = -s*PI*(1.0-smoothstep(.31,1,deployment))
		wings[i*3+2].rotation.x = deployment*(.42 if air_brake else .065*kart.motion_steer*s)
	if wheels.is_empty():
		return
	if brake_lens:
		brake_lens.emission_energy_multiplier = .65+5.0*game.brake_visual_amount
	yoke.global_transform = kart.steering_wheel.global_transform.scaled_local(Vector3.ONE*.77)
	if game.racing:
		phase += game.speed*dt
	for i in wheels.size():
		var radius := .348 if i<2 else .394
		wheels[i].position.y = radius+.155*deployment
		wheels[i].rotation.y = -kart.motion_steer*.43 if i<2 else 0.0
		wheels[i].rotation.z = (-1 if i%2==0 else 1)*deployment*.55
		tyres[i].rotation.x = fposmod(phase/(radius*.86),TAU)
