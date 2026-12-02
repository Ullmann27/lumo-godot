extends SceneTree
## The actual Kart catalog draw, not the presentation's cycling icons.
const Catalog = preload("res://scripts/games/kart_items/kart_item_catalog.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var game = load("res://scenes/games/kart_island.tscn").instantiate()
	var triples := 0
	var illegal := 0
	var repeat_pairs := 0
	var seen: Dictionary = {}
	var random_drift := false
	for place in range(1,7):
		var expected_rng := RandomNumberGenerator.new()
		game.rng.seed = 634043 + place
		expected_rng.seed = game.rng.seed
		var last := ""
		var previous := ""
		var odds := Catalog.odds(place,true)
		for _i in range(1000):
			var item: String = game._roll_catalog_item(place)
			expected_rng.randf()
			random_drift = random_drift or (game.rng.state != expected_rng.state)
			if not odds.has(item) or float(odds[item])<=0.0:
				illegal += 1
			if item==last:
				repeat_pairs += 1
				if last==previous:
					triples += 1
			seen[item]=true
			previous=last
			last=item
	game.free()
	var ok := triples==0 and illegal==0 and repeat_pairs>0 and seen.size()>=10 and not random_drift
	print("[KartCatalogVariety] ",{"pass":ok,"draws":6000,"pairs":repeat_pairs,"triples":triples,"illegal":illegal,
		"unique":seen.size(),"extra_rng":random_drift})
	quit(0 if ok else 1)
