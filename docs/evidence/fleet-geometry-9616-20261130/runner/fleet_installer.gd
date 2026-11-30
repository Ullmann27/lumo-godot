extends Node
var target_tree: SceneTree

func fail(message: String) -> void:
	push_error("[FleetBinding] " + message)
	target_tree.quit(1)

func install() -> void:
	var control_path := ""
	var output_path := ""
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--geometry-control=") and control_path.is_empty():
			control_path = argument.trim_prefix("--geometry-control=")
		elif argument.begins_with("--output=") and output_path.is_empty():
			output_path = argument.trim_prefix("--output=")
		else:
			fail("Unexpected, repeated, or reducing argument: " + argument)
			return
	var decoded: Variant = JSON.parse_string(FileAccess.get_file_as_string(control_path))
	if not decoded is Dictionary:
		fail("Cannot read the exact control object")
		return
	var control: Dictionary = decoded
	if output_path != str(control.output) or Engine.get_version_info().string != str(control.engine):
		fail("Output or engine differs from the bound control")
		return
	var code: Dictionary = control.code_sha256
	for relative: String in code:
		if ResourceLoader.has_cached("res://" + relative):
			fail("Production script was already cached before the overlay: " + relative)
			return
	for overlay: Dictionary in control.overlays:
		if FileAccess.get_sha256(str(overlay.path)) != str(overlay.sha256):
			fail("Overlay bytes changed: " + str(overlay.path))
			return
		if not ProjectSettings.load_resource_pack(str(overlay.path), true):
			fail("Cannot mount exact overlay: " + str(overlay.path))
			return
	var actual_code := {}
	for relative: String in code:
		var resource_path := "res://" + relative
		if FileAccess.get_sha256(resource_path) != str(code[relative]):
			fail("Raw script differs: " + relative)
			return
		var loaded_script: Script = load(resource_path)
		if loaded_script == null or not loaded_script.can_instantiate():
			fail("Original script cannot instantiate: " + relative)
			return
		if loaded_script.get_source_code().sha256_text() != str(code[relative]):
			fail("Actually loaded script differs from its original source: " + relative)
			return
		actual_code[resource_path] = str(code[relative])
	var actual_assets := {}
	var remaps := {}
	for resource_path: String in control.asset_sha256:
		var digest := FileAccess.get_sha256(resource_path)
		if digest != str(control.asset_sha256[resource_path]):
			fail("Original raw resource differs: " + resource_path)
			return
		actual_assets[resource_path] = digest
		for suffix: String in [".remap", ".import"]:
			var metadata_path := resource_path + suffix
			if FileAccess.file_exists(metadata_path):
				remaps[metadata_path] = {
					"sha256": FileAccess.get_sha256(metadata_path),
					"text": FileAccess.get_file_as_string(metadata_path)}
	var capture: Script = load("res://scripts/tests/kart_tail_fleet_capture.gd")
	if capture == null or not capture.can_instantiate():
		fail("Original complete capture is unavailable")
		return
	var report := {
		"schema": "lumo.fleet.packed-overlay-binding/v1",
		"status": "PASS", "mode": control.mode,
		"native_base": control.native_base, "adapter_ref": control.adapter_ref,
		"engine": Engine.get_version_info().string,
		"code_sha256": actual_code, "asset_sha256": actual_assets,
		"original_import_metadata": remaps,
		"full_matrix_required": true, "geometry_accepted": false,
		"source_tree_fresh_import": false}
	var output := FileAccess.open(str(control.binding_report), FileAccess.WRITE)
	if output == null:
		fail("Cannot write the binding report")
		return
	output.store_string(JSON.stringify(report, "\t") + "\n")
	output.close()
	print("[FleetBinding] PASS original_assets=", actual_assets.size(), " mode=", control.mode)
	if str(control.mode) == "verify-only":
		target_tree.quit(0)
		queue_free()
		return
	if str(control.mode) != "complete-capture":
		fail("Unknown control mode")
		return
	# This Node is the executing object. The SceneTree's bootstrap has already
	# returned, so its script can be replaced without replacing this live frame.
	# No original capture function, matrix selector or geometric limit changes.
	target_tree.set_script(capture)
	target_tree.call_deferred("_run")
	queue_free()

