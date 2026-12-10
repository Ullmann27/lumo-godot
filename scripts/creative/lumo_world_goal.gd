extends RefCounted
## The overall goal of Lumo World: seven lights on the compass of the
## starting island. Six lights follow the progress the existing chapters and
## regions already save; the seventh is lit by a gift of shells. The model
## only reads those counts. It never changes missions, cards, stars or XP.
##
## Saved additively as "worldGoal" in the profile's World save: which lights
## were already celebrated, whether the shells were given, and whether the
## festival was shown.

const VERSION := 1
const GIFT_SHELLS := 15
const FESTIVAL := "fest"
const LIGHTS: Array[Dictionary] = [
	{
		"id": "freunde", "title": "Freundschaftslicht", "color": "ffd27a", "unit": "Aufträge",
		"where": "Sonnendorf",
		"how": "Hilf Nelli, Bruno und Tilda bei ihren sechs Aufträgen. Folge dem grünen Stern."
	},
	{
		"id": "post", "title": "Postlicht", "color": "ff9d7a", "unit": "Lieferungen",
		"where": "Nellis Zuhause",
		"how": "Trage Nellis Freundepost aus. Sie beginnt, wenn das Freundschaftslicht leuchtet."
	},
	{
		"id": "karten", "title": "Kartenlicht", "color": "c9a7ff", "unit": "Figurenkarten",
		"where": "Hafen, Markt, Kartenclub und Kart-Garage",
		"how": "Sammle alle Figurenkarten. Sprich mit den Figuren mit dem Auftrags-Schild."
	},
	{
		"id": "hafen", "title": "Hafenlicht", "color": "7fd6ff", "unit": "Aufträge",
		"where": "Sonnenhafen",
		"how": "Hilf den Leuten in der Hafenstadt, bis der Leuchtturm wieder leuchtet."
	},
	{
		"id": "wald", "title": "Waldlicht", "color": "8fe39a", "unit": "Aufträge",
		"where": "Waldheim",
		"how": "Löse die Stationen im Wald und schreibe zum Schluss die Waldtafel."
	},
	{
		"id": "stadt", "title": "Stadtlicht", "color": "ffe36e", "unit": "Aufträge",
		"where": "Sternenstadt",
		"how": "Erledige die drei Stadtaufträge rund um Park, Route und Markt."
	},
	{
		"id": FESTIVAL, "title": "Festlicht", "color": "ffffff", "unit": "Muscheln",
		"where": "Kompass auf der Schatzinsel",
		"how": "Schenke dem Kompass 15 Muscheln für die Laternen. Muscheln verdienst du in Sonnenhafen."
	}
]
const RANKS: Array[String] = [
	"Neu in der Welt", "Lichtsucher", "Lichtsucher", "Lichtfreund", "Lichtfreund",
	"Lichtträger", "Lichtträger", "Hüter der sieben Lichter"
]

var seen: Array[String] = []
var gift_given := false
var festival_seen := false


static func ids() -> Array[String]:
	var found: Array[String] = []
	for light in LIGHTS:
		found.append(str(light.id))
	return found


## One entry per light with its progress. `counts` maps a light id to
## {"done": int, "total": int}; a missing or empty region stays dark.
func evaluate(counts: Dictionary) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for light in LIGHTS:
		var entry: Dictionary = light.duplicate(true)
		var count: Dictionary = counts.get(str(light.id), {}) if counts.get(str(light.id)) is Dictionary else {}
		var total := maxi(0, int(count.get("total", 0)))
		var done := clampi(int(count.get("done", 0)), 0, total)
		if str(light.id) == FESTIVAL:
			total = GIFT_SHELLS
			done = GIFT_SHELLS if gift_given else clampi(int(count.get("done", 0)), 0, GIFT_SHELLS)
			entry["lit"] = gift_given
		else:
			entry["lit"] = total > 0 and done >= total
		entry["done"] = done
		entry["total"] = total
		result.append(entry)
	return result


func lit_count(counts: Dictionary) -> int:
	var lit := 0
	for entry in evaluate(counts):
		if bool(entry.lit):
			lit += 1
	return lit


func complete(counts: Dictionary) -> bool:
	return lit_count(counts) == LIGHTS.size()


func rank(counts: Dictionary) -> String:
	return RANKS[lit_count(counts)]


## Lights that shine now but were not celebrated yet, in compass order.
func newly_lit(counts: Dictionary) -> Array[Dictionary]:
	var fresh: Array[Dictionary] = []
	for entry in evaluate(counts):
		if bool(entry.lit) and str(entry.id) not in seen:
			fresh.append(entry)
	return fresh


func mark_seen(id: String) -> bool:
	if id not in ids() or id in seen:
		return false
	seen.append(id)
	return true


## A profile that played before the compass existed keeps its progress: the
## lights it already earned shine without seven celebrations in a row.
func adopt(counts: Dictionary) -> int:
	var adopted := 0
	for entry in newly_lit(counts):
		if mark_seen(str(entry.id)):
			adopted += 1
	return adopted


func can_give(shells: int) -> bool:
	return not gift_given and shells >= GIFT_SHELLS


## The caller takes the shells from the wallet only when this returns true.
func give(shells: int) -> bool:
	if not can_give(shells):
		return false
	gift_given = true
	return true


## The festival is the final state: all seven lights shine. It is shown once;
## afterwards the world stays open.
func festival_due(counts: Dictionary) -> bool:
	return complete(counts) and not festival_seen and newly_lit(counts).is_empty()


func mark_festival(counts: Dictionary) -> bool:
	if not festival_due(counts):
		return false
	festival_seen = true
	return true


## The next sensible step: the first dark light in compass order. The
## Festlicht is suggested first only when nothing else is left or the shells
## are already there.
func next_step(counts: Dictionary) -> Dictionary:
	var gift: Dictionary = {}
	for entry in evaluate(counts):
		if bool(entry.lit):
			continue
		if str(entry.id) == FESTIVAL:
			gift = entry
			continue
		if int(entry.total) > 0:
			return entry
	return gift


func hud_text(counts: Dictionary) -> String:
	return "Lichter %d/%d" % [lit_count(counts), LIGHTS.size()]


func to_data() -> Dictionary:
	return {"version": VERSION, "seen": seen.duplicate(), "gift": gift_given, "festival": festival_seen}


## Validates the whole section before changing a field. An empty section is a
## World save from before the compass.
func restore(raw: Variant) -> bool:
	if not raw is Dictionary:
		return false
	if raw.is_empty():
		seen.clear()
		gift_given = false
		festival_seen = false
		return true
	if typeof(raw.get("version")) not in [TYPE_INT, TYPE_FLOAT] or raw.get("version") != VERSION:
		return false
	var saved_seen = raw.get("seen")
	if not saved_seen is Array or saved_seen.size() > LIGHTS.size():
		return false
	var checked: Array[String] = []
	for id in saved_seen:
		if not id is String or id not in ids() or id in checked:
			return false
		checked.append(id)
	if typeof(raw.get("gift")) != TYPE_BOOL or typeof(raw.get("festival")) != TYPE_BOOL:
		return false
	# The festival needs the gift, and a celebrated Festlicht needs it too.
	if bool(raw.festival) and (not bool(raw.gift) or checked.size() != LIGHTS.size()):
		return false
	if FESTIVAL in checked and not bool(raw.gift):
		return false
	seen = checked
	gift_given = bool(raw.gift)
	festival_seen = bool(raw.festival)
	return true
