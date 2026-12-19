extends Node3D
## Training-only observation roads. Entrance and exit are on the original
## surface. The ramp rises before it crosses the shoulder and its railing.
const IDEAS = preload("res://scripts/games/kart_strecken/kart_track_ideas.gd")
const ENV = preload("res://scripts/games/kart_reference_environment.gd")
const KIT = preload("res://scripts/games/kart_valley.gd")
const SPOTS := {
	"tiefenrausch":["Verladehof","Passblick","Werkstatt",0.02,1],
	"apex_lagune":["Hafen","Bootssteg","Küstenweg",0.17,-1],
	"sonnenhafen":["Fischmarkt","Leuchtfeuer","Kai",0.40,1],
	"zauberwald":["Wurzelweg","Baumhaus","Pilzgarten",0.45,-1],
	"bergwelt":["Aufwind","Wolkenblick","Schwebestadt",0.35,1],
	"holo_city":["Metro","Hochbahn","Neonbogen",0.45,-1],
	"crystal_canyon":["Kristallweg","Echowand","Smaragdtal",0.5,1],
	"jungle_temple":["Ruinenweg","Tempeltor","Lianenpfad",0.69,-1],
	"candy_cloud":["Zuckerweg","Brauseblick","Wolkensteg",0.4,1],
	"volcano_night":["Basaltweg","Kraterblick","Lavakehre",0.25,-1],
	"winter_sprint":["Schneerand","Eisblick","Pistenweg",0.7,1],
	"galaxy_ringway":["Außenring","Sternentor","Mondbahn",0.55,-1],
	"desert_drift":["Dünenpfad","Oasenblick","Sandbogen",0.58,1],
	"learning_lab":["Farbstreifen","Funkelwarte","Lichtweg",0.52,-1],
	"jungle_emerald_3600":["Grotte","Kronenblick","Flussweg",0.62,1],
	"riesengarten_2400":["Gartenschlauch","Gießkanne","Blütenweg",0.45,-1],
	"windwerk_3000":["Windweiche","Turbinenblick","Talweg",0.48,1],
	"vulkanexpress_3100":["Basaltbogen","Zugblick","Lavaring",0.41,-1],
	"wolkensturm_3300":["Windschutz","Holobrücke","Wolkenweg",0.59,1],
	"kristallflut_2800":["Wasserweg","Kristallblick","Tauchtunnel",0.44,-1],
	"sternwarte_2700":["Gratweg","Sternenblick","Observatorium",0.66,1],
	"dino_schlucht":["Hochebene","Schädelblick","Flussufer",0.31,-1],
	"portal_expedition_qa":["Portalpark","Raumstation","Ozeanweg",0.18,1]
}
const SPAN := 184.0
const HALF := 2.85
var start := 0.0
var side := 1.0
var width := 0.0
var station := -1
var entered := false
var arc := PackedFloat32Array([0.0])


func centre(d: float) -> float:
	var margin := minf(d-start,start+SPAN-d)
	return side*(width+smoothstep(20,68,margin)*9.0)


func rise(d: float) -> float:
	return 7.0*smoothstep(0,43,minf(d-start,start+SPAN-d))


func point(world,d: float) -> Vector3:
	return world.position_at(d,centre(d))+Vector3.UP*(rise(d)+0.06)


func build(world, color: Color) -> void:
	var spec: Array = SPOTS[world.track_id]
	name = "Erkundung"
	side = spec[4]
	start = IDEAS.free_start(world.length*spec[3],SPAN,0,world.length,IDEAS.blocked_ranges(world))
	if world.track_id == "tiefenrausch":
		start = 48.0
	elif world.track_id == "apex_lagune":
		start = 125.0
	width = clampf(world.road_width_at(start)*0.5-3.1,3.8,5.1)
	var deck := ENV._new_surface()
	var rail := ENV._new_surface()
	var p := point(world,start)
	for i in int(SPAN):
		var d := start+i
		var q := point(world,d+1)
		var a: Vector3 = world.frame(d).x*HALF
		var b: Vector3 = world.frame(d+1).x*HALF
		ENV._quad(deck,p-a,p+a,q+b,q-b,Vector3.UP)
		for edge in [-1,1]:
			var l: Vector3 = p+a*edge
			var r: Vector3 = q+b*edge
			ENV._quad(rail,l,l+Vector3.UP*0.65,r+Vector3.UP*0.65,r,world.frame(d).x*edge)
		arc.append(arc[-1]+q.distance_to(p))
		p=q
	ENV._mesh(self,"Aussichtsweg",deck,ENV._material(Color("38637b")),true)
	ENV._mesh(self,"Rand",rail,ENV._material(color))
	for i in 3:
		var d := start+float([4,86,138][i])
		var stop := Node3D.new()
		stop.transform = Transform3D(world.frame(d),point(world,d))
		add_child(stop)
		for edge in [-1,1]:
			KIT.part(stop,Vector3(edge*3,2.9,0),Vector3(0.23,5.8,0.28),color)
		KIT.part(stop,Vector3(0,5.5,0),Vector3(6.7,1.45,0.35),Color("0c2841"))
		var label := Label3D.new()
		label.text = spec[i]
		label.font_size = 60
		label.pixel_size = 0.012
		label.position = Vector3(0,5.46,0.22)
		stop.add_child(label)
		if i==2 and world.track_id=="tiefenrausch":
			KIT.part(stop,Vector3(0,6,-3),Vector3(8,0.45,9),KIT.RED)
			for edge in [-1,1]:
				KIT.part(stop,Vector3(3.2*edge,1,-4),Vector3(0.6,2,4),KIT.BRASS)


func active(d: float) -> bool:
	return d>=start and d<start+SPAN


func constrain(game, before: Vector3) -> bool:
	var road: Dictionary = game.world.sample_road(game.player.position,game.previous_road_distance)
	var d: float = road.distance
	if not active(d):
		entered = false
		station = -1
		return false
	var prior: Dictionary = game.world.sample_road(before,game.previous_road_distance)
	if not active(prior.distance):
		entered = absf(prior.lateral-centre(d))<HALF
	if not entered:
		return false
	var x := centre(d)
	var error: float = road.lateral-x
	if absf(error)>HALF-0.8:
		game.player.position += road.basis.x*(clampf(error,0.8-HALF,HALF-0.8)-error)
		game.physical_velocity = game.physical_velocity.slide(road.basis.x)
	var area := 0 if d<start+68 else 1 if d<start+131 else 2
	if station != area:
		game.message.text = SPOTS[game.track_id][area]
		station = area
	return true
