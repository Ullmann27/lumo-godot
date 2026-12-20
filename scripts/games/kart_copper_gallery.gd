extends RefCounted
## Industrial gallery on the existing physical bypass. Stationing comes from
## the alternate edge. No extra colliders, projected path or invisible bridge.
const FORK := preload("res://scripts/games/kart_fork.gd")
const COPPER := Color("bd5929")
const STEEL := Color("303947")
const ORE := Color("584039")
const LED := Color("ffae4b")


static func build(world) -> void:
	if not world.has_meta(FORK.KEY):
		return
	var edge: Dictionary = world.get_meta(FORK.KEY)
	var first: float = edge.start + 77
	var last: float = edge.end - 77
	var groups := {"beam": [], "light": [], "rock": []}
	for i in 20:
		var d := lerpf(first,last,i/19.0)
		var p := FORK.point(world,edge,d)
		var axis := p.direction_to(FORK.point(world,edge,d+0.25))
		var b := Basis.looking_at(axis,Vector3.UP)
		for s in [-1,1]:
			var x: float = s*4.68
			groups.beam.append([Transform3D(b.scaled_local(Vector3(.45,7.8,.4)),p+b*Vector3(x,3.8,0)),STEEL])
			groups.beam.append([Transform3D(b.scaled_local(Vector3(.32,.54,6.6)),p+b*Vector3(x,4.84,0)),COPPER])
			groups.light.append([Transform3D(b.scaled_local(Vector3(.18,.16,4.8)),p+b*Vector3(x,.75,0)),LED])
			if s==1:
				groups.rock.append([Transform3D(b.scaled_local(Vector3(7,11+3*sin(i),10)),p+b*Vector3(8.7,3,0)),ORE])
			else:
				groups.beam.append([Transform3D(b.scaled_local(Vector3(.18,.4,6.65)),p+b*Vector3(x,1.3,0)),STEEL])
		groups.beam.append([Transform3D(b.scaled_local(Vector3(10.3,.77,.55)),p+b.y*7.7),COPPER])
		groups.rock.append([Transform3D(b.scaled_local(Vector3(13.5,4.6,11)),p+b.y*10.4),ORE])
		groups.light.append([Transform3D(b.scaled_local(Vector3(4.5,.1,.25)),p+b.y*7.3),LED])
		if i==0:
			groups.beam.append([Transform3D(b.scaled_local(Vector3(9.8,1.82,.38)),p+b.y*7),STEEL])
			var title := Label3D.new()
			title.text = "KUPFERMINE    /    02"
			title.font = preload("res://assets/fonts/BarlowSemiCondensed-ExtraBoldItalic.ttf")
			title.modulate = LED
			title.font_size = 92
			title.pixel_size = .012
			title.outline_size = 0
			title.transform = Transform3D(b,p+b.y*7+b.z*.42)
			world.add_child(title)
	for key in groups:
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.use_colors = true
		batch.mesh = world._shape("rock" if key=="rock" else "box")
		batch.instance_count = groups[key].size()
		for i in batch.instance_count:
			batch.set_instance_transform(i,groups[key][i][0])
			batch.set_instance_color(i,groups[key][i][1])
		var node := MultiMeshInstance3D.new()
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.vertex_color_is_srgb = true
		if key=="light":
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		node.multimesh = batch
		node.material_override = mat
		node.name = "CopperMine_"+key
		node.visibility_range_end = 210.0
		world.add_child(node)
