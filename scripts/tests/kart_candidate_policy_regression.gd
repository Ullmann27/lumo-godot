extends SceneTree
## Actual product methods: fixed transport denial and deliberate neutral ghost sharing.
## The initial local-only counterexamples abort before transport calls if the old
## identity/name behaviour is still present. An original RED run sends no packets.

const POLICY = preload("res://scripts/games/kart_friends/kart_candidate_policy.gd")
const ONLINE = preload("res://scripts/games/online/kart_online_session.gd")
var ONLINE_RACE: Script
const LAN = preload("res://scripts/games/kart_friends/kart_lan_session.gd")
var LAN_RACE: Script
var DUEL: Script
const CODEC = preload("res://scripts/games/kart_friends/kart_ghost_codec.gd")
const GHOST_FIXTURE = preload("res://scripts/tests/kart_friend_ghost_codec_test.gd")

class ShareHost:
	extends Node
	var shares: Array[Dictionary] = []
	func shareKartGhost(base64: String, file_name: String, title: String) -> int:
		shares.append({"base64": base64, "file_name": file_name, "title": title})
		return 1

class Records:
	extends RefCounted
	var config := ConfigFile.new()
	var record_key: String = "policy-fixture-best"

class Island:
	extends Node
	var records := Records.new()
	var track_id: String = "sonnenhafen"
	var track_length: float = 900.0
	var selected_driver: String = "fox"
	var selected_kart: String = "comet"
	var difficulty: String = "gemuetlich"
	var world: Node
	var modal_column: Control

var checks: Array[Dictionary] = []
var failures: Array[String] = []
var identity_paths: Array[String] = []

func _initialize() -> void:
	_run.call_deferred()

func _check(passed: bool, label: String) -> void:
	checks.append({"label": label, "passed": passed})
	if not passed:
		failures.append(label)
		print("[KartCandidatePolicy] FAIL: ", label)

func _remove_test_files() -> void:
	for path in identity_paths:
		DirAccess.remove_absolute(path)
		DirAccess.remove_absolute(path + ".new")

func _finish() -> void:
	_remove_test_files()
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--output="):
			var file := FileAccess.open(argument.trim_prefix("--output="), FileAccess.WRITE)
			if file == null:
				_check(false, "actual evidence file is writable")
			else:
				file.store_string(JSON.stringify({"checks": checks, "failures": failures, "failure_count": failures.size(), "physical_android_test": false}, "\t") + "\n")
				file.close()
	if failures.is_empty():
		print("[KartCandidatePolicy] PASS checks=", checks.size(), "; fixed Internet/LAN denial, preserved manual file sharing and neutral identity")
	else:
		print("[KartCandidatePolicy] FAIL checks=", checks.size(), " failures=", failures.size())
	quit(0 if failures.is_empty() else 1)

