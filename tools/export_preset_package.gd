extends SceneTree
# Exports saved presets to res://exports/packages/<id>/ from the command line (the editor's Export, REPLACE_EXISTING).
#   godot --headless --path <studio> --script res://tools/export_preset_package.gd -- <preset id> [<preset id> ...]
# Each id is read from res://presets/examples/<id>.vfx.json. Prints EXPORT <id> OK / FAILED with the issues.
# Then copy the package folder unchanged to the Game's assets/vfx/packages/<id>/ (the manifest holds size + sha256).
const VfxExportServiceModel := preload("res://src/export/vfx_export_service.gd")


func _init() -> void:
	var ids := OS.get_cmdline_user_args()
	if ids.is_empty():
		push_error("Pass one or more preset ids.")
		quit(1)
		return
	var failures := 0
	var service = VfxExportServiceModel.new()
	for preset_id in ids:
		var result: VfxResult = service.export_saved_source("res://presets/examples/%s.vfx.json" % preset_id, "REPLACE_EXISTING")
		print("EXPORT %s %s" % [preset_id, "OK" if result.success else "FAILED"])
		for issue in result.issues:
			print("  ", issue.code, " ", issue.message, " ", issue.json_pointer)
		if not result.success:
			failures += 1
	quit(0 if failures == 0 else 1)
