extends SceneTree
const COURSES = preload("res://scripts/games/kart_reference_courses.gd")
var failures: Array[String] = []
func _initialize() -> void:
	var data: Dictionary = COURSES.plan("apex_lagune")
	var curve: Curve3D = data.curve
	var start: float = data.segment_ends[5]
	var finish: float = data.segment_ends[6]
	var peak: float = 0.0
	var steering: float = 0.0
	var signs: Array[int] = []
	var clearance: float = INF
	for index in range(2,int(finish-start)-2):
		var d: float = start+index
		var a: Vector3 = curve.sample_baked(d-1.0)
		var b: Vector3 = curve.sample_baked(d)
		var next: Vector3 = curve.sample_baked(d+1.0)
		var ab := Vector2(b.x-a.x,b.z-a.z)
		var bc := Vector2(next.x-b.x,next.z-b.z)
		var angle: float = ab.angle_to(bc)
		var curvature: float = angle/maxf(0.01,(ab.length()+bc.length())*0.5)
		peak=maxf(peak,absf(curvature))
		steering+=absf(angle)
		if absf(curvature)>0.001:
			var value: int = 1 if curvature>0.0 else -1
			if signs.is_empty() or signs[-1]!=value:
				signs.append(value)
		if index%4==0:
			for other in range(0,int(data.length),6):
				if float(other)>start-50.0 and float(other)<finish+50.0:
					continue
				clearance=minf(clearance,b.distance_to(curve.sample_baked(other)))
	_check(signs.size()>=3,"The coastal road requires actual alternating steering before the bridge approach.")
	_check(peak>1.0/100.0 and peak<1.0/45.0,"The coastal S is pronounced but keeps a suitable arcade radius.")
	_check(rad_to_deg(steering)>50.0 and rad_to_deg(steering)<90.0,"The S has useful steering work without becoming another hairpin.")
	_check(clearance>35.0,"The displaced coast keeps separation from remote road sections.")
	_check(curve.sample_baked(0.0).distance_to(curve.sample_baked(data.length))<0.01,"Apex remains a closed continuous lap.")
	_check(str(data.revision)=="20261129-r3","The actual Apex geometry carries its own new revision.")
	_check(str(COURSES.definition("apex_lagune").track_revision)==str(data.revision),"Catalog and physical course share the same Apex revision.")
	_check(str(COURSES.plan("tiefenrausch").revision)=="20261129-r2","The unchanged mine retains its existing course revision.")
	_check(str(COURSES.definition("tiefenrausch").track_revision)=="20261129-r2","The mine's catalog revision is retained.")
	print("[CoastalGeometry] "+JSON.stringify({"passed":failures.is_empty(),"failures":failures,
		"revision":data.revision,"minimum_radius_m":1.0/peak,"turn_signs":signs,
		"total_steering_degrees":rad_to_deg(steering),"remote_centerline_clearance_m":clearance,
		"scope":"actual authoritative 3D curve; controlled driving and rendered review remain separate"}))
	quit(0 if failures.is_empty() else 1)
func _check(ok: bool, detail: String) -> void:
	if not ok:
		failures.append(detail)
