extends SceneTree
## One step of tools/ui_set/bake.sh: `-- atlas` (then import) or `-- themes`.


func _initialize() -> void:
	var baker := UiSetBaker.new()
	if "atlas" in OS.get_cmdline_user_args():
		print("UI_SET_ATLAS: %s" % ("changed" if baker.bake_atlas() else "same"))
		quit()
		return
	var error: Error = baker.bake_themes()
	print("UI_SET_BAKED" if error == OK else "UI_SET_FAILED")
	quit(error)
