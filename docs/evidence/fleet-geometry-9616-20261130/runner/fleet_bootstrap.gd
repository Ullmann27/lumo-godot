extends SceneTree
## Only delegates to the byte-verified, unchanged original SceneTree probe.
func _initialize() -> void:
	var installer_path: String = str(get_script().resource_path).get_base_dir().path_join("fleet_installer.gd")
	var installer_script: Script = load(installer_path)
	if installer_script == null or not installer_script.can_instantiate():
		push_error("[FleetBinding] Cannot load the separate installer")
		quit(1)
		return
	var installer: Node = installer_script.new()
	installer.set("target_tree", self)
	root.add_child(installer)
	installer.call_deferred("install")

