extends SceneTree
# Android JSON ingress -> real game readers. Synthetic flags; no Android runtime.
const CHESS := "res://scenes/games/chess_table.tscn"
const CONNECT_FOUR := "res://scenes/games/connect_four_table.tscn"
var checks := 0
var failures := 0
var sounds: Array[String] = []

func _initialize() -> void:
	_run.call_deferred()

func _expect(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error("[HostSoundContract] " + label)

func _run() -> void:
	await process_frame
	root.size = Vector2i(640, 360)
	var host := root.get_node("HostBridge")
	var audio := root.get_node("AudioManager")
	audio.sfx_played.connect(func(sfx: String) -> void: sounds.append(sfx))
	_expect(not host.validated_options({}).has("soundEnabled"), "missing option stays missing")
	for entry in [[false, false], ["false", false], [" OFF ", false], ["0", false],
		[0, false], [0.0, false], [true, true], [" TRUE ", true], ["yes", true],
		[1, true], [1.0, true], ["invalid", false], [null, false], [[], false],
		[2, false], [{}, false], ["on", true]]:
		var raw := {"soundEnabled": entry[0], "game": "chess", "grade": 3,
			"childKey": "host-sound-contract"}
		var from_android: Dictionary = JSON.parse_string(JSON.stringify(raw))
		host._options = host.validated_options(from_android)
		var normalized: Dictionary = host.launch_options()
		var flag: Variant = normalized.get("soundEnabled")
		var want: bool = entry[1]
		var label := "%s %s" % [type_string(typeof(entry[0])), str(entry[0])]
		_expect(flag is bool and flag == want, "Android flag must be canonical: " + label)
		_expect(normalized.scene == "chess" and normalized.grade == 3, "other settings intact: " + label)
		_expect(typeof(from_android.soundEnabled) == typeof(JSON.parse_string(JSON.stringify(entry[0]))),
			"raw JSON untouched: " + label)
		# Test actual game sound handlers with three common serialized inputs and two
		# bool controls. Other invalid values are asserted at the shared boundary.
		if typeof(entry[0]) != TYPE_BOOL and entry[0] is String and str(entry[0]) not in ["false", "0", "on"]:
			continue
		if not entry[0] is String and typeof(entry[0]) != TYPE_BOOL:
			continue
		var chess = load(CHESS).instantiate()
		root.add_child(chess)
		await process_frame
		sounds.clear()
		chess._sfx("piece_drop")
		_expect(chess.sound_enabled == want, "Chess uses effective setting: " + label)
		_expect(sounds.count("piece_drop") == (1 if want else 0), "Chess effect respects setting: " + label)
		chess.queue_free()
		await process_frame
		var connect_four = load(CONNECT_FOUR).instantiate()
		root.add_child(connect_four)
		await process_frame
		sounds.clear()
		connect_four._clack()
		_expect(sounds.count("disc_clack") == (1 if want else 0), "Four in a Row effect respects setting: " + label)
		connect_four.queue_free()
		await process_frame
	# Allow effects from the enabled controls to settle before the fixture ends.
	await create_timer(0.65).timeout
	print("[HostSoundContract] %s checks=%s" %
		["PASS" if failures == 0 else "FAIL", checks])
	quit(0 if failures == 0 else 1)
