extends RefCounted
## Original closed circuit. A single measured centreline feeds asphalt, kerbs,
## marshal stations, starting grid, progress, AI previews and the minimap.
const ID := "port_azur_gp"
const MENU := {"id": ID, "name": "Port Azur GP", "tag": "FORMEL · 3 SEKTOREN",
	"color": Color("1cd7ce"), "description": "Vom Boxenkomplex über die Kuppe, durch die Hafenschikane und zurück zur Zielgeraden."}
const WIDTH := 15.0
const WHITE := Color("f6f2e5")
const INK := Color("172337")
const TEAL := Color("049eaa")
const RED := Color("e44222")
const STEEL := Color("78838d")
const SAND := Color("d3b792")
const FONT = preload("res://assets/fonts/BarlowSemiCondensed-ExtraBoldItalic.ttf")
# Control polygon in metres. Cutting both corners around each control point
# gives tangent continuous quadratic turns with long straight braking zones.
const LINE := [
	Vector3(0,3,0), Vector3(0,3,-345), Vector3(194,4,-345),
	Vector3(196,6,-151), Vector3(350,11,-145), Vector3(395,16,-383),
	Vector3(750,23,-388), Vector3(815,20,-248), Vector3(715,17,-141),
	Vector3(826,11,12), Vector3(828,6,304), Vector3(677,4,383),
	Vector3(518,3,316), Vector3(513,3,144), Vector3(383,3,145),
	Vector3(370,3,386), Vector3(239,3,388), Vector3(193,3,295),
	Vector3(0,3,295)
]
const RADII := [56,76,74,60,65,112,92,68,64,100,115,98,68,51,53,60,46,42,86]


static func definition() -> Dictionary:
	return {"id": ID, "name": MENU.name, "subtitle": MENU.description, "seed": 27007,
		"accent": TEAL, "asphalt": Color("343a44"), "sky": Color("588ab7"),
		"horizon": Color("f4d5b6"), "sun": Color("fff0d6"), "fog": Color("a3bacc"),
		"ground": Color("517352"), "road_width_m": WIDTH, "points": PackedVector3Array(LINE),
		"course_revision": "azur-01"}


static func curve() -> Curve3D:
	var path := Curve3D.new()
	path.bake_interval = 0.6
	path.add_point(LINE[0])
	for i in range(1, LINE.size()):
		var p: Vector3 = LINE[i]
		var before := p.direction_to(LINE[i-1]) * float(RADII[i])
		var after := p.direction_to(LINE[(i+1)%LINE.size()]) * float(RADII[i])
		path.add_point(p+before, before*0.1, -before*(2.0/3.0))
		path.add_point(p+after, -after*(2.0/3.0), after*0.1)
	path.add_point(LINE[0])
	return path


static func _sign(w, d: float, x: float, y: float, title: String, height: float) -> void:
	var label := Label3D.new()
	label.text = title
	label.font = FONT
	label.font_size = 92
	label.pixel_size = height / 92.0
	label.outline_size = 0
	label.modulate = WHITE
	label.visibility_range_end = 210.0
	label.transform = Transform3D(w.frame(d), w.position_at(d,x) + Vector3.UP*y)
	w.add_child(label)


static func _box(w, d: float, x: float, y: float, size: Vector3, color: Color, glow := false) -> void:
	var b: Basis = w.frame(d)
	w._prop("box", w.position_at(d,x)+b.y*y, size, color, b, glow)


static func _pit(w) -> void:
	# Separate service apron behind a concrete pit wall. All decorations are outside contact width.
	_box(w,25,16,-0.17,Vector3(17,0.3,207),Color("555963"))
	for j in range(19):
		var d := -68.0+10*j
		var tint := [TEAL,RED,INK][j%3] as Color
		_box(w,d,22,4.2,Vector3(8,8.5,9.98),WHITE)
		_box(w,d,17.92,2.1,Vector3(0.35,4.2,8.8),INK)
		_box(w,d,17.53,4.52,Vector3(1.45,0.42,10),tint)
		_box(w,d,17.75,6.52,Vector3(0.7,2.75,9.8),Color("2d4d62"))
		_box(w,d,21.5,8.66,Vector3(11.9,0.4,10),INK)
		_box(w,d,12.5,0.025,Vector3(0.16,0.04,9.98),WHITE)
		_box(w,d,8.05,0.66,Vector3(0.6,1.3,10),WHITE)
		_box(w,d,7.71,0.82,Vector3(0.04,0.88,9.86),tint)
		for k in range(9):
			_box(w,d,-12.0-k,0.4+k*0.54,Vector3(1.06,1.1+k*.54,10),STEEL)
			for index in range(8):
				_box(w,d+index*1.14-4,-12.0-k,1.38+k*.54,Vector3(.55,.89,.73),
					[TEAL,WHITE,INK,RED][posmod(index+2*j+k,4)])
		_box(w,d,-20,5,Vector3(.55,10,.66),INK)
		_box(w,d,-16,10.05,Vector3(12,.22,10),INK)
		_box(w,d,-10,10.04,Vector3(.16,.31,9.98),TEAL)
		for strip in range(3):
			_box(w,d,17.29,5.44+strip*1.05,Vector3(.14,.08,9.97),STEEL)
		for k in range(5):
			_box(w,d+k*1.93-3.85,17.32,6.53,Vector3(.17,2.7,.095),INK)
		_box(w,d,17.62,3.98,Vector3(.09,.078,8.65),WHITE,true)
		_box(w,d,-10.07,8.87,Vector3(.14,.09,9.9),WHITE,true)
		_box(w,d,-10.07,9.42,Vector3(.29,.98,9.91),INK)
		_box(w,d,-10.06,9.99,Vector3(.33,.085,9.95),RED if j%2 else WHITE)
		if j%2==0:
			_box(w,d,17.1,10.5,Vector3(.09,3.8,.09),STEEL)
			_box(w,d,18.3,11.86,Vector3(2.4,1.13,.08),tint)
	for j in range(11):
		var d := 30.0-float(j)*6.0
		var x := 3.2 if j%2 else -3.2
		_box(w,d,x,0.033,Vector3(2.98,.026,.13),WHITE)
		for s in [-1,1]:
			_box(w,d-.67,x+s*1.43,.032,Vector3(.12,.024,1.34),WHITE)
	for i in range(32):
		for j in range(3):
			_box(w,32.0+j*.46,(i-15.5)*.46,.032,Vector3(.46,.018,.46),WHITE if (j+i)%2 else INK)
	for d in [44.0, w.length/3, w.length*2/3]:
		for side in [-1,1]:
			_box(w,d,side*9.1,3.73,Vector3(.5,8,.6),INK)
		_box(w,d,0,7.4,Vector3(19,1.98,.9),INK)
		_box(w,d,0,6.43,Vector3(19,.09,1),TEAL,true)
		_sign(w,d-.48,0,7.40,"PORT AZUR     /     GRAND PRIX" if d==44 else "SECTOR    0%d" % (roundi(3*d/w.length)+1),1.37)
	_box(w,44,0,5.75,Vector3(4.4,1.28,.6),INK)
	for i in range(5):
		var lens := MeshInstance3D.new()
		lens.name = "GridLamp%d" % i
		var bulb := SphereMesh.new()
		bulb.radius = .29
		bulb.height = .58
		bulb.radial_segments = 12
		bulb.rings = 6
		lens.mesh = bulb
		lens.material_override = w._material(RED,true)
		lens.position = w.position_at(43.65,(i-2)*.78)+Vector3.UP*5.73
		w.add_child(lens)


