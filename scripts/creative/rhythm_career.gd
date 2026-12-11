extends RefCounted
## Fans, Ränge und Lied-Medaillen der Rhythm Party.
## Eigene, additive Sektion im vorhandenen Rhythmus-Spielstand des Kindes.
## Punkte, Bestwerte, Tourfortschritt sowie die Sterne und XP der App werden
## hier weder gelesen noch verändert.
const SECTION := "career_v1"
const MAX_FANS := 999999
const RANKS = [
	{"fans": 0, "title": "Probenraum-Talent"},
	{"fans": 150, "title": "Wiesenstar"},
	{"fans": 400, "title": "Wolkenstar"},
	{"fans": 900, "title": "Funkenstar"},
	{"fans": 1800, "title": "Mondstar"},
	{"fans": 3500, "title": "Tour-Legende"}
]
const MEDALS := ["", "Bronze", "Silber", "Gold"]
var fans := 0
var medals: Dictionary = {}
var last_result := ""


static func medal_key(song_id: String, difficulty: int) -> String:
	return "%s_%d" % [song_id, clampi(difficulty, 0, 2)]


## Unlesbare Werte werden als 0 gelesen; die Karriere sperrt nie den Spielstand.
func read_from(config: ConfigFile, song_ids: Array) -> void:
	fans = 0
	medals.clear()
	last_result = ""
	if not config.has_section(SECTION):
		return
	var stored = config.get_value(SECTION, "fans", 0)
	fans = clampi(stored, 0, MAX_FANS) if stored is int else 0
	for song_id in song_ids:
		for difficulty in range(3):
			var key := medal_key(str(song_id), difficulty)
			var medal = config.get_value(SECTION, "medal_" + key, 0)
			medals[key] = clampi(medal, 0, 3) if medal is int else 0
	last_result = str(config.get_value(SECTION, "last_result", "")).substr(0, 160)


func write_to(config: ConfigFile) -> void:
	config.set_value(SECTION, "version", 1)
	config.set_value(SECTION, "fans", fans)
	for key in medals:
		config.set_value(SECTION, "medal_" + str(key), int(medals[key]))
	config.set_value(SECTION, "last_result", last_result)


## Übernimmt einen inzwischen auf der Platte liegenden Stand, ohne etwas zu
## verlieren: Fans und Medaillen können nur wachsen.
func merge(other: RefCounted) -> void:
	fans = maxi(fans, int(other.fans))
	for key in other.medals:
		medals[key] = maxi(int(medals.get(key, 0)), int(other.medals[key]))
	if last_result.is_empty():
		last_result = str(other.last_result)


static func rank_index(count: int) -> int:
	var index := 0
	for i in range(RANKS.size()):
		if count >= int(RANKS[i].fans):
			index = i
	return index


func rank() -> int:
	return rank_index(fans)


func rank_title() -> String:
	return str(RANKS[rank()].title)


## Fans bis zum nächsten Rang; 0 beim höchsten Rang.
func fans_to_next() -> int:
	var index := rank()
	if index >= RANKS.size() - 1:
		return 0
	return int(RANKS[index + 1].fans) - fans


func medal(song_id: String, difficulty: int) -> int:
	return int(medals.get(medal_key(song_id, difficulty), 0))


func summary() -> String:
	var text := "%s · %d Fans" % [rank_title(), fans]
	var missing := fans_to_next()
	if missing > 0:
		text += " · noch %d bis %s" % [missing, str(RANKS[rank() + 1].title)]
	return text


## Fans für eine zu Ende gespielte Runde: jeder Treffer zählt, Treffer im
## Sternenfieber doppelt, dazu die längste Combo und die Lied-Medaille.
static func fans_for(hits: int, fever_hits: int, best_combo: int, stars: int, difficulty: int) -> int:
	var per_hit := 2 + clampi(difficulty, 0, 2)
	return (
		maxi(0, hits) * per_hit
		+ clampi(fever_hits, 0, maxi(0, hits)) * per_hit
		+ clampi(best_combo, 0, 40)
		+ clampi(stars, 0, 3) * 10
	)


func record(song_id: String, difficulty: int, model: RefCounted, result_id: String) -> Dictionary:
	if result_id.is_empty() or result_id == last_result or model.notes.size() != 40:
		return {"accepted": false, "fans": 0}
	for note in model.notes:
		if not note is Dictionary or int(note.get("state", -1)) not in [2, 3]:
			return {"accepted": false, "fans": 0}
	var before := rank()
	var gained := fans_for(model.hits, model.fever_hits, model.best_combo, model.stars(), difficulty)
	fans = mini(MAX_FANS, fans + gained)
	var key := medal_key(song_id, difficulty)
	var old_medal := int(medals.get(key, 0))
	var new_medal := clampi(model.stars(), 0, 3)
	medals[key] = maxi(old_medal, new_medal)
	last_result = result_id
	return {
		"accepted": true,
		"fans": gained,
		"total": fans,
		"rank_up": rank() > before,
		"rank_title": rank_title(),
		"medal": new_medal,
		"medal_new": new_medal > old_medal
	}
