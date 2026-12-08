extends RefCounted
## Reproduzierbarer Renn-Seed (Bot 3, Rennregeln). Ein Rennen hat genau einen
## Seed; jedes Teilsystem leitet daraus einen eigenen Teil-Seed ab, damit die
## Reihenfolge von RNG-Aufrufen (KI, Items, Effekte) die Portal-Ereignisse nie
## verschiebt. Zeitfahren nutzt immer denselben festen Ereignisplan, damit
## Bestzeiten vergleichbar bleiben.
const REVISION := "seed-v1"
const PORTAL_PLAN = preload("res://scripts/games/kart_portal/portal_event_plan.gd")
const DOMAINS := ["portal-events", "ai-routes", "ai-skill", "items", "grid"]


## Neuer Seed für ein normales Rennen (nicht negativ, 62 Bit).
static func new_race_seed(rng: RandomNumberGenerator) -> int:
	return (int(rng.randi()) << 30) ^ int(rng.randi())


## Deterministischer Teil-Seed. Gleicher Renn-Seed + Domäne = gleicher Wert,
## auf jedem Gerät und unabhängig vom Leistungsprofil.
static func sub_seed(race_seed: int, domain: String) -> int:
	var digest: PackedByteArray = ("%s|%d|%s" % [REVISION, race_seed, domain]).sha256_buffer()
	var value := 0
	for i in 7:
		value = (value << 8) | int(digest[i])
	return value  # 56 Bit, immer >= 0


## Seed, den der Portal-Ereignisplan (Bot 1) bekommt. Zeitfahren: fest.
static func portal_event_seed(race_seed: int, mode: String) -> int:
	if mode == "time_trial":
		return PORTAL_PLAN.TIME_TRIAL_SEED
	return sub_seed(race_seed, "portal-events")


## Wird mit dem Lauf gespeichert (Spielstand, Testprotokoll); nie der RNG-Zustand.
static func descriptor(race_seed: int, mode: String) -> Dictionary:
	return {
		"revision": REVISION,
		"mode": mode,
		"race_seed": str(race_seed),
		"portal_event_seed": str(portal_event_seed(race_seed, mode)),
	}


static func seed_from_descriptor(value: Variant) -> int:
	if not value is Dictionary or str(value.get("revision", "")) != REVISION:
		return -1
	var encoded := str(value.get("race_seed", ""))
	if not encoded.is_valid_int():
		return -1
	var parsed := int(encoded)
	return parsed if parsed >= 0 and str(parsed) == encoded else -1