static func build(w, geometry_only: bool) -> void:
	w.action = {"pads":[],"gates":[],"kickers":[],"dives":[],"edges":[]}
	var asphalt := ShaderMaterial.new()
	asphalt.shader = preload("res://assets/shaders/kart_asphalt.gdshader")
	asphalt.set_shader_parameter("road_tint",w.definition.asphalt)
	asphalt.set_shader_parameter("surface_grit",0.0 if w.low_detail else .62)
	asphalt.set_shader_parameter("edge_energy",0.0)
	w.road = w._ribbon("CircuitAsphalt",-7.5,7.5,0.0,asphalt)
	if geometry_only:
		return
	w._lighting()
	for node in w.get_children():
		if node is WorldEnvironment:
			node.environment.tonemap_exposure = .79
			node.environment.fog_density = .00135
			node.environment.ambient_light_energy = .31
		elif node is DirectionalLight3D:
			node.rotation_degrees = Vector3(-42,37,0) if node.shadow_enabled else Vector3(-19,-127,0)
			node.light_color = Color("ffe6cc") if node.shadow_enabled else Color("afcee7")
	var grass: Material = w._material(Color("61854d"))
	w._ribbon("Runoff",-24,24,-.097,grass)
	w._prop("box",Vector3(405,-1,0),Vector3(2500,1.8,2500),Color("628451"))
	for side in [-1,1]:
		w._ribbon("WhiteLine",7.23*side,7.4*side,.019,w._material(WHITE))
		w._ribbon("Apron",7.5*side,9.5*side,-.04,w._material(Color("28878b")))
	var count := ceili(w.length/2.5)
	var step: float = w.length/count
	var previous := 0.0
	var last_board := -130.0
	for i in count:
		var d := (i+.5)*step
		var turn: float = w.forward(d).signed_angle_to(w.forward(d+8),Vector3.UP)
		for side in [-1,1]:
			if absf(turn)>.03:
				_box(w,d,side*7.58,.032,Vector3(.99,.058,step+.026),RED if i%2 else WHITE)
			_box(w,d,side*8.15,.42,Vector3(.43,.88,step+.22),WHITE if i%8<6 else TEAL)
			if i%2==0:
				_box(w,d,side*8.23,1.22,Vector3(.09,1.86,.1),STEEL)
			if i%19==0:
				_box(w,d,side*8.1,.94,Vector3(.59,.12,1.18),TEAL,true)
		if absf(turn)>.073 and absf(previous)<=.073 and d-last_board>120:
			last_board=d
			for metres in [100,50]:
				_box(w,d-metres,signf(turn)*9.4,2.18,Vector3(2.12,1.45,.24),INK)
				_sign(w,d-metres-.15,signf(turn)*9.4,2.18,str(metres),1.14)
		previous=turn
		if i%10==0 and d>162 and d<w.length-104:
			for s in [-1,1]:
				var pos: Vector3 = w.position_at(d,s*(17+3*sin(i)))
				if not w._near_road(pos,10):
					w._prop("cylinder",pos+Vector3.UP*1.8,Vector3(.29,4,.29),Color("6b4832"))
					w._prop("rock",pos+Vector3.UP*4.8,Vector3(3.2,5.7,3.2),Color("20553f"))
	_pit(w)
	for i in range(32):
		var d: float = 99.0+i*(w.length/32)
		var side := 1.0 if i%2 else -1.0
		_box(w,d,side*10.4,6.5,Vector3(.27,13,.27),STEEL)
		_box(w,d,side*9.65,12.86,Vector3(2,.27,2.7),INK)
		_box(w,d,side*9.46,12.68,Vector3(1.44,.09,2.4),WHITE,true)
	for i in 58:
		var t := TAU*i/58
		w._prop("rock",Vector3(410+930*cos(t),-21,890*sin(t)),Vector3(255,154+94*cos(t*7),235),Color("728193"))
	w._flush_instances()