func _run() -> void:
	# Autoloads exist only after SceneTree initialization for --script probes.
	ONLINE_RACE = load("res://scripts/games/online/kart_online_race.gd")
	LAN_RACE = load("res://scripts/games/kart_friends/kart_lan_race.gd")
	DUEL = load("res://scripts/games/kart_friends/kart_friend_duel.gd")
	_check(not POLICY.ONLINE_ALLOWED and not POLICY.LAN_ALLOWED, "candidate policy is fixed offline")
	var online = ONLINE.new()
	var suffix := str(Time.get_ticks_usec())
	online.identity_path = "user://candidate-policy-identity-" + suffix + ".cfg"
	online.friends_path = "user://candidate-policy-friends-" + suffix + ".cfg"
	identity_paths.assign([online.identity_path, online.friends_path])
	_check(not online.configure("", "private-local-profile"), "disabled configuration returns false")
	_check(not FileAccess.file_exists(online.identity_path), "disabled configuration creates no identity file")
	_check(online._key.is_empty() and online.my_id.is_empty(), "disabled configuration creates no account key")
	var duel = DUEL.new()
	duel.load_options({"playerName": "PrivateProfileName", "friendsGhostShare": true})
	_check(duel.player_name == "Freund", "old launch profile name cannot become the shared driver")
	# Old product code fails above without any connection attempt. Do not exercise
	# transports until the local-only fixed-policy preconditions actually hold.
	if not failures.is_empty():
		online.free()
		_finish()
		return

	var previous_identity := ConfigFile.new()
	previous_identity.set_value("identity", "key", "1".repeat(64))
	previous_identity.set_value("identity", "alias", "OldRegisteredRacer")
	previous_identity.set_value("identity", "registered", true)
	_check(previous_identity.save(online.identity_path) == OK, "synthetic old identity is stored for the migration counterexample")
	var old_identity_hash := FileAccess.get_sha256(online.identity_path)
	_check(not online.configure("wss://example.invalid/ws", "private-local-profile"), "old configured endpoint cannot enable accounts")
	_check(not online.registered and online._key.is_empty(), "old account key is not loaded by the disabled feature")
	_check(FileAccess.get_sha256(online.identity_path) == old_identity_hash, "existing identity bytes are retained without changes")
	_check(not online.set_alias("NewRegisteredRacer"), "direct alias API cannot create an account")
	_check(FileAccess.get_sha256(online.identity_path) == old_identity_hash, "direct alias API cannot rewrite the existing identity")
	online.endpoint = "wss://example.invalid/ws"
	online.alias = "ValidRacer"
	online._key = "2".repeat(64)
	online.my_id = ONLINE.id_for_key(online._key)
	_check(not online.connect_online() and online._socket == null, "valid injected session fields cannot create a WebSocket")
	online.allow_loopback_for_tests = true
	online.endpoint = "ws://127.0.0.1:1/ws"
	_check(not online.connect_online() and online._socket == null, "legacy loopback switch cannot override the product policy")
	online._send({"t": "hello", "key": online._key})
	online.poll()
	_check(online._socket == null and not online._hello_sent, "direct send and poll remain inactive")
	online.free()

	var lan = LAN.new()
	lan.network_prefix_override = "127.0.0."
	var info := {"name": "PrivateProfileName", "driver": "fox", "kart": "comet", "track": "sonnenhafen", "track_version": "test"}
	_check(LAN.local_address().is_empty(), "disabled LAN does not expose a device network address")
	_check(not lan.host(info) and lan.peer == null, "direct host API cannot create an ENet server")
	_check(not lan.join(LAN.code_for_octet(1), info) and lan.peer == null, "direct join API cannot create an ENet client")
	lan._send({"t": "hello", "info": info})
	lan.poll(1.0)
	_check(lan.peer == null and lan.me.is_empty(), "direct LAN polling retains no player identity or peer")
	lan.free()

	var island := Island.new()
	root.add_child(island)
	var online_race = ONLINE_RACE.new()
	island.add_child(online_race)
	online_race.setup(island, "wss://example.invalid/ws", "private-local-profile")
	online_race.connect_if_registered()
	online_race.open_lobby()
	_check(online_race.session == null and online_race.entry == null and online_race.panel == null, "direct online race entry creates no account session or dead button")
	online_race.free()
	var lan_race = LAN_RACE.new()
	island.add_child(lan_race)
	lan_race.setup(island, "PrivateProfileName")
	lan_race.open_lobby()
	_check(lan_race.session == null and lan_race.entry == null and lan_race.panel == null, "direct LAN race entry creates no network session or dead button")
	lan_race.free()

	var bridge = root.get_node("HostBridge")
	var router = root.get_node("SceneRouter")
	var previous_host = bridge._host
	var previous_options: Dictionary = bridge._options.duplicate(true)
	var previous_launch: Dictionary = router.launch_options.duplicate(true)
	var host := ShareHost.new()
	root.add_child(host)
	bridge._host = host
	bridge._options = {"friendsOnline": true, "friendsLan": true, "friendsGhostShare": true, "kartOnlineEndpoint": "wss://example.invalid/ws", "playerName": "PrivateProfileName"}
	router.launch_options = bridge._options.duplicate(true)
	duel.attach(island)
	_check(duel.online == null and duel.lan == null and island.get_child_count() == 0, "legacy enabled host and router options cannot attach transports")
	_check(duel.share_allowed, "deliberate local ghost sharing remains available")
	_check(host.shares.is_empty(), "launch and old settings never share a file automatically")

	var frames: Array = GHOST_FIXTURE.drive(8.0)
	island.records.config.set_value("ghosts", island.records.record_key, frames)
	island.records.config.set_value("times", island.records.record_key, 8.0)
	var saved_frames: Array = island.records.config.get_value("ghosts", island.records.record_key).duplicate(true)
	# A stale in-memory name must not defeat the export boundary either.
	duel.player_name = "OldPersonalName"
	var exported: Dictionary = duel.export_best(island)
	_check(bool(exported.get("ok", false)), "original saved best run still exports through the original codec")
	if bool(exported.get("ok", false)):
		var decoded: Dictionary = CODEC.decode(exported.bytes)
		_check(bool(decoded.get("ok", false)) and decoded.meta.name == "Freund", "exported payload uses the neutral driver independently of old fields")
	_check(island.records.config.get_value("ghosts", island.records.record_key) == saved_frames, "sharing never rewrites the saved best-run frames")
	_check(host.shares.is_empty(), "preparing export does not invoke sharing")
	duel.share_best(island)
	_check(host.shares.size() == 1, "only the explicit share action reaches the host chooser bridge")
	if host.shares.size() == 1:
		var shared: Dictionary = host.shares[0]
		_check(shared.file_name == "Lumo-Geist_Freund_sonnenhafen.lumogeist", "shared filename excludes any profile name")
		_check("PrivateProfileName" not in shared.title and "OldPersonalName" not in shared.title and str(shared.title).begins_with("Freund "), "shared title uses the neutral name")
		var decoded: Dictionary = CODEC.decode(Marshalls.base64_to_raw(shared.base64))
		_check(bool(decoded.get("ok", false)) and decoded.meta.name == "Freund", "actual chooser payload is a valid neutral ghost")
		var incoming = DUEL.new()
		incoming.load_options({"friendsGhostShare": true, "kartFriendGhost": CODEC.to_text(Marshalls.base64_to_raw(shared.base64)), "playerName": "PrivateProfileName"})
		_check(incoming.has_friend() and incoming.friend_track() == "sonnenhafen", "explicit validated local file import remains usable")
		incoming.load_options({"friendsGhostShare": false, "kartFriendGhost": CODEC.to_text(Marshalls.base64_to_raw(shared.base64))})
		_check(not incoming.has_friend(), "local file import retains the existing permission gate")
	duel.share_allowed = false
	duel.share_best(island)
	_check(host.shares.size() == 1, "disabled sharing never calls the chooser")
	bridge._host = previous_host
	bridge._options = previous_options
	router.launch_options = previous_launch
	island.queue_free()
	host.queue_free()
	await process_frame
	await process_frame
	_finish()
