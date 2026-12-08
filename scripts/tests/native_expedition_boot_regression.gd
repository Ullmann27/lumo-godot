extends SceneTree
## Android supplies an Intent JSON and is simulated only at the JNI boundary.
## Follow the real embedded HostBridge and boot all the way into the authored
## scene, real video player and acknowledged host return.
# gdlint: disable=function-name
const SCENE := "res://scenes/learning/space_expedition.tscn"


class TestHost:
	extends Node
	var returns: Array[Dictionary] = []

	func returnToApp(destination: String, payload: String) -> int:
		returns.append({"destination": destination, "payload": JSON.parse_string(payload)})
		return 1


const BOOT := "res://scenes/app/boot.tscn"
var _checks := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> bool:
	_checks += 1
	if not condition:
		printerr("[ExpeditionHost] FAIL: " + message)
		quit(1)
	return condition


func _button(node: Node, text: String) -> Button:
	if node is Button and node.text == text and node.is_visible_in_tree() and not node.disabled:
		return node
	for child in node.get_children():
		var found := _button(child, text)
		if found != null:
			return found
	return null


func _run() -> void:
	var bridge := root.get_node("HostBridge")
	var fake := TestHost.new()
	root.add_child(fake)
	bridge.set("_host", fake)
	var sent := {
		"game": "expedition", "grade": 2, "subject": "Sachunterricht",
		"sessionId": "expedition-android-smoke", "childKey": "synthetic-test",
		"soundEnabled": false, "reduceAnimations": true,
	}
	var options: Dictionary = bridge.validated_options(sent)
	print("[ExpeditionHost] Android game=%s -> Godot scene=%s" % [sent.game, options.get("scene")])
	if not _check(options.get("scene") == "expedition", "embedded world was silently redirected"):
		return
	if not _check(bridge.validated_options({"game": "unknown"}).get("scene") == "kart",
		"existing invalid-route behaviour changed"):
		return
	var router := root.get_node("SceneRouter")
	if OS.get_environment("LUMO_EXPEDITION_PREVIOUS_KART") == "yes":
		if not (await _kart_then_return(bridge, router, fake)):
			return
	bridge.set("_options", options)
	router.set("current_scene_id", "boot")
	if not (await _check_missing_destination()):
		return
	var boot := _boot()
	root.add_child(boot)
	current_scene = boot
	await process_frame
	await process_frame
	if not _check(is_instance_valid(boot) and boot.get("target_scene") == "expedition",
		"AppBoot lost the embedded destination"):
		return
	var deadline := Time.get_ticks_msec() + 32000
	while router.get("current_scene_id") != "expedition" and Time.get_ticks_msec() < deadline:
		if is_instance_valid(boot) and boot.get("load_phase") == "error":
			break
		await create_timer(0.01).timeout
	var expedition := current_scene
	if not _check(router.get("current_scene_id") == "expedition"
		and is_instance_valid(expedition) and expedition.scene_file_path == SCENE
		and _button(expedition, "Die Garage") == null,
		"real boot did not enter the expedition scene"):
		return
	if not _check(router.get("launch_options").get("sessionId") == sent.sessionId
		and router.get("launch_options").get("subject") == "Sachunterricht",
		"host session or subject lost"):
		return
	await process_frame
	if not _check(expedition.get("planet") == 2, "expedition does not start at Earth"):
		return
	var atlas_toggle := _button(expedition, "Atlas")
	if not _check(atlas_toggle != null and _button(expedition, "Saturn") == null,
		"Atlas control missing or hidden Saturn control is reachable"):
		return
	atlas_toggle.pressed.emit()
	await process_frame
	var saturn := _button(expedition, "Saturn")
	if not _check(saturn != null, "opened Atlas does not show an enabled Saturn button"):
		return
	var actual_camera := expedition.get("camera") as Camera3D
	var before_destination := actual_camera.transform
	saturn.pressed.emit()
	await process_frame
	var atlas_panel := expedition.get("atlas") as Control
	if not _check(atlas_panel != null and not atlas_panel.is_visible_in_tree()
		and _button(expedition, "Saturn") == null, "Atlas did not close when selecting Saturn"):
		return
	if not _check(expedition.get("beacon_target") == 5 and actual_camera.transform.is_equal_approx(before_destination),
		"Saturn sets a manual beacon without moving the cockpit"):
		return
	var autopilot := _button(expedition, "Autopilot")
	if not _check(autopilot != null, "guided arrival must be separately offered"):
		return
	autopilot.pressed.emit()
	var film := _button(expedition, "Film")
	var film_deadline := Time.get_ticks_msec() + 12000
	while (expedition.get("planet") != 5 or film == null) and Time.get_ticks_msec() < film_deadline:
		await create_timer(0.02).timeout
		film = _button(expedition, "Film")
	if not _check(expedition.get("planet") == 5 and film != null,
		"Saturn not selected or visible enabled Film button missing"):
		return
	film.pressed.emit()
	await process_frame
	await process_frame
	var video := expedition.get("video") as VideoStreamPlayer
	if not _check(video != null and video.stream != null and video.is_playing()
		and video.stream.resource_path == "res://assets/learning/research_films/saturn.ogv",
		"Saturn film failed to start from the actual local resource"):
		return
	var back_to_trip := _button(expedition, "Zurück zur Reise")
	if not _check(back_to_trip != null and back_to_trip.is_visible_in_tree(), "film lacks return"):
		return
	back_to_trip.pressed.emit()
	if not _check(video.stream == null and not video.is_playing() and expedition.get("planet") == 5,
		"film return did not restore Saturn and release playback"):
		return
	var back := _button(expedition, "Zurück")
	if not _check(back != null and back.is_visible_in_tree(), "expedition lacks normal menu return"):
		return
	back.pressed.emit()
	if not _check(fake.returns.size() == 1 and fake.returns[0].destination == "games"
		and fake.returns[0].payload.get("sessionId") == sent.sessionId,
		"menu did not return to the right Flutter host session"):
		return
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		var file := OS.get_environment("LUMO_EXPEDITION_CAPTURE")
		if not file.is_empty():
			root.get_texture().get_image().save_png(file)
	print("[ExpeditionHost] PASS %d; Android JSON -> Godot boot -> Earth -> Saturn -> local film -> original host session" % _checks)
	quit(0)

