extends RefCounted
## Actual evaluated skin extraction shared by current fleet clearance evidence.
## This object owns no SceneTree, clock, saved report or rendering state.

func sample(kart: Node3D) -> Array:
	var skeleton: Skeleton3D = kart.lumo_animation.actor.skeleton
	var rows: Array = []
	for item in kart.lumo_animation.actor.find_children("*", "MeshInstance3D", true, false):
		var mesh := item as MeshInstance3D
		if mesh.skin == null:
			continue
		var transforms: Array[Transform3D] = []
		var names: Array[String] = []
		for bind in range(mesh.skin.get_bind_count()):
			var bone := mesh.skin.get_bind_bone(bind)
			if bone < 0:
				bone = skeleton.find_bone(mesh.skin.get_bind_name(bind))
			transforms.append(skeleton.get_bone_global_pose(bone) * mesh.skin.get_bind_pose(bind))
			names.append(skeleton.get_bone_name(bone))
		for surface in range(mesh.mesh.get_surface_count()):
			var arrays := mesh.mesh.surface_get_arrays(surface)
			var positions: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var joints: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			var stride: int = joints.size() / positions.size()
			var points: Array = []
			var skin_weights: Array = []
			var tail: Array[bool] = []
			var attached: Array[bool] = []
			var pelvis: Array[bool] = []
			for vertex in range(positions.size()):
				var posed := Vector3.ZERO
				var tail_weight := 0.0
				var pelvis_weight := 0.0
				var base_weight := 0.0
				var distal_weight := 0.0
				var dominant_weight := -1.0
				var dominant_bone := ""
				for influence in range(stride):
					var offset := vertex * stride + influence
					var weight := weights[offset]
					if weight <= 0.0:
						continue
					var joint := joints[offset]
					posed += (transforms[joint] * positions[vertex]) * weight
					if weight > dominant_weight:
						dominant_weight = weight
						dominant_bone = names[joint]
					if names[joint] == "TailBase":
						base_weight += weight
					elif names[joint] in ["Tail1", "Tail2", "Tail3", "TailTip"]:
						distal_weight += weight
					if names[joint].begins_with("Tail"):
						tail_weight += weight
					if names[joint] == "Pelvis":
						pelvis_weight += weight
				var point: Vector3 = kart.to_local(skeleton.to_global(posed))
				points.append([point.x, point.y, point.z])
				skin_weights.append({"tailbase": base_weight, "distal_tail": distal_weight, "dominant_bone": dominant_bone, "dominant_weight": dominant_weight})
				tail.append(tail_weight > 0.5)
				attached.append(tail_weight > 0.05)
				pelvis.append(pelvis_weight > 0.5)
			var selected := {"full_faces": [], "tail_faces": [], "pelvis_faces": [], "body_faces": []}
			var remap := {}
			var vertices: Array = []
			var vertex_weights: Array = []
			for offset in range(0, indices.size(), 3):
				var face := [indices[offset], indices[offset + 1], indices[offset + 2]]
				var include_tail: bool = tail[face[0]] or tail[face[1]] or tail[face[2]]
				var include_pelvis: bool = pelvis[face[0]] or pelvis[face[1]] or pelvis[face[2]]
				var include_body: bool = not attached[face[0]] and not attached[face[1]] and not attached[face[2]]
				var compact_face: Array = []
				for index in face:
					if not remap.has(index):
						remap[index] = vertices.size()
						vertices.append(points[index])
						vertex_weights.append(skin_weights[index])
					compact_face.append(remap[index])
				# Hull clearance must also include anatomical transition faces.
				# The tail/body subsets remain separate for the self-contact test.
				selected.full_faces.append(compact_face)
				if include_tail:
					selected.tail_faces.append(compact_face)
				if include_pelvis:
					selected.pelvis_faces.append(compact_face)
				if include_body:
					selected.body_faces.append(compact_face)
			if not vertices.is_empty():
				rows.append({"vertices": vertices, "vertex_weights": vertex_weights, "mesh": mesh.name, "tail_faces": selected.tail_faces,
					"pelvis_faces": selected.pelvis_faces, "body_faces": selected.body_faces,
					"full_faces": selected.full_faces, "source_triangle_count": indices.size() / 3,
					"surface": surface})
	return rows
