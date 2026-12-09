extends RefCounted
## Bot 2: „gute“ und „schlechte“ Fahrlinie je Strecken-Idee (für Regel- und Live-Test).

static func away(hazard: float, half: float) -> float:
	return hazard - 3.2 if hazard > 0.0 else hazard + 3.2


## Linie je Idee. good=true: Belohnung/Ausweichen, sonst Nachteil/keine Belohnung.
static func line(rt, kind: String, good: bool, state: Dictionary, t: float, lap: int, x: float) -> float:
	var h: float = float(rt.idea.half)
	match kind:
		"leuchtturm":
			var beam: float = sin(TAU * (t + rt._phase(4.0)) / 4.0) * 0.7 * h
			return beam if good else (beam - 3.6 if beam > 0.0 else beam + 3.6)
		"gluehwuermchen":
			var i: int = clampi(int(state.get("chain", 0)), 0, 4)
			return rt._orb_lateral(i, lap, h) if good else -rt._orb_lateral(i, lap, h) + (0.0 if i < 4 else 3.0)
		"wasserfall":
			var gate: int = clampi(ceili((x - 15.6) / 40.0), 0, 2)
			var open_lane: int = rt._open_lane(gate, lap)
			return float(open_lane) * 0.66 * h if good else float(1 if open_lane != 1 else -1) * 0.66 * h
		"neon_code":
			var gate: int = clampi(ceili((x - 15.6) / 40.0), 0, 2)
			var need: int = rt._pick(4, lap, gate)
			return float(need) * 0.66 * h if good else float(1 if need != 1 else -1) * 0.66 * h
		"kristall_echo":
			return 0.8 * h if good else 0.0
		"tempelpendel":
			var p: float = rt.pendulum_lateral(t, h)
			return away(p, h) if good else p
		"kaugummi_brause":
			return 0.7 * h if good else -0.7 * h
		"geysir_folge":
			var i: int = clampi(ceili((x - 15.6) / 30.0), 0, 2)
			var g: float = [-0.6, 0.0, 0.6][i] * h
			return away(g, h) if good else g
		"tiefschnee":
			var groomed: float = rt.groomed_lateral(lap, h)
			return groomed if good else -groomed
		"schwerkraft":
			var well: float = rt.well_lateral(lap, h)
			return well if good else -well
		"sandwirbel":
			var w: float = rt.whirl_lateral(t, h)
			return away(w, h) if good else w
		"schalter":
			if x < 14.0:
				return rt.button_lateral(lap, h) if good else -rt.button_lateral(lap, h)
			return 0.0
		"kronenbruecke":
			return 0.0 if good else 0.9 * h
		"giesskanne":
			var d: float = float(rt.drop_state(t, h).lateral)
			return away(d, h) if good else d
		"turbinen_sog":
			var band: float = (0.5 if floori(maxf(x, 0.0) / 70.0) % 2 == 0 else -0.5) * h
			return band if good else -band
		"lavazug":
			return 0.6 * h if good else -0.6 * h
		"blitzableiter":
			var j: int = clampi(ceili((x - 15.6) / 45.0), 0, 2)
			return (-0.5 if j % 2 == 0 else 0.5) * h
		"gezeiten":
			return -0.7 * h if good else 0.7 * h
		"sternschnuppen":
			var k: int = clampi(ceili((x - 15.6) / 35.0), 0, 2)
			var s: float = rt.star_lateral(k, lap, h)
			return s if good else away(s, h)
		"ueberholhilfe":
			return 0.0
		"lorenkreuzung":
			var lore: Dictionary = rt.lore_state(t, h)
			return 0.0 if good else float(lore.lateral)
		"langhals":
			return 0.4 * h
	return 0.0