func _boot() -> Node:
	return (load(BOOT) as PackedScene).instantiate()


func _check_missing_destination() -> bool:
	var unavailable := _boot()
	unavailable.set("auto_begin", false)
	root.add_child(unavailable)
	await process_frame
	await process_frame
	unavailable.call("_begin_loading", "expedition-not-registered")
	var label := unavailable.get_node("Layer/LoadingLabel") as Label
	var retry_row: HBoxContainer = unavailable.get("_retry_row")
	var ok := _check(unavailable.get("load_phase") == "error"
		and retry_row.is_visible_in_tree()
		and label.text.contains("nicht verfügbar"),
		"missing authored world destination must show an error rather than start Kart")
	unavailable.queue_free()
	await process_frame
	return ok


func _kart_then_return(bridge: Node, router: Node, fake: TestHost) -> bool:
	var opts: Dictionary = bridge.validated_options({
		"game": "kart", "sessionId": "previous-kart", "reduceAnimations": true,
		"soundEnabled": false,
	})
	if not _check(opts.get("scene") == "kart", "real Kart request was changed"):
		return false
	bridge.set("_options", opts)
	router.set("current_scene_id", "boot")
	var boot := _boot()
	root.add_child(boot)
	current_scene = boot
	var deadline := Time.get_ticks_msec() + 32000
	while router.get("current_scene_id") != "kart" and Time.get_ticks_msec() < deadline:
		await create_timer(0.01).timeout
	var garage := current_scene
	if not _check(router.get("current_scene_id") == "kart" and
		is_instance_valid(garage) and garage.scene_file_path == router.SCENES["kart"],
		"Kart entry did not open the original Kart scene"):
		return false
	router.goto("games")
	if not _check(fake.returns.size() == 1 and fake.returns[0].destination == "games"
		and fake.returns[0].payload.get("sessionId") == opts.sessionId,
		"prior Kart did not acknowledge Flutter return"):
		return false
	garage.queue_free()
	await process_frame
	await process_frame
	bridge.set("_return_pending", false)
	fake.returns.clear()
	return true
