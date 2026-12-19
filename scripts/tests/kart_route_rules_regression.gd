extends SceneTree

const FORK = preload("res://scripts/games/kart_fork.gd")
const CRAFT = preload("res://scripts/games/kart_rival_racecraft.gd")
const RULES = preload("res://scripts/games/kart_items/kart_race_rules.gd")
const CATALOG = preload("res://scripts/games/kart_catalog.gd")
const ITEM = preload("res://scripts/games/kart_items/kart_item_runtime.gd")
const PRECISION = preload("res://scripts/games/kart_precision_jump.gd")
var checks := 0
var failed := 0

class Road extends Node3D:
	var length := 1000.0
	func road_width_at(_d: float) -> float:
		return 16.0
	func position_at(d: float,lateral: float) -> Vector3:
		return Vector3(lateral,0,-d)


func verify(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		push_error(label)
		failed += 1


func _initialize() -> void:
	var road := Road.new()
	FORK.create(road,{"id":"apex_lagune","precision_jump":{"take_off":407.25}})
	var edge: Dictionary = road.get_meta(FORK.KEY)
	verify(edge.length > edge.end-edge.start,"Physical length independent of race station")
	verify(is_equal_approx(FORK.advance(edge,edge.start,edge.length),edge.end),"Arc endpoint")
	var item := ITEM.new()
	item.route_world = road
	item.track_length = road.length
	var shot := {"progress":380.0,"lateral":FORK.aim(road,edge,380),"kind":"homing","owner":0,"age":1}
	for i in 45:
		var old: float = shot.lateral
		shot.lateral -= 0.1
		FORK.advance_item(road,shot,old,1.0)
		verify(FORK.on_branch(road,shot.progress,shot.lateral),"Solid divider")
	var split: float = edge.start+FORK.TAPER
	shot.progress = split
	shot.lateral = 8.5
	verify(item._first_contact(shot,[{"key":1,"progress":split,"lateral":7.5}]).is_empty(),"No hit through divider")
	verify(not item._first_contact(shot,[{"key":1,"progress":split,"lateral":9.5}]).is_empty(),"Same deck hit")
	var contact := PRECISION.spatial_prediction(Vector3(0,0.00005,0),Vector3.DOWN*14,18,Transform3D.IDENTITY,5,15)
	verify(contact.time>0 and contact.time<0.00001 and contact.reachable,"Substep contact at landing")
	var seen := {}
	for driver in CATALOG.DRIVERS:
		verify(CRAFT.DRIVERS.has(driver.id),driver.name)
		seen[str(CRAFT.DRIVERS[driver.id])] = true
	verify(seen.size()==10,"Distinct driver profiles")
	for difficulty in CATALOG.DIFFICULTIES:
		for gap in [-150,0,50,150,300]:
			var child := RULES.player_catch_up(gap,difficulty.id)
			var rival := RULES.rival_rubber_band(gap,difficulty.id)
			print("Gap ",difficulty.id," ",gap," player=",child," rival=",rival)
			verify(child>=1 and rival<=1 and (gap>0 or (child==1 and rival==1)), "Catch-up bounds")
	item.free()
	road.free()
	print("ROUTE_RULES checks=",checks," failures=",failed)
	quit(0 if failed==0 else 1)
