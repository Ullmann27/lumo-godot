extends SceneTree
const BONUS = preload("res://scripts/games/kart_sky_bonus.gd")

func _initialize() -> void:
	var ok := BONUS.qualifies("bergwelt", "training", 1000, 1800, -2.8, 20, false)
	ok = ok and not BONUS.qualifies("bergwelt", "race", 1000, 800, -2.8, 20, false)
	ok = ok and not BONUS.qualifies("bergwelt", "training", 1000, 800, 2.8, 20, false)
	ok = ok and not BONUS.qualifies("bergwelt", "training", 1000, 800, -2.8, 20, true)
	ok = ok and not BONUS.qualifies("bergwelt", "training", 1000, 800, -2.8, -2, false)
	ok = ok and not BONUS.qualifies("bergwelt", "training", 1000, 770, -2.8, 20, false)
	quit(0 if ok else 1)
