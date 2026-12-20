extends SceneTree
const VEHICLE := preload("res://scripts/games/kart_production_vehicle.gd")
const FLEET := preload("res://scripts/games/kart_fleet.gd")
var failures := []
func _initialize() -> void:
	call_deferred("_test")


func _test() -> void:
	var count := 0
	var tyres := 0
	for id in FLEET.ids():
		var car := VEHICLE.new()
		root.add_child(car)
		if not car.build(id,{},FLEET.entry(id).look,true):
			failures.append(id+" build")
			continue
		var hubs := car.wheel_pivots.map(func(p): return p.position)
		for index in 4:
			var wheel = car.wheel_rotors[index].get_child(0)
			var materials := []
			for surface in wheel.mesh.get_surface_count():
				var material = wheel.mesh.surface_get_material(surface)
				materials.append(material.resource_name)
				if material.resource_name=="Endurance 350":
					tyres+=1
			if id == "glider" and index == 0:
				print("TREAD ", materials)
		for level in [0,1,2,1,0]:
			car.set_lod(level)
			if car.stock_close_mesh.visible != (level==0):
				failures.append(id+" panels")
			for angle in [-1.0,0.0,1.0]:
				car.apply_motion(.85,angle)
				for i in 4:
					var pivot = car.wheel_pivots[i]
					if not pivot.position.is_equal_approx(hubs[i]) or not is_equal_approx(pivot.position.y,.35):
						failures.append(id+" pivot")
					var expected: float = -angle*.34 if pivot.get_meta("front") else 0
					if not is_equal_approx(pivot.rotation.y,expected):
						failures.append(id+" steering")
				count += 1
		car.free()
	print("BODY AND WHEELS ",count," poses, ",tyres," tyres, errors ",failures.slice(0,5))
	quit(0 if failures.is_empty() and tyres==4*FLEET.ids().size() else 1)
