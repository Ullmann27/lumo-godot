extends SceneTree
## Bot 2: liest den echten Streckenkatalog und die vorhandenen Spiel-Elemente je Strecke (geometry_only).
const CATALOG = preload("res://scripts/games/kart_catalog.gd")
const WORLD = preload("res://scripts/games/kart_world.gd")
const IDEAS = preload("res://scripts/games/kart_strecken/kart_track_ideas.gd")
const LASSO = preload("res://scripts/games/kart_roadside_lasso.gd")
const PASSAGES = preload("res://scripts/games/kart_passages.gd")
const PIECES = preload("res://scripts/games/track_pieces/kart_track_pieces.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var rows: Array = []
	for entry in CATALOG.TRACKS:
		var id: String = str(entry.id)
		var world = WORLD.new()
		root.add_child(world)
		world.build(true, id)
		var action: Dictionary = world.action if world.action is Dictionary else {}
		var counts := {}
		for key in action:
			if action[key] is Array:
				counts[key] = (action[key] as Array).size()
		var pieces: Array = []
		for p in PIECES.pieces_of(world):
			pieces.append(str(p.get("type", "")) + "/" + str(p.get("params", {}).get("kind", "")))
		var plan: Array = IDEAS.plan(world)
		rows.append({"id": id, "name": str(entry.name), "tag": str(entry.get("tag", "")),
			"length_m": snappedf(float(world.length), 0.1), "width_mid": snappedf(float(world.road_width_at(world.length * 0.5)), 0.1),
			"jump": not world.jump.is_empty(), "loop": not world.loop_layout.is_empty(),
			"action": counts, "obstacles": world.action_obstacles.size(), "pieces": pieces,
			"lasso": LASSO.plan(world).size(), "passages": PASSAGES.blocked_ranges(world).size(),
			"tunnel": not world.adventure_tunnel.is_empty(), "children": world.get_child_count(),
			"idea": plan[0] if not plan.is_empty() else {}})
		world.queue_free()
		await process_frame
	print("SURVEY_JSON " + JSON.stringify(rows))
	quit(0)
