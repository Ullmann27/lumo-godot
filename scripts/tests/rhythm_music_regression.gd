extends SceneTree
## Regression: Jedes Notenbild hat sein eigenes produziertes Stück. Die Melodie
## im Stück liegt genau auf den Noten des Spiels (Vergleich mit dem Manifest des
## Generators), das Stück endet mit der Runde und läuft nicht in einer Schleife.

const STATE = preload("res://scripts/creative/rhythm_state.gd")
const MUSIC = preload("res://scripts/creative/rhythm_audio.gd")
const MANIFEST := "res://assets/audio/rhythm/manifest.json"

var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error("[RhythmMusic] FAIL " + message)


func _run() -> void:
	var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST))
	var tracks: Dictionary = manifest.get("tracks", {})
	_check(tracks.size() == STATE.SONGS.size() * 3, "one track per song and difficulty")
	for song_index in range(STATE.SONGS.size()):
		for difficulty in range(3):
			var model = STATE.new()
			model.setup(song_index, difficulty)
			var name := "%s_%d" % [model.song.id, difficulty]
			var entry: Dictionary = tracks.get(name, {})
			_check(not entry.is_empty(), name + " is in the manifest")
			if entry.is_empty():
				continue
			_check(int(entry.bpm) == int(model.song.bpm), name + " keeps the song tempo")
			_check(is_equal_approx(float(entry.duration), model.duration), name + " ends with the round")
			var times: Array = entry.note_times
			var lanes: Array = entry.note_lanes
			_check(times.size() == model.notes.size(), name + " has a lead tone per note")
			for i in range(mini(times.size(), model.notes.size())):
				_check(
					absf(float(times[i]) - float(model.notes[i].time)) < 0.0005,
					"%s note %d sounds where it is played" % [name, i]
				)
				_check(int(lanes[i]) == int(model.notes[i].lane), "%s note %d keeps its lane" % [name, i])
			var stream: AudioStream = MUSIC.create(model.song, model.duration, difficulty)
			_check(stream is AudioStreamOggVorbis, name + " plays the produced track")
			if stream is AudioStreamOggVorbis:
				_check(not stream.loop, name + " does not loop")
				var length := stream.get_length()
				_check(
					length >= model.duration and length <= model.duration + 1.2,
					"%s length %.2f fits the round %.2f" % [name, length, model.duration]
				)
	var fallback_model = STATE.new()
	fallback_model.setup(0)
	_check(
		MUSIC.create(fallback_model.song, 4.0) is AudioStreamWAV,
		"without a difficulty the built-in synth still answers"
	)
	_check(
		MUSIC.create({"id": "unbekannt", "bpm": 100, "root": 60}, 4.0, 1) is AudioStreamWAV,
		"an unknown song falls back to the built-in synth"
	)
	if failures > 0:
		print("[RhythmMusic] FAIL %d checks" % failures)
		quit(1)
		return
	print("[RhythmMusic] PASS 12 produced tracks match their charts")
	quit(0)
