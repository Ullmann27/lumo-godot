extends "res://scripts/games/kart_spatial_menu.gd"
## Supplies the same diagnostic as unreadable pixels without asserting a
## headless scene can produce pixels.
var injected_pixel_fault := ""

func preview_pixels_problem() -> String:
	return injected_pixel_fault
